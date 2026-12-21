import java.awt.BasicStroke;
import java.awt.Color;
import java.awt.Font;
import java.awt.FontMetrics;
import java.awt.GradientPaint;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.Shape;
import java.awt.geom.Ellipse2D;
import java.awt.image.BufferedImage;
import java.io.File;
import javax.imageio.ImageIO;

/**
 * Draws the Connect IQ Store hero image (1440x720): name and tagline on the left,
 * two watch screenshots on the right, and a strip of 'L' line colors at the bottom.
 * Original artwork: no CTA logo (CTA's developer guidelines forbid it; line colors are
 * allowed) and no Garmin product photos. Carries the required "not endorsed" notice.
 *
 * Usage: java tools/MakeHero.java <left-screen.png> <right-screen.png> <output.png>
 *   e.g. java tools/MakeHero.java store/screen-1.png store/screen-3.png store/hero.png
 */
public class MakeHero {
    static final int W = 1440, H = 720;
    static final Color BG_TOP = new Color(0x1B2430);
    static final Color BG_BOTTOM = new Color(0x0E141B);
    static final Color TITLE = new Color(0xFFFFFF);
    static final Color TEXT = new Color(0xC3CBD6);
    static final Color DIM = new Color(0x7D8794);
    static final Color ACCENT = new Color(0x00A1DE);
    static final Color BEZEL = new Color(0x2E3742);
    static final int[] LINES = {0xC60C30, 0x00A1DE, 0x62361B, 0x009B3A, 0xF9461C, 0x522398, 0xE27EA6, 0xF9E300};

    public static void main(String[] args) throws Exception {
        BufferedImage front = ImageIO.read(new File(args[0]));
        BufferedImage back = ImageIO.read(new File(args[1]));
        BufferedImage im = new BufferedImage(W, H, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = im.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BICUBIC);

        g.setPaint(new GradientPaint(0, 0, BG_TOP, 0, H, BG_BOTTOM));
        g.fillRect(0, 0, W, H);

        // Line-color strip along the bottom.
        int stripH = 14, segW = W / LINES.length;
        for (int i = 0; i < LINES.length; i++) {
            g.setColor(new Color(LINES[i]));
            g.fillRect(i * segW, H - stripH, i == LINES.length - 1 ? W - i * segW : segW, stripH);
        }

        // Two watches side by side, so both screens can be read in full.
        drawWatch(g, front, 880, 345, 320);
        drawWatch(g, back, 1235, 345, 320);

        // Text block.
        int x = 90;
        g.setColor(ACCENT);
        g.setFont(new Font("SansSerif", Font.BOLD, 26));
        g.drawString("FOR CTA RIDERS", x, 200);
        g.setColor(TITLE);
        g.setFont(new Font("SansSerif", Font.BOLD, 76));
        g.drawString("Chicago", x, 285);
        g.drawString("Arrivals", x, 370);
        g.setColor(TEXT);
        g.setFont(new Font("SansSerif", Font.PLAIN, 32));
        int y = drawWrapped(g, "Live 'L' train and bus arrivals for the stops around you, right on your wrist.", x, 440, 560);
        g.setColor(DIM);
        g.setFont(new Font("SansSerif", Font.PLAIN, 20));
        drawWrapped(g, "Data provided by CTA. Neither made nor endorsed by the CTA (Chicago Transit Authority).", x, Math.max(y + 40, 610), 600);

        g.dispose();
        ImageIO.write(im, "png", new File(args[2]));
    }

    // A round screenshot (black outside the circle) inside a simple bezel ring.
    static void drawWatch(Graphics2D g, BufferedImage screen, int cx, int cy, int d) {
        int ring = Math.max(12, d / 22);
        g.setColor(new Color(0, 0, 0, 90)); // soft shadow
        g.fill(new Ellipse2D.Double(cx - d / 2.0 - ring + 8, cy - d / 2.0 - ring + 14, d + 2 * ring, d + 2 * ring));
        g.setColor(BEZEL);
        g.fill(new Ellipse2D.Double(cx - d / 2.0 - ring, cy - d / 2.0 - ring, d + 2 * ring, d + 2 * ring));
        g.setColor(new Color(0x48525E));
        g.setStroke(new BasicStroke(2f));
        g.draw(new Ellipse2D.Double(cx - d / 2.0 - ring, cy - d / 2.0 - ring, d + 2 * ring, d + 2 * ring));
        Shape face = new Ellipse2D.Double(cx - d / 2.0, cy - d / 2.0, d, d);
        g.setColor(Color.BLACK);
        g.fill(face);
        Shape oldClip = g.getClip();
        g.setClip(face);
        g.drawImage(screen, cx - d / 2, cy - d / 2, d, d, null);
        g.setClip(oldClip);
    }

    // Word-wraps text to maxW starting at baseline y; returns the last baseline.
    static int drawWrapped(Graphics2D g, String text, int x, int y, int maxW) {
        FontMetrics fm = g.getFontMetrics();
        StringBuilder line = new StringBuilder();
        for (String word : text.split(" ")) {
            String candidate = line.length() == 0 ? word : line + " " + word;
            if (line.length() > 0 && fm.stringWidth(candidate) > maxW) {
                g.drawString(line.toString(), x, y);
                y += fm.getHeight();
                line = new StringBuilder(word);
            } else {
                line = new StringBuilder(candidate);
            }
        }
        if (line.length() > 0) g.drawString(line.toString(), x, y);
        return y;
    }
}
