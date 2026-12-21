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

    function onStop(state as Dictionary?) as Void {
        _model.stop();
    }

    // Settings changed in the Garmin Connect app while running: reload with them.
    function onSettingsChanged() as Void {
        _model.refresh();
    }

    function getInitialView() as [Views] or [Views, InputDelegates] {
        return [new ArrivalsView(_model), new ArrivalsDelegate(_model)];
    }
}
