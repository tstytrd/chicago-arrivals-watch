import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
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
    const GPS_TIMEOUT_MS = 45000;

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
        status = STATUS_GPS;
        _listening = true;
        Position.enableLocationEvents(Position.LOCATION_ONE_SHOT, method(:onPosition));
        _gpsTimer = new Timer.Timer();
        (_gpsTimer as Timer.Timer).start(method(:onGpsTimeout), GPS_TIMEOUT_MS, false);
        WatchUi.requestUpdate();
    }

    function stop() as Void {
        stopGps();
    }

    function onPosition(info as Position.Info) as Void {
        var pos = info.position;
        if (pos == null) {
            return;
        }
        stopGps();
        var deg = pos.toDegrees();
        _lat = deg[0].toDouble();
        _lon = deg[1].toDouble();
        fetch();
    }

    function onGpsTimeout() as Void {
        stopGps();
        if (status == STATUS_GPS) {
            status = STATUS_NO_GPS;
            WatchUi.requestUpdate();
        }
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
            :headers => { "X-App-Token" => setting("AppToken") },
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
