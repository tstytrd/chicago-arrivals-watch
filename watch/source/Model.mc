import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Timer;
import Toybox.WatchUi;

// App state: GPS fix -> relay request -> list of stops with arrivals.
enum Status {
    STATUS_GPS,       // waiting for a GPS fix
    STATUS_NO_GPS,    // gave up waiting for GPS
    STATUS_LOADING,   // request to the relay in flight
    STATUS_READY,     // stops loaded (may be empty)
    STATUS_ERROR      // see errorTitle / errorHint
}

class Model {
    const GPS_TIMEOUT_MS = 90000;
    const COUNTDOWN_S = 30;      // countdown shown first; then "Still looking"
    const RECENT_FIX_S = 120;    // use a position this fresh without searching
    const FALLBACK_FIX_S = 1800; // after a failed search, accept one this old
    const AUTO_REFRESH_MS = 30000;  // new arrival times this often while the app is open...
    const AUTO_WINDOW_MS = 600000;  // ...for 10 minutes after the last button press or swipe
    const IDLE_TICK_MS = 60000;     // after that: a redraw a minute, for the countdown
    const TICK_MS = 1000;

    var status as Status = STATUS_GPS;
    var stops as Array<Dictionary> = [] as Array<Dictionary>;
    var index as Number = 0;          // stop currently on screen
    var updatedAt as Time.Moment?;    // when the shown stops were fetched
    var errorTitle as String?;
    var errorHint as String?;
    var quiet as Boolean = false;     // the request in flight is an automatic refresh

    private var _lat as Double?;
    private var _lon as Double?;
    // ONE timer for the model (GPS countdown, auto refresh, idle redraw): watches allow
    // only a few timers per app, and going over the limit crashes it.
    private var _tick as Timer.Timer?;
    private var _sinceAuto as Number = 0;   // ms since the last auto refresh or idle redraw
    private var _wasActive as Boolean = true;
    private var _listening as Boolean = false;
    private var _gpsStart as Number = 0;    // System.getTimer() when the search began
    private var _fixAfter as Number = 0;    // with a forced fix: ignore fixes older than this (Unix s)
    private var _forced as Boolean = false; // this search must find a new fix (pull-down)
    private var _paused as Boolean = false; // in the background (see pause)
    private var _lastActive as Number = 0;  // System.getTimer() of the last button press or swipe
    private var _fetchedAt as Number = 0;   // System.getTimer() when the shown times arrived

    function initialize() {
    }

    // Position, then arrivals. Used at startup and by START / tap: a position up to
    // RECENT_FIX_S old is reused, so refreshing arrival times is quick.
    function refresh() as Void {
        start(false);
    }

    // Pull-down from the first stop: always waits for a new GPS fix, for when
    // you've moved since the stops were loaded. The stops stay on screen meanwhile.
    function relocate() as Void {
        start(true);
    }

    // True while a new position or new arrivals are on the way.
    function isRefreshing() as Boolean {
        return status == STATUS_LOADING || (status == STATUS_GPS && _listening);
    }

    // Any button press or swipe: keeps automatic refreshes going for AUTO_WINDOW_MS.
    function touch() as Void {
        _lastActive = System.getTimer();
        startTicker();
    }

    private function startTicker() as Void {
        if (_tick != null || _paused) {
            return;
        }
        _tick = new Timer.Timer();
        (_tick as Timer.Timer).start(method(:onTick), TICK_MS, true);
        _sinceAuto = 0;
    }

    private function stopTicker() as Void {
        if (_tick != null) {
            (_tick as Timer.Timer).stop();
            _tick = null;
        }
    }

    // True while automatic refreshes run (not yet idle for AUTO_WINDOW_MS).
    function autoActive() as Boolean {
        return System.getTimer() - _lastActive < AUTO_WINDOW_MS;
    }

    // Whole minutes since the shown arrival times were fetched, to count them down.
    function minutesSinceFetch() as Number {
        return (System.getTimer() - _fetchedAt) / 60000;
    }

    // Every second. While searching: redraws the countdown and ends the search after
    // GPS_TIMEOUT_MS. Otherwise, every AUTO_REFRESH_MS: new arrival times for the same
    // position (no GPS). After AUTO_WINDOW_MS without a button press or swipe, no more
    // requests: only a redraw a minute, so the times keep counting down and the footer
    // says "START to update". In the background or after exiting, it stops entirely.
    function onTick() as Void {
        if (_listening) {
            if (System.getTimer() - _gpsStart >= GPS_TIMEOUT_MS) {
                onGpsTimeout();
            } else {
                WatchUi.requestUpdate();
            }
            return;
        }
        _sinceAuto += TICK_MS;
        var active = autoActive();
        if (active) {
            if (_sinceAuto >= AUTO_REFRESH_MS) {
                _sinceAuto = 0;
                if (stops.size() > 0 && _lat != null && !isRefreshing()) {
                    quiet = true;
                    fetch();
                } else {
                    WatchUi.requestUpdate();
                }
            }
        } else if (_wasActive || _sinceAuto >= IDLE_TICK_MS) {
            _sinceAuto = 0;
            WatchUi.requestUpdate();
        }
        _wasActive = active;
    }

