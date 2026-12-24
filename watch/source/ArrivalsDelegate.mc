import Toybox.Lang;
import Toybox.WatchUi;

// UP/DOWN buttons and swipes move between stops; START or a tap refreshes.
// Pulling down (swipe down or UP) on the first stop gets a new GPS fix.
class ArrivalsDelegate extends WatchUi.BehaviorDelegate {
    private var _model as Model;

    function initialize(model as Model) {
        BehaviorDelegate.initialize();
        _model = model;
    }

    function onNextPage() as Boolean {
        _model.touch();
        _model.next();
        return true;
    }

    function onPreviousPage() as Boolean {
        _model.touch();
        if (_model.index == 0) {
            _model.relocate(); // pull-to-refresh from the top
        } else {
            _model.previous();
        }
        return true;
    }

    function onSelect() as Boolean {
        _model.refresh();
        return true;
    }
}
