import cairo.Context : Context;
import cairo.Types : cairo_font_slant_t, cairo_font_weight_t, cairo_line_cap_t,
    cairo_text_extents_t;
import gdk.Cairo : setSourcePixbuf;
import gdk.FrameClock : FrameClock;
import gdkpixbuf.Pixbuf : Pixbuf;
import gdkpixbuf.PixbufLoader : PixbufLoader;
import glib.c.types : Scoped;
import gtk.DrawingArea : DrawingArea;
import gtk.Main : Main;
import gtk.MainWindow : MainWindow;
import gtk.Widget : Widget;
import std.algorithm.comparison : min;
import std.datetime.systime : Clock;
import std.exception : enforce;
import std.math : PI, cos, sin;

private enum double centerX = 87;
private enum double centerY = 164;
private enum double fullTurn = 2 * PI;

// Radii in source-image pixels, measured along each 30-degree ray
// (1 through 12) so the glyphs fit the irregular red band.
private immutable double[12] hourRadii = [65, 41, 34, 33, 35, 40, 53, 46, 32, 33, 43, 83];
private immutable string[12] hourLabels = [
    "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12"
];

void main(string[] args)
{
    Main.init(args);
    auto loader = new PixbufLoader();
    enforce(loader.write(import("D-dman.png").dup) && loader.close(),
        "Could not load the clock background");
    auto background = loader.getPixbuf();

    auto window = new MainWindow("D-man-o'clock");
    auto canvas = new DrawingArea(150, 245);
    window.setDefaultSize(340, 540);
    window.add(canvas);
    canvas.addOnDraw((Scoped!Context context, Widget widget) {
        drawClock(context, widget, background);
        return true;
    });
    canvas.addTickCallback((Widget widget, FrameClock frame) {
        widget.queueDraw();
        return true;
    });
    window.showAll();
    Main.run();
}

private void drawClock(Context context, Widget widget, Pixbuf background)
{
    // Fit the entire image and its overlays with a single uniform transform.
    enum double padding = 12;
    double width = widget.getAllocatedWidth();
    double height = widget.getAllocatedHeight();
    double imageWidth = background.getWidth();
    double imageHeight = background.getHeight();
    double scale = min((width - 2 * padding) / imageWidth,
        (height - 2 * padding) / imageHeight);

    context.save();
    context.setSourceRgb(1, 0.961, 0.922);
    context.paint();
    context.translate((width - imageWidth * scale) / 2,
        (height - imageHeight * scale) / 2);
    context.scale(scale, scale);
    setSourcePixbuf(context, background, 0, 0);
    context.paint();

    drawHourLabels(context);

    auto now = Clock.currTime();
    double seconds = now.second + now.fracSecs.total!"hnsecs" / 10_000_000.0;
    double minutes = now.minute + seconds / 60;
    double hours = now.hour % 12 + minutes / 60;
    context.setLineCap(cairo_line_cap_t.ROUND);
    drawHand(context, hours / 12, 16, 4.1, [1, 0.92, 0.81]);
    drawHand(context, minutes / 60, 22, 2.8, [1, 0.92, 0.81]);
    drawHand(context, seconds / 60, 28, 1.4, [1, 0.28, 0.21]);

    context.arc(centerX, centerY, 2.5, 0, fullTurn);
    context.setSourceRgb(0.145, 0.043, 0.043);
    context.fillPreserve();
    context.setLineWidth(0.85);
    context.setSourceRgb(1, 0.92, 0.81);
    context.stroke();
    context.restore();
}

private void drawHourLabels(Context context)
{
    // Dark warm red (#250b0b): same hue family, with contrast on #ff0000.
    context.setSourceRgb(37 / 255.0, 11 / 255.0, 11 / 255.0);
    context.selectFontFace("Sans", cairo_font_slant_t.NORMAL, cairo_font_weight_t.BOLD);
    context.setFontSize(10);
    foreach (index, label; hourLabels)
    {
        double angle = fullTurn * (index + 1) / hourLabels.length;
        double x = centerX + hourRadii[index] * sin(angle);
        double y = centerY - hourRadii[index] * cos(angle);
        cairo_text_extents_t ink;
        context.textExtents(label, &ink);

        // Keep platform font variants within the measured red area.
        double maxWidth = label.length == 1 ? 6.0 : 12.0;
        double fit = min(1.0, maxWidth / ink.width, 8.0 / ink.height);
        context.save();
        context.translate(x, y);
        context.scale(fit, fit);
        context.moveTo(-ink.xBearing - ink.width / 2, -ink.yBearing - ink.height / 2);
        context.textPath(label);
        context.fill();
        context.restore();
    }
}

private void drawHand(Context context, double turns, double length, double width,
    double[3] color)
{
    double angle = fullTurn * turns;
    context.moveTo(centerX, centerY);
    context.lineTo(centerX + length * sin(angle), centerY - length * cos(angle));
    context.setSourceRgb(0.145, 0.043, 0.043);
    context.setLineWidth(width + 1.5);
    context.strokePreserve();
    context.setSourceRgb(color[0], color[1], color[2]);
    context.setLineWidth(width);
    context.stroke();
}
