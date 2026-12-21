import Toybox.Graphics;
import Toybox.Lang;
import Toybox.WatchUi;

// Milestone 1 placeholder: proves the build, signing and simulator work.
class CtaView extends WatchUi.View {

    function initialize() {
        View.initialize();
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_BLACK);
        dc.clear();

        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2;

        dc.setColor(0x00A1DE, Graphics.COLOR_TRANSPARENT); // CTA blue
        dc.drawText(cx, cy - 30, Graphics.FONT_MEDIUM,
            WatchUi.loadResource(Rez.Strings.Hello) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy + 30, Graphics.FONT_SMALL,
            WatchUi.loadResource(Rez.Strings.HelloSub) as String,
            Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }
}
