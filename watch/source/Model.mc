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

    var status as Status = STATUS_GPS;
    var stops as Array<Dictionary> = [] as Array<Dictionary>;
    var index as Number = 0;          // stop currently on screen
    var updatedAt as Time.Moment?;    // when the shown stops were fetched
    var errorTitle as String?;
    var errorHint as String?;

    private var _lat as Double?;
    private var _lon as Double?;
    private var _gpsTimer as Timer.Timer?;
    private var _listening as Boolean = false;
    private var _gpsStart as Number = 0;    // System.getTimer() when the search began

    function initialize() {
    }

    // Get a fresh position, then arrivals. Also used by START / tap to refresh.
    function refresh() as Void {
        if (status == STATUS_LOADING || (status == STATUS_GPS && _listening)) {
            return; // already working on it
        }
        if (relayUrl().length() == 0) {
            setError(Rez.Strings.NotSetUp, Rez.Strings.NotSetUpHint);
            return;
        }
        var fixed = debugPosition();
        if (fixed != null) {
            _lat = fixed[0];
            _lon = fixed[1];
            fetch();
            return;
        }
        // A recent position (from this app, an activity or another app) is
        // instant and works indoors.
        if (useKnownPosition(RECENT_FIX_S)) {
            return;
        }
        status = STATUS_GPS;
        _listening = true;
        _gpsStart = System.getTimer();
        Position.enableLocationEvents(locationOptions(), method(:onPosition));
        // Ticks every second for the on-screen countdown, and ends the search.
        _gpsTimer = new Timer.Timer();
        (_gpsTimer as Timer.Timer).start(method(:onGpsTick), 1000, true);
        WatchUi.requestUpdate();
    }

    // Seconds left in the countdown shown while searching; 0 once it has run
    // out (the screen then says "Still looking" until GPS_TIMEOUT_MS).
    function countdownSeconds() as Number {
        var left = COUNTDOWN_S - (System.getTimer() - _gpsStart) / 1000;
        return left > 0 ? left : 0;
    }

    function onGpsTick() as Void {
        if (System.getTimer() - _gpsStart >= GPS_TIMEOUT_MS) {
            onGpsTimeout();
        } else {
            WatchUi.requestUpdate();
        }
    }

    function stop() as Void {
        stopGps();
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
        stopGps();
        setPosition(pos);
        fetch();
    }

    function onGpsTimeout() as Void {
        stopGps();
        if (status == STATUS_GPS) {
            // No new fix: an older position is better than nothing.
            if (useKnownPosition(FALLBACK_FIX_S)) {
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
        if (_gpsTimer != null) {
            (_gpsTimer as Timer.Timer).stop();
            _gpsTimer = null;
        }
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
