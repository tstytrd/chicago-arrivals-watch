import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Timer;
import Toybox.WatchUi;

// One stop per screen: header (type, distance, name), then up to 3 arrivals.
// Names and destinations too long for the screen scroll (see drawMarquee).
// Up/down or swipe moves between stops; START or tap refreshes.
class ArrivalsView extends WatchUi.View {
    const CTA_BLUE = 0x00A1DE;
    const GRAY = 0xAAAAAA;
    const DIM = 0x777777;
    const DELAY = 0xFF9933;

    // Marquee for text too long for its box (stop name, destinations): hold at the
    // start for 2 s, scroll to the end, hold 1 s, jump back to the start, repeat.
    // Everything on screen shares one timeline: texts that finish early wait at
    // their end while the longest one finishes, so they all restart together.
    const MARQUEE_START_MS = 2000;
    const MARQUEE_END_MS = 1000;
    const MARQUEE_STEP_PX = 8;          // per tick: 80 px per second
    enum { HOLD_START, SCROLLING, HOLD_END }

    // The marquee and the spinner share ONE timer: watches allow only a few
    // timers per app, and going over the limit crashes it ("Too many timers").
    // 10 redraws a second at most, which slower watches keep up with.
    const ANIM_TICK_MS = 100;
    private var _anim as Timer.Timer = new Timer.Timer();
    private var _animRunning as Boolean = false;

    private var _model as Model;
    private var _marqueeOn as Boolean = false;
    private var _phase as Number = HOLD_START;
    private var _phaseStart as Number = 0; // System.getTimer() when the phase began
    private var _offset as Number = 0;     // pixels scrolled on the shared timeline
    private var _maxOffset as Number = 0;  // overflow of the longest text on screen
    private var _frameMax as Number = 0;   // collected while drawing a frame
    private var _screenId as Object? = null; // the stop the marquee belongs to
    // Layout distances are written for a 454 px screen and scaled by this factor.
    private var _k as Float = 1.0;

    // Spinning circle arrow shown at the top while a refresh runs over the stops.
    const SPIN_STEP_DEG = 30;            // per tick: 300 degrees per second
    private var _spinning as Boolean = false;
    private var _spin as Number = 0;     // current rotation, degrees

    function initialize(model as Model) {
        View.initialize();
        _model = model;
    }

    function onHide() as Void {
        setSpinning(false);
        stopMarquee();
        _screenId = null; // restart from the beginning next time
    }

    // Draws text in a box. If it fits: centered (center=true) or left-aligned.
    // If not: clipped to the box and scrolled by the shared marquee.
    private function drawMarquee(dc as Dc, text as String, font as Graphics.FontType, left as Number,
            y as Number, boxW as Number, boxH as Number, center as Boolean) as Void {
        var textW = dc.getTextWidthInPixels(text, font);
        if (textW <= boxW) {
            if (center) {
                dc.drawText(left + boxW / 2, y, font, text, Graphics.TEXT_JUSTIFY_CENTER);
            } else {
                dc.drawText(left, y, font, text, Graphics.TEXT_JUSTIFY_LEFT);
            }
            return;
        }
        var overflow = textW - boxW;
        if (overflow > _frameMax) {
            _frameMax = overflow;
        }
        var off = _offset < overflow ? _offset : overflow;
        dc.setClip(left, y, boxW, boxH);
        dc.drawText(left - off, y, font, text, Graphics.TEXT_JUSTIFY_LEFT);
        dc.clearClip();
    }

    // Called after a stop's frame is drawn: starts, keeps or stops the marquee.
    private function finishMarqueeFrame(stopId as Object?) as Void {
        _maxOffset = _frameMax;
        _frameMax = 0;
        if (_maxOffset == 0) {
            stopMarquee();
            _screenId = stopId;
            return;
        }
        // New stop on screen (scrolled or refreshed into a different one): start over.
        var sameStop = _screenId != null && stopId != null && (_screenId as Object).equals(stopId);
        if (!sameStop || !_marqueeOn) {
            _screenId = stopId;
            var wasScrolled = _offset > 0;
            startMarquee();
            if (wasScrolled) {
                WatchUi.requestUpdate(); // redraw from the start
            }
        }
    }

    private function startMarquee() as Void {
        _marqueeOn = true;
        _phase = HOLD_START;
        _phaseStart = System.getTimer();
        _offset = 0;
        updateAnim();
    }

    private function stopMarquee() as Void {
        _marqueeOn = false;
        _offset = 0;
        updateAnim();
    }