    // The app went to the background (newer watches can keep it open there): stop GPS
    // and every timer. resume() starts again when it's back on screen.
    function pause() as Void {
        _paused = true;
        stopGps();
        stopTicker();
    }

    function resume() as Void {
        if (!_paused) {
            return; // also called when the app first opens: nothing to resume
        }
        _paused = false;
        if (status == STATUS_GPS) {
            status = STATUS_NO_GPS; // the paused search can't continue as it was
        }
        refresh();
    }

    private function start(forced as Boolean) as Void {
        touch();
        if (isRefreshing()) {
            return; // already working on it
        }
        if (relayUrl().length() == 0) {
            setError(Rez.Strings.NotSetUp, Rez.Strings.NotSetUpHint);
            return;
        }
        // Debug builds use a fixed position, except for a pull-down, which uses real
        // GPS (the simulator's Simulation > Set Position) so it can be tested.
        var fixed = forced ? null : debugPosition();
        if (fixed != null) {
            _lat = fixed[0];
            _lon = fixed[1];
            fetch();
            return;
        }
        // A recent position (from this app, an activity or another app) is
        // instant and works indoors.
        if (!forced && useKnownPosition(RECENT_FIX_S)) {
            return;
        }
        _forced = forced;
        _fixAfter = Time.now().value() - 1;
        status = STATUS_GPS;
        _listening = true;
        _gpsStart = System.getTimer();
        Position.enableLocationEvents(locationOptions(), method(:onPosition));
        WatchUi.requestUpdate(); // onTick redraws the countdown and ends the search
    }

    // Seconds left in the countdown shown while searching; 0 once it has run
    // out (the screen then says "Still looking" until GPS_TIMEOUT_MS).
    function countdownSeconds() as Number {
        var left = COUNTDOWN_S - (System.getTimer() - _gpsStart) / 1000;
        return left > 0 ? left : 0;
    }

    function stop() as Void {
        stopGps();
        stopTicker();
    }

    // Continuous updates (stopped at the first real fix) with every satellite
    // system the watch has: a one-shot request with GPS alone can take minutes.
    private function locationOptions() as Dictionary {
        var options = { :acquisitionType => Position.LOCATION_CONTINUOUS };
        if (Position has :hasConfigurationSupport) {
            if ((Position has :CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5)
                    && Position.hasConfigurationSupport(Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5)) {
                options[:configuration] = Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1_L5;
            } else if ((Position has :CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1)
                    && Position.hasConfigurationSupport(Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1)) {
                options[:configuration] = Position.CONFIGURATION_GPS_GLONASS_GALILEO_BEIDOU_L1;
            }
        }
        return options;
    }

    function onPosition(info as Position.Info) as Void {
        var pos = info.position;
        if (pos == null || info.accuracy < Position.QUALITY_POOR) {
            return; // keep waiting for a real fix
        }
        if (_forced && info.when != null && (info.when as Time.Moment).value() < _fixAfter) {
            return; // the fix from before the pull-down: wait for a new one
        }
        stopGps();
        setPosition(pos);
        fetch();
    }

    function onGpsTimeout() as Void {
        stopGps();
        if (status == STATUS_GPS) {
            // No new fix: an older position is better than nothing, except after a
            // pull-down, where it would look like an update that didn't happen.
            if (!_forced && useKnownPosition(FALLBACK_FIX_S)) {
                return;
            }
            status = STATUS_NO_GPS;
            WatchUi.requestUpdate();
        }
    }

    // Use the watch's last position if it is at most maxAgeS seconds old.
    private function useKnownPosition(maxAgeS as Number) as Boolean {
        var info = Position.getInfo();
        var pos = info.position;
        var when = info.when;
        if (pos == null || when == null || info.accuracy == Position.QUALITY_NOT_AVAILABLE) {
            return false;
        }
        var age = Time.now().subtract(when as Time.Moment).value();
        if (age > maxAgeS) {
            return false;
        }
        var deg = pos.toDegrees();
        if (deg[0] == 0 && deg[1] == 0) {
            return false; // no real position yet
        }
        setPosition(pos);
        fetch();
        return true;
    }

    private function setPosition(pos as Position.Location) as Void {
        var deg = pos.toDegrees();
        _lat = deg[0].toDouble();
        _lon = deg[1].toDouble();
    }

