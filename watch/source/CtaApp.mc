import Toybox.Application;
import Toybox.Lang;
import Toybox.WatchUi;

class CtaApp extends Application.AppBase {
    private var _model as Model;

    function initialize() {
        AppBase.initialize();
        _model = new Model();
    }

    function onStart(state as Dictionary?) as Void {
        _model.refresh();
    }

    // Leaving the app (BACK) ends it: GPS and all timers stop.
    function onStop(state as Dictionary?) as Void {
        _model.stop();
    }

    // Newer watches can keep an app open in the background: pause GPS and timers there,
    // then refresh when it's back on screen.
    function onInactive(state as Dictionary?) as Void {
        _model.pause();
    }

    function onActive(state as Dictionary?) as Void {
        _model.resume();
    }

    // Settings changed in the Garmin Connect app while running: reload with them.
    function onSettingsChanged() as Void {
        _model.refresh();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new ArrivalsView(_model), new ArrivalsDelegate(_model)];
    }
}
