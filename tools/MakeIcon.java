import java.awt.BasicStroke;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.geom.Ellipse2D;
import java.awt.geom.RoundRectangle2D;
import java.awt.image.BufferedImage;
import java.io.File;
import javax.imageio.ImageIO;

/**
 * Draws the app icon: a train front over a strip of 'L' line colors.
 * Original artwork: no CTA logo or wordmark (CTA's developer guidelines forbid them;
 * line colors are allowed).
 *
 * Usage: java tools/MakeIcon.java <size> <output.png> [--square]
 *   65  -> watch launcher icon (transparent corners)
 *   500 --square -> Connect IQ Store cover image (solid background)
 */
public class MakeIcon {
    static final Color BG = new Color(0x1B2430);
    static final Color BODY = new Color(0xF2F4F7);
    static final Color GLASS = new Color(0x1B2430);
    static final Color LIGHT = new Color(0xFFD54F);
    static final int[] LINES = {0xC60C30, 0x00A1DE, 0x62361B, 0x009B3A, 0xF9461C, 0x522398, 0xE27EA6, 0xF9E300};

    public static void main(String[] args) throws Exception {
        int s = Integer.parseInt(args[0]);
        boolean square = args.length > 2 && args[2].equals("--square");
        BufferedImage im = new BufferedImage(s, s, BufferedImage.TYPE_INT_ARGB);
        Graphics2D g = im.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_STROKE_CONTROL, RenderingHints.VALUE_STROKE_PURE);
        double u = s / 100.0; // design on a 100x100 grid

        // Background: full square for the store, rounded tile for the watch.
        g.setColor(BG);
        if (square) g.fillRect(0, 0, s, s);
        else g.fill(new RoundRectangle2D.Double(0, 0, s, s, 30 * u, 30 * u));

        // Train front.
        g.setColor(BODY);
        g.fill(new RoundRectangle2D.Double(26 * u, 14 * u, 48 * u, 56 * u, 18 * u, 18 * u));
        // Windshield.
        g.setColor(GLASS);
        g.fill(new RoundRectangle2D.Double(32 * u, 21 * u, 36 * u, 20 * u, 8 * u, 8 * u));
        // Headlights.
        g.setColor(LIGHT);
        g.fill(new Ellipse2D.Double(33 * u, 52 * u, 9 * u, 9 * u));
        g.fill(new Ellipse2D.Double(58 * u, 52 * u, 9 * u, 9 * u));
        // Wheels / skirt.
        g.setColor(BODY);
        g.setStroke(new BasicStroke((float) (5 * u), BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
        g.drawLine((int) (34 * u), (int) (74 * u), (int) (29 * u), (int) (80 * u));
        g.drawLine((int) (66 * u), (int) (74 * u), (int) (71 * u), (int) (80 * u));

        // Line-color strip.
        double x = 14 * u, w = 72 * u / LINES.length;
        for (int c : LINES) {
            g.setColor(new Color(c));
            g.fill(new java.awt.geom.Rectangle2D.Double(x, 84 * u, w + 0.5, 6 * u));
            x += w;
        }
        g.dispose();
        File out = new File(args[1]);
        if (out.getParentFile() != null) out.getParentFile().mkdirs();
        ImageIO.write(im, "png", out);
        System.out.println("Wrote " + out + " (" + s + "x" + s + ")");
    }
}