    private function stopGps() as Void {
        if (_listening) {
            Position.enableLocationEvents(Position.LOCATION_DISABLE, method(:onPosition));
            _listening = false;
        }
    }

    private function fetch() as Void {
        if (!System.getDeviceSettings().phoneConnected) {
            setError(Rez.Strings.NoPhone, Rez.Strings.NoPhoneHint);
            return;
        }
        status = STATUS_LOADING;
        WatchUi.requestUpdate();

        var url = relayUrl() + "/arrivals";
        var params = {
            "lat" => (_lat as Double).format("%.5f"),
            "lon" => (_lon as Double).format("%.5f")
        };
        var options = {
            :method => Communications.HTTP_REQUEST_METHOD_GET,
            :headers => { "X-App-Token" => setting("AppToken"), "X-Install-Id" => installId() },
            :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
        };
        Communications.makeWebRequest(url, params, options, method(:onResponse));
    }

    function onResponse(code as Number, data as Dictionary or String or Null) as Void {
        quiet = false;
        if (code == 200 && data instanceof Dictionary && data["stops"] instanceof Array) {
            var oldId = currentStopId();
            stops = data["stops"] as Array<Dictionary>;
            index = 0;
            // Stay on the same stop after a refresh if it is still in the list.
            for (var i = 0; i < stops.size(); i++) {
                if (stops[i]["id"] == oldId) {
                    index = i;
                }
            }
            updatedAt = Time.now();
            _fetchedAt = System.getTimer();
            status = STATUS_READY;
        } else if (code == 401) {
            setError(Rez.Strings.BadToken, Rez.Strings.BadTokenHint);
            return;
        } else if (code == 429) {
            setError(Rez.Strings.TooMany, Rez.Strings.TooManyHint);
            return;
        } else if (code == Communications.BLE_CONNECTION_UNAVAILABLE
                || code == Communications.BLE_HOST_TIMEOUT
                || code == Communications.BLE_SERVER_TIMEOUT
                || code == Communications.BLE_NO_DATA) {
            setError(Rez.Strings.NoPhone, Rez.Strings.NoPhoneHint);
            return;
        } else {
            var title = WatchUi.loadResource(Rez.Strings.RelayError) as String;
            errorTitle = title + " (" + code.toString() + ")";
            errorHint = WatchUi.loadResource(Rez.Strings.RetryHint) as String;
            status = STATUS_ERROR;
        }
        WatchUi.requestUpdate();
    }

    function next() as Void {
        if (stops.size() > 0) {
            index = (index + 1) % stops.size();
            WatchUi.requestUpdate();
        }
    }

    function previous() as Void {
        if (stops.size() > 0) {
            index = (index + stops.size() - 1) % stops.size();
            WatchUi.requestUpdate();
        }
    }

    private function currentStopId() as Number? {
        if (index < stops.size()) {
            return stops[index]["id"] as Number?;
        }
        return null;
    }

    private function setError(title as ResourceId, hint as ResourceId) as Void {
        quiet = false;
        errorTitle = WatchUi.loadResource(title) as String;
        errorHint = WatchUi.loadResource(hint) as String;
        status = STATUS_ERROR;
        WatchUi.requestUpdate();
    }

    private function relayUrl() as String {
        var url = setting("RelayUrl");
        while (url.length() > 0 && url.substring(url.length() - 1, url.length()).equals("/")) {
            url = url.substring(0, url.length() - 1) as String;
        }
        return url;
    }

    // A random ID made once per install, so the relay can rate-limit each watch
    // on its own. It is not tied to the user or the watch's serial number.
    private function installId() as String {
        var id = Application.Storage.getValue("installId");
        if (id instanceof String) {
            return id;
        }
        Math.srand(Time.now().value() ^ System.getTimer());
        var s = "";
        for (var i = 0; i < 4; i++) {
            s += (Math.rand() & 0xFFFF).format("%04x") + ((Math.rand() & 0xFFFF)).format("%04x");
        }
        Application.Storage.setValue("installId", s);
        return s;
    }

    private function setting(key as String) as String {
        var v = Application.Properties.getValue(key);
        return v instanceof String ? v : "";
    }

    // Debug builds only: a fixed position from watch/local.env, so the simulator
    // doesn't need GPS. Release builds compile the version below, which returns null.
    (:debug)
    private function debugPosition() as [Double, Double]? {
        var lat = setting("DebugLat").toDouble();
        var lon = setting("DebugLon").toDouble();
        if (lat == null || lon == null) {
            return null;
        }
        return [lat, lon];
    }

    (:release)
    private function debugPosition() as [Double, Double]? {
        return null;
    }
}
