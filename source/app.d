import cairo.Context : Context;
import cairo.Surface : Surface;
import cairo.Types : cairo_line_cap_t;
import gdk.Cairo : surfaceCreateFromPixbuf;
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
import std.math : PI, cos, sin, sqrt;

private enum double centerX = 87;
private enum double centerY = 164;
private enum double fullTurn = 2 * PI;

// Each radius is measured along its 30-degree ray (1 through 12).
// The four labels on the left use the intersections with one straight line.
private immutable double[12] hourRadii = [
    65, 41, 34, 34, 37, 40, 54, leftRadius(8), leftRadius(9),
    leftRadius(10), leftRadius(11), 81.5
];
// The Barlow numeral sheet has twelve 160px cells rendered at 8×.
private enum int numeralCell = 160;
private enum double numeralScale = 8;

private double leftRadius(int hour)
{
    // From the pivot, the line crosses 35 pixels to the left at 9 o'clock
    // and follows the slope of the red stem: x = -35 - sqrt(3)/4 * y.
    double angle = fullTurn * hour / 12;
    return 35 / (sqrt(3.0) / 4 * cos(angle) - sin(angle));
}

void main(string[] args)
{
    Main.init(args);
    auto backgroundImage = loadPng(import("D-dman.png"));
    auto imageWidth = backgroundImage.getWidth();
    auto imageHeight = backgroundImage.getHeight();
    auto background = surfaceCreateFromPixbuf(backgroundImage, 1, null);
    auto numeralSheet = loadPng(import("clock-numerals.png"));
    Surface[hourRadii.length] numerals;
    foreach (index, ref numeral; numerals)
    {
        auto cell = numeralSheet.newSubpixbuf(cast(int) index * numeralCell, 0,
            numeralCell, numeralCell);
        numeral = surfaceCreateFromPixbuf(cell, 1, null);
    }

    auto window = new MainWindow("D-man-o'clock");
    auto canvas = new DrawingArea(150, 245);
    window.setDefaultSize(340, 540);
    window.add(canvas);
    canvas.addOnDraw((Scoped!Context context, Widget widget) {
        drawClock(context, widget, background, imageWidth, imageHeight, numerals[]);
        return true;
    });
    canvas.addTickCallback((Widget widget, FrameClock frame) {
        widget.queueDraw();
        return true;
    });
    window.showAll();
    Main.run();
}

private Pixbuf loadPng(string data)
{
    auto loader = new PixbufLoader();
    enforce(loader.write(data.dup) && loader.close(), "Could not decode a clock image");
    return loader.getPixbuf();
}

private void drawClock(Context context, Widget widget, Surface background,
    double imageWidth, double imageHeight, Surface[] numerals)
{
    // Fit the entire image and its overlays with a single uniform transform.
    enum double padding = 12;
    double width = widget.getAllocatedWidth();
    double height = widget.getAllocatedHeight();
    double scale = min((width - 2 * padding) / imageWidth,
        (height - 2 * padding) / imageHeight);

    context.save();
    context.setSourceRgb(1, 0.961, 0.922);
    context.paint();
    context.translate((width - imageWidth * scale) / 2,
        (height - imageHeight * scale) / 2);
    context.scale(scale, scale);
    context.setSourceSurface(background, 0, 0);
    context.paint();

    drawHourLabels(context, numerals);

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

private void drawHourLabels(Context context, Surface[] numerals)
{
    enum double halfCell = numeralCell / (2 * numeralScale);
    foreach (index, numeral; numerals)
    {
        double angle = fullTurn * (index + 1) / hourRadii.length;
        double x = centerX + hourRadii[index] * sin(angle);
        double y = centerY - hourRadii[index] * cos(angle);

        context.save();
        context.translate(x - halfCell, y - halfCell);
        context.scale(1 / numeralScale, 1 / numeralScale);
        context.setSourceSurface(numeral, 0, 0);
        context.paint();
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