    // Runs the shared timer while the marquee or the spinner needs it.
    private function updateAnim() as Void {
        var want = _marqueeOn || _spinning;
        if (want && !_animRunning) {
            _anim.start(method(:onAnimTick), ANIM_TICK_MS, true);
            _animRunning = true;
        } else if (!want && _animRunning) {
            _anim.stop();
            _animRunning = false;
        }
    }

    function onAnimTick() as Void {
        var redraw = false;
        if (_spinning) {
            _spin = (_spin + SPIN_STEP_DEG) % 360;
            redraw = true;
        }
        if (_marqueeOn) {
            var now = System.getTimer();
            if (_phase == HOLD_START) {
                if (now - _phaseStart >= MARQUEE_START_MS) {
                    _phase = SCROLLING;
                }
            } else if (_phase == SCROLLING) {
                var step = px(MARQUEE_STEP_PX);
                _offset += step < 2 ? 2 : step;
                if (_offset >= _maxOffset) {
                    _offset = _maxOffset;
                    _phase = HOLD_END;
                    _phaseStart = now;
                }
                redraw = true;
            } else if (now - _phaseStart >= MARQUEE_END_MS) {
                // End hold finished: back to the start and hold again.
                _phase = HOLD_START;
                _phaseStart = now;
                _offset = 0;
                redraw = true;
            }
        }
        if (redraw) {
            WatchUi.requestUpdate();
        }
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        var minDim = dc.getWidth() < dc.getHeight() ? dc.getWidth() : dc.getHeight();
        _k = minDim / 454.0;

        var m = _model;
        if (m.stops.size() > 0) {
            drawStop(dc, m.stops[m.index], m.index, m.stops.size());
            finishMarqueeFrame(m.stops[m.index]["id"]);
            drawFooter(dc);
            setSpinning(m.isRefreshing() && !m.quiet);
            return;
        }
        setSpinning(false);

        switch (m.status) {
            case STATUS_GPS: {
                // A 30 s countdown, then "Still looking" until the search gives up.
                var left = m.countdownSeconds();
                if (left > 0) {
                    drawMessage(dc, str(Rez.Strings.FindingGps), str(Rez.Strings.FindingGpsHint),
                        left.toString());
                } else {
                    drawMessage(dc, str(Rez.Strings.StillLooking), str(Rez.Strings.StillLookingHint), null);
                }
                break;
            }
            case STATUS_NO_GPS:
                drawMessage(dc, str(Rez.Strings.NoGps), str(Rez.Strings.NoGpsHint), null);
                break;
            case STATUS_LOADING:
                drawMessage(dc, str(Rez.Strings.Loading), "", null);
                break;
            case STATUS_READY:
                drawMessage(dc, str(Rez.Strings.NoStops), str(Rez.Strings.NoStopsHint), null);
                break;
            default:
                drawMessage(dc, m.errorTitle != null ? m.errorTitle as String : "",
                    m.errorHint != null ? m.errorHint as String : "", null);
                break;
        }
    }

    // count: optional big number under the title (the GPS countdown).
    private function drawMessage(dc as Dc, title as String, hint as String, count as String?) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cy = h / 2;
        var hx = dc.getFontHeight(Graphics.FONT_XTINY);
        // App name (not a CTA mark: CTA's developer guidelines forbid using its logo).
        dc.setColor(CTA_BLUE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, cy - px(120) - hx, Graphics.FONT_XTINY, str(Rez.Strings.AppName),
            Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var y = drawWrapped(dc, title, Graphics.FONT_SMALL, w / 2, cy - px(115), w - px(100));
        if (count != null) {
            dc.setColor(CTA_BLUE, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, y, Graphics.FONT_NUMBER_MILD, count, Graphics.TEXT_JUSTIFY_CENTER);
            y += dc.getFontHeight(Graphics.FONT_NUMBER_MILD);
        }
        if (hint.length() > 0) {
            dc.setColor(GRAY, Graphics.COLOR_TRANSPARENT);
            y = drawWrapped(dc, hint, Graphics.FONT_XTINY, w / 2, y + px(8), w - px(110));
        }
        // Required notice, under the message on every message screen (including startup),
        // kept high enough that the round screen is still wide for its two lines.
        var noticeY = y + hx / 2;
        dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
        drawWrapped(dc, str(Rez.Strings.NotEndorsed), Graphics.FONT_XTINY, w / 2, noticeY,
            chordWidth(w, h, noticeY + 2 * hx) - px(30));
    }

    // Layout is computed from font heights, since users can scale fonts on the watch.
    private function drawStop(dc as Dc, stop as Dictionary, idx as Number, count as Number) as Void {
        var w = dc.getWidth();
        var h = dc.getHeight();
        var cx = w / 2;
        var isTrain = "train".equals(stop["type"]);
        var hx = dc.getFontHeight(Graphics.FONT_XTINY);
        var ht = dc.getFontHeight(Graphics.FONT_TINY);
        var hs = dc.getFontHeight(Graphics.FONT_SMALL);

        // Page indicator, or a spinning circle arrow while refreshing.
        var y = h / 20;
        if (_model.isRefreshing() && !_model.quiet) {
            drawSpinner(dc, cx, y + hx / 2, hx * 36 / 100);
        } else {
            dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
            dc.drawText(cx, y, Graphics.FONT_XTINY, (idx + 1).toString() + "/" + count.toString(),
                Graphics.TEXT_JUSTIFY_CENTER);
        }

        // "TRAIN  300 ft"
        y += hx * 85 / 100;
        var kind = str(isTrain ? Rez.Strings.Train : Rez.Strings.Bus);
        dc.setColor(isTrain ? CTA_BLUE : GRAY, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, y, Graphics.FONT_XTINY, kind + "  " + formatDistance(stop["dist"] as Number),
            Graphics.TEXT_JUSTIFY_CENTER);

        // Stop name: centered if it fits, otherwise a scrolling marquee.
        y += hx * 85 / 100;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        var nameW = chordWidth(w, h, y) - px(40);
        drawMarquee(dc, stop["name"] as String, Graphics.FONT_SMALL, cx - nameW / 2, y, nameW, hs, true);

        y += hs + px(4);
        dc.setColor(0x333333, Graphics.COLOR_TRANSPARENT);
        dc.drawLine(cx - px(150), y, cx + px(150), y);
        y += px(6);

        var footerTop = h - h / 20 - hx - px(4);
        var arrivals = countedDown(stop["arrivals"] as Array<Dictionary>?);
        if (arrivals.size() == 0) {
            var note = stop["note"] instanceof String ? stop["note"] as String : str(Rez.Strings.NoArrivals);
            dc.setColor(GRAY, Graphics.COLOR_TRANSPARENT);
            drawWrapped(dc, note, Graphics.FONT_SMALL, cx, (y + footerTop) / 2 - hs, w - px(120));
            return;
        }

        // Each row: route (+ bus direction) and minutes on one line, destination below.
        var rowH = ht * 80 / 100 + hx * 85 / 100;
        for (var i = 0; i < arrivals.size() && i < 3 && y + rowH <= footerTop; i++) {
            var a = arrivals[i];
            // Narrowest point of this row, whether it sits above or below the center.
            var chord = chordWidth(w, h, y);
            var chordBottom = chordWidth(w, h, y + rowH);
            var half = (chordBottom < chord ? chordBottom : chord) / 2 - px(22);
            var left = cx - half;
            var right = cx + half;

            // Route: trains get a badge in the official line color, buses plain white text.
            var route = a["route"] as String;
            if (isTrain) {
                drawLineBadge(dc, route, left, y, ht);
            } else {
                var label = route;
                if (a["dir"] instanceof String) {
                    label = label + " " + a["dir"];
                }
                dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
                dc.drawText(left, y, Graphics.FONT_TINY, label, Graphics.TEXT_JUSTIFY_LEFT);
            }

            // Minutes, right-aligned. Orange if delayed, gray if schedule-based.
            var min = a["min"] as Number;
            var minText = min <= 0 ? str(Rez.Strings.Due) : min.toString() + " " + str(Rez.Strings.Min);
            var minColor = a["dly"] == true ? DELAY : (a["sch"] == true ? GRAY : Graphics.COLOR_WHITE);
            dc.setColor(minColor, Graphics.COLOR_TRANSPARENT);
            dc.drawText(right, y, Graphics.FONT_TINY, minText, Graphics.TEXT_JUSTIFY_RIGHT);

            // Destination under the route; scrolls if too long.
            dc.setColor(GRAY, Graphics.COLOR_TRANSPARENT);
            drawMarquee(dc, a["dest"] as String, Graphics.FONT_XTINY, left, y + ht * 80 / 100,
                right - left, hx, false);
            y += rowH + px(4);
        }
    }

    // Scales a distance written for a 454 px screen to this one.
    private function px(n as Number) as Number {
        return (n * _k + 0.5).toNumber();
    }

    // Width of the screen at height y: the full width on rectangular screens,
    // the chord of the circle on round ones.
    private function chordWidth(w as Number, h as Number, y as Number) as Number {
        if (System.getDeviceSettings().screenShape == System.SCREEN_SHAPE_RECTANGLE) {
            return w;
        }
        var r = w / 2.0;
        var dy = (y - h / 2.0).abs();
        if (dy >= r) {
            return 0;
        }
        return (2 * Math.sqrt(r * r - dy * dy)).toNumber();
    }

    // "Updating" while a refresh runs, else the error, else the time of the data.
    private function drawFooter(dc as Dc) as Void {
        var m = _model;
        var text = "";
        var color = DIM;
        if (m.status == STATUS_GPS) {
            var left = m.countdownSeconds();
            text = left > 0 ? str(Rez.Strings.Locating) + " " + left.toString() : str(Rez.Strings.StillLooking);
            color = CTA_BLUE;
        } else if (m.status == STATUS_LOADING && !m.quiet) {
            text = str(Rez.Strings.Updating);
            color = CTA_BLUE;
        } else if (m.status == STATUS_ERROR && m.errorTitle != null) {
            text = m.errorTitle as String;
            color = DELAY;
        } else if (m.status == STATUS_NO_GPS) {
            text = str(Rez.Strings.NoGps);
            color = DELAY;
        } else if (m.updatedAt != null && !m.autoActive()) {
            // Automatic refreshes have paused: say how to get new times.
            text = str(Rez.Strings.StartToUpdate);
            color = CTA_BLUE;
        } else if (m.updatedAt != null) {
            var t = Gregorian.info(m.updatedAt as Time.Moment, Time.FORMAT_SHORT);
            var hour = t.hour;
            if (!System.getDeviceSettings().is24Hour) {
                hour = hour % 12;
                if (hour == 0) {
                    hour = 12;
                }
            }
            text = hour.toString() + ":" + t.min.format("%02d");
        }
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() / 2, dc.getHeight() - dc.getHeight() / 20 - dc.getFontHeight(Graphics.FONT_XTINY), Graphics.FONT_XTINY,
            fit(dc, text, Graphics.FONT_XTINY, px(240)), Graphics.TEXT_JUSTIFY_CENTER);
    }

    // Arrival times counted down by the minutes since they were fetched. Ones that
    // would now be below zero (most likely gone) are left out until the next refresh.
    private function countedDown(arrivals as Array<Dictionary>?) as Array<Dictionary> {
        var out = [] as Array<Dictionary>;
        if (arrivals == null) {
            return out;
        }
        var elapsed = _model.minutesSinceFetch();
        for (var i = 0; i < arrivals.size(); i++) {
            var a = arrivals[i];
            var min = (a["min"] as Number) - elapsed;
            if (min >= 0) {
                var copy = {} as Dictionary;
                var keys = a.keys();
                for (var k = 0; k < keys.size(); k++) {
                    copy[keys[k]] = a[keys[k]];
                }
                copy["min"] = min;
                out.add(copy);
            }
        }
        return out;
    }

    // --- refresh spinner ---

    private function setSpinning(on as Boolean) as Void {
        if (on != _spinning) {
            _spinning = on;
            _spin = 0;
            updateAnim();
        }
    }

    // A circular arrow (a 290 degree arc with an arrowhead), rotated by _spin.
    private function drawSpinner(dc as Dc, cx as Number, cy as Number, r as Number) as Void {
        var start = (90 - _spin + 360) % 360;   // arc starts here and runs clockwise
        var end = (start - 290 + 360) % 360;
        var pen = r / 4 < 2 ? 2 : r / 4;
        dc.setColor(CTA_BLUE, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(pen);
        dc.drawArc(cx, cy, r, Graphics.ARC_CLOCKWISE, start, end);
        dc.setPenWidth(1);
        // Arrowhead at the end of the arc, pointing along the clockwise direction.
        var a = Math.toRadians(end);
        var px0 = cx + r * Math.cos(a);
        var py0 = cy - r * Math.sin(a);
        var tx = Math.sin(a);                   // clockwise tangent, screen coordinates
        var ty = Math.cos(a);
        var nx = Math.cos(a);                   // outward normal
        var ny = -Math.sin(a);
        var s = r * 0.75;
        dc.fillPolygon([
            [(px0 + tx * s).toNumber(), (py0 + ty * s).toNumber()],
            [(px0 + nx * s * 0.8).toNumber(), (py0 + ny * s * 0.8).toNumber()],
            [(px0 - nx * s * 0.8).toNumber(), (py0 - ny * s * 0.8).toNumber()]
        ]);
    }

    // --- helpers ---

    private function str(id as ResourceId) as String {
        return WatchUi.loadResource(id) as String;
    }

    // Meters -> "300 ft" / "0.3 mi" or "90 m" / "0.6 km", following the watch's unit setting.
    private function formatDistance(meters as Number) as String {
        if (System.getDeviceSettings().distanceUnits == System.UNIT_STATUTE) {
            var feet = meters * 3.28084;
            if (feet < 1000) {
                return ((feet / 10).toNumber() * 10).toString() + " ft";
            }
            return (meters / 1609.344).format("%.1f") + " mi";
        }
        if (meters < 1000) {
            return meters.toString() + " m";
        }
        return (meters / 1000.0).format("%.1f") + " km";
    }

    // Official CTA 'L' route colors, used exactly as published (CTA's developer
    // guidelines allow "proper CTA 'L' route colors"). Shown as a filled badge with
    // contrasting text so the darker colors still read on a black screen.
    private function lineColor(line as String) as Number {
        if (line.equals("Red")) { return 0xC60C30; }
        if (line.equals("Blue")) { return 0x00A1DE; }
        if (line.equals("Brown")) { return 0x62361B; }
        if (line.equals("Green")) { return 0x009B3A; }
        if (line.equals("Orange")) { return 0xF9461C; }
        if (line.equals("Purple")) { return 0x522398; }
        if (line.equals("Pink")) { return 0xE27EA6; }
        if (line.equals("Yellow")) { return 0xF9E300; }
        return 0x565A5C; // unknown line: neutral gray
    }

    // Yellow and Pink are light: dark text on them, white text on the rest.
    private function lineTextColor(line as String) as Number {
        return (line.equals("Yellow") || line.equals("Pink")) ? Graphics.COLOR_BLACK : Graphics.COLOR_WHITE;
    }

    private function drawLineBadge(dc as Dc, line as String, x as Number, y as Number, rowFontH as Number) as Void {
        var padX = px(10);
        var textW = dc.getTextWidthInPixels(line, Graphics.FONT_TINY);
        var badgeH = rowFontH * 78 / 100;
        var badgeY = y + rowFontH * 11 / 100;
        dc.setColor(lineColor(line), Graphics.COLOR_TRANSPARENT);
        dc.fillRoundedRectangle(x, badgeY, textW + 2 * padX, badgeH, badgeH / 4);
        dc.setColor(lineTextColor(line), Graphics.COLOR_TRANSPARENT);
        dc.drawText(x + padX, badgeY + badgeH / 2, Graphics.FONT_TINY, line,
            Graphics.TEXT_JUSTIFY_LEFT | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    // Truncates text with "…" so it fits in maxWidth pixels.
    private function fit(dc as Dc, text as String, font as Graphics.FontType, maxWidth as Number) as String {
        if (dc.getTextWidthInPixels(text, font) <= maxWidth) {
            return text;
        }
        var s = text;
        while (s.length() > 1 && dc.getTextWidthInPixels(s + "…", font) > maxWidth) {
            s = s.substring(0, s.length() - 1) as String;
        }
        return s + "…";
    }

    // Word-wraps text into lines that fit maxWidth, centered at x, starting at y.
    // Returns the y just below the last line.
    private function drawWrapped(dc as Dc, text as String, font as Graphics.FontType,
            x as Number, y as Number, maxWidth as Number) as Number {
        var lineHeight = dc.getFontHeight(font);
        var line = "";
        var rest = text;
        while (rest.length() > 0) {
            var sp = rest.find(" ");
            var word = sp == null ? rest : rest.substring(0, sp) as String;
            rest = sp == null ? "" : rest.substring(sp + 1, rest.length()) as String;
            var candidate = line.length() == 0 ? word : line + " " + word;
            if (line.length() > 0 && dc.getTextWidthInPixels(candidate, font) > maxWidth) {
                dc.drawText(x, y, font, line, Graphics.TEXT_JUSTIFY_CENTER);
                y += lineHeight;
                line = word;
            } else {
                line = candidate;
            }
        }
        if (line.length() > 0) {
            dc.drawText(x, y, font, line, Graphics.TEXT_JUSTIFY_CENTER);
            y += lineHeight;
        }
        return y; // just below the last line
    }
}
