# Draws the app's icons, splash screens and interface artwork.
# Glows, fades and rounded corners are drawn here once, so the TV only has to show pictures.
# Only needed when the look changes. Sizes must match the components that use them.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$out = Join-Path (Split-Path -Parent $PSScriptRoot) 'images'
New-Item -ItemType Directory -Force $out | Out-Null

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public static class Artwork {
    public static string Dir;
    static readonly double[] Page = { 5, 6, 8 };
    static readonly double[] Blue = { 0, 168, 255 };
    static readonly double[] White = { 255, 255, 255 };
    // Glows reach this far outside a card or button.
    const int Margin = 18;

    static double Clamp(double v) { return Math.Max(0, Math.Min(1, v)); }
    static double Smooth(double v) { v = Clamp(v); return v * v * (3 - 2 * v); }
    static double Mix(double a, double b, double t) { return a + (b - a) * t; }

    // Fills a picture from a function giving red, green, blue (0-255) and alpha (0-1).
    static Bitmap Paint(int w, int h, Func<int, int, double[]> pixel) {
        var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        var data = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, bmp.PixelFormat);
        var bytes = new byte[data.Stride * h];
        // A trace of noise hides banding in dark gradients.
        var rnd = new Random(7);
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            var c = pixel(x, y);
            int i = y * data.Stride + x * 4;
            double n = rnd.NextDouble();
            bytes[i] = (byte)Math.Min(255, c[2] + n); bytes[i + 1] = (byte)Math.Min(255, c[1] + n); bytes[i + 2] = (byte)Math.Min(255, c[0] + n);
            double a = Clamp(c[3]) * 255;
            bytes[i + 3] = (byte)(a <= 0 ? 0 : Math.Min(255, a + n));
        }
        Marshal.Copy(bytes, 0, data.Scan0, bytes.Length);
        bmp.UnlockBits(data);
        return bmp;
    }

    static void Png(Bitmap b, string name) { b.Save(Path.Combine(Dir, name), ImageFormat.Png); b.Dispose(); }
    static void Jpeg(Bitmap b, string name, long quality) {
        using (var flat = new Bitmap(b.Width, b.Height, PixelFormat.Format24bppRgb)) {
            using (var g = Graphics.FromImage(flat)) g.DrawImage(b, 0, 0, b.Width, b.Height);
            var p = new EncoderParameters(1);
            p.Param[0] = new EncoderParameter(Encoder.Quality, quality);
            flat.Save(Path.Combine(Dir, name), Array.Find(ImageCodecInfo.GetImageEncoders(), c => c.MimeType == "image/jpeg"), p);
        }
        b.Dispose();
    }

    // Distance to the edge of a rounded box: negative inside, positive outside.
    static double Edge(double x, double y, double left, double top, double w, double h, double r) {
        double qx = Math.Abs(x + .5 - left - w / 2) - w / 2 + r, qy = Math.Abs(y + .5 - top - h / 2) - h / 2 + r;
        return Math.Sqrt(Math.Pow(Math.Max(qx, 0), 2) + Math.Pow(Math.Max(qy, 0), 2)) + Math.Min(Math.Max(qx, qy), 0) - r;
    }

    static double[] Over(double[] top, double ta, double[] under, double ua) {
        ta = Clamp(ta); ua = Clamp(ua);
        double a = ta + ua * (1 - ta);
        if (a <= 0) return new double[] { 0, 0, 0, 0 };
        var c = new double[4];
        for (int i = 0; i < 3; i++) c[i] = (top[i] * ta + under[i] * ua * (1 - ta)) / a;
        c[3] = a;
        return c;
    }

    // Blue outline with a soft glow outside it.
    public static void Ring(int w, int h, double r, string name) {
        Png(Paint(w + Margin * 2, h + Margin * 2, (x, y) => {
            double d = Edge(x, y, Margin, Margin, w, h, r);
            double line = Clamp(2 - Math.Abs(d));
            double glow = d > 0 ? .5 * Math.Exp(-d * d / 60) * Clamp((Margin - d) / 5) : .22 * Math.Exp(-d * d / 40);
            return Over(new double[] { 40, 184, 255 }, line, Blue, glow);
        }), name);
    }

    // Lies over a card's picture: page colour outside the corners, a faint border, and shade behind text.
    public static void Mask(int w, int h, double r, double shade, string name) {
        Png(Paint(w, h, (x, y) => {
            double d = Edge(x, y, 0, 0, w, h, r);
            double dark = shade * Smooth((double)y / h * 1.5 - .4);
            double border = .09 * Clamp(1.5 - Math.Abs(d + 1));
            var inside = Over(White, border, Page, dark);
            return Over(Page, Clamp(d + .5), inside, inside[3]);
        }), name);
    }

    public static void Pill(int w, int h, string kind, string name) {
        Png(Paint(w + Margin * 2, h + Margin * 2, (x, y) => {
            double d = Edge(x, y, Margin, Margin, w, h, h / 2.0);
            double inside = Clamp(.5 - d);
            double line = Clamp(1.8 - Math.Abs(d + 1));
            double t = Clamp((double)(y - Margin) / h);
            if (kind == "glass") return Over(White, line * .14, new double[] { 24, 30, 42 }, inside * .72);
            if (kind == "current") return Over(White, 0, White, inside * .06);
            double glow = d > 0 ? .55 * Math.Exp(-d * d / 60) * Clamp((Margin - d) / 5) : 0;
            double[] fill = kind == "nav"
                ? new double[] { Mix(4, 2, t), Mix(58, 34, t), Mix(104, 62, t) }
                : new double[] { Mix(0, 0, t), Mix(128, 82, t), Mix(226, 164, t) };
            var body = Over(fill, inside, Blue, glow);
            return Over(new double[] { 70, 196, 255 }, line, body, body[3]);
        }), name);
    }

    // Blends the featured picture into the page on its left and bottom. Drawn at half size.
    public static void HeroFade(int w, int h) {
        Png(Paint(w, h, (x, y) => {
            double left = 1 - Smooth((double)x / w / .62), low = Smooth(((double)y / h - .42) / .52);
            double top = .35 * (1 - Smooth((double)y / h / .25));
            return new double[] { 5, 6, 8, 1 - (1 - left) * (1 - low) * (1 - top) };
        }), "hero_fade.png");
    }

    public static void DetailsFade(int w, int h) {
        Png(Paint(w, h, (x, y) => {
            double left = .86 * (1 - Smooth((double)x / w / .75)), low = .97 * Smooth(((double)y / h - .3) / .62);
            return new double[] { 5, 6, 8, 1 - (1 - left) * (1 - low) };
        }), "details_fade.png");
    }

    // Dark glass that sweeps away at the bottom, with a thin edge line.
    public static void Sidebar(int w, int h, int edge) {
        Png(Paint(w, h, (x, y) => {
            double right = edge - Math.Pow(Smooth((y - 760) / 320.0), 1.3) * (edge + 30);
            double slope = y > 760 ? 2.2 : 1;
            double d = (x - right) / slope;
            double inside = Clamp(.5 - d);
            double light = .12 + .5 * Math.Exp(-Math.Pow((y - 800) / 170.0, 2));
            double line = Clamp(1.2 - Math.Abs(d)) * light;
            double sheen = d < 0 ? .13 * Math.Exp(d / 34) * light : 0;
            var body = Over(Blue, sheen, new double[] { 8, 11, 16 }, inside * .95);
            return Over(new double[] { 60, 170, 235 }, line, body, body[3]);
        }), "sidebar.png");
    }

    // An invented landscape: sky, a large moon and misty ridges. Stands in for missing artwork.
    public static void Scene(int seed, int w, int h, double moonX, double[] sky, double[] glow, string name) {
        var rnd = new Random(seed * 101);
        const int layers = 5;
        var ridge = new double[layers][];
        for (int l = 0; l < layers; l++) {
            ridge[l] = new double[w];
            double p1 = rnd.NextDouble() * 6, p2 = rnd.NextDouble() * 6, p3 = rnd.NextDouble() * 6, f = 2.2 + rnd.NextDouble() * 2;
            double rough = seed % 2 == 0 ? .5 : 1.5;
            for (int x = 0; x < w; x++) {
                double u = (double)x / h;
                double v = Math.Sin(u * f + p1) * .06 + Math.Sin(u * f * 2.7 + p2) * .026;
                for (int o = 0; o < 5; o++) v += rough * (Math.Abs(Math.Sin(u * 7 * Math.Pow(1.9, o) + p3 * (o + 1))) - .5) * .034 / Math.Pow(1.75, o);
                ridge[l][x] = .5 + l * .105 + v * (1 - l * .08);
            }
        }
        double my = .34, mr = .25;
        var stars = new System.Collections.Generic.HashSet<int>();
        for (int i = 0; i < w * h / 5200; i++) stars.Add(rnd.Next(h / 2) * w + rnd.Next(w));
        Jpeg(Paint(w, h, (x, y) => {
            double v = (double)y / h, dx = (x - moonX * w) / h, dy = v - my, dist = Math.Sqrt(dx * dx + dy * dy);
            var c = new double[4];
            double haze = Math.Exp(-dist * dist / .2) * .75 + .4 * Math.Exp(-Math.Pow((v - .56) / .16, 2));
            for (int i = 0; i < 3; i++) c[i] = Mix(sky[i] * (.35 + v * .9), glow[i], Clamp(haze) * .62);
            if (stars.Contains(y * w + x) && dist > mr) for (int i = 0; i < 3; i++) c[i] = Mix(c[i], 255, .45);
            double moon = Clamp((mr - dist) * h / 1.6);
            if (moon > 0) {
                // Lit from the upper right, with faint markings
                double light = .38 + .62 * Smooth((dx - dy) / mr * .5 + .55);
                double marks = 1 - .1 * (Math.Sin(dx * 31 + Math.Sin(dy * 23) * 2) * Math.Sin(dy * 27 + dx * 9) + 1) / 2;
                for (int i = 0; i < 3; i++) c[i] = Mix(c[i], Math.Min(255, (glow[i] * .6 + 102) * light * marks), moon * .93);
            }
            for (int l = 0; l < layers; l++) {
                double below = (v - ridge[l][x]) * h;
                if (below < -1) continue;
                double near = (double)l / (layers - 1), mist = Math.Exp(-Math.Max(0, below) / h / .1);
                for (int i = 0; i < 3; i++) {
                    double land = Mix(glow[i] * .42 + sky[i] * .4, 5, Math.Pow(near, .55));
                    land = Mix(land, glow[i], (1 - near) * .3 * (1 - mist) + .07 * mist);
                    c[i] = Mix(c[i], land, Clamp(below + 1));
                }
            }
            c[3] = 1;
            return c;
        }), name, 90);
    }

    static Graphics Start(Bitmap b) {
        var g = Graphics.FromImage(b);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        return g;
    }

    static GraphicsPath Box(float x, float y, float w, float h, float r) {
        var p = new GraphicsPath();
        p.AddArc(x, y, r * 2, r * 2, 180, 90); p.AddArc(x + w - r * 2, y, r * 2, r * 2, 270, 90);
        p.AddArc(x + w - r * 2, y + h - r * 2, r * 2, r * 2, 0, 90); p.AddArc(x, y + h - r * 2, r * 2, r * 2, 90, 90);
        p.CloseFigure();
        return p;
    }

    // White line icons on a 40x40 grid. The app tints them.
    // A five-pointed star around (cx, cy), pointing up
    static PointF[] StarPoints(float cx, float cy, float outer, float inner) {
        var points = new PointF[10];
        for (int i = 0; i < 10; i++) {
            double t = -Math.PI / 2 + i * Math.PI / 5;
            float r = i % 2 == 0 ? outer : inner;
            points[i] = new PointF(cx + r * (float)Math.Cos(t), cy + r * (float)Math.Sin(t));
        }
        return points;
    }

    // The collection's frames, around a poster card the size of ring_poster.png: a band just outside the poster's
    // edge, with a sheen for the metals, and a glow.
    public static void Frame(string name, double[] colour, double thickness, double glow, double sheen) {
        Png(Paint(208 + Margin * 2, 312 + Margin * 2, (x, y) => {
            double d = Edge(x, y, Margin, Margin, 208, 312, 14);
            double band = Clamp(d + 1.5) * Clamp(thickness + .5 - d);
            double shine = 1 + sheen * Math.Sin((x * .7 + y) / 26.0);
            var shaded = new double[] { Math.Min(255, colour[0] * shine), Math.Min(255, colour[1] * shine), Math.Min(255, colour[2] * shine) };
            double halo = d > thickness ? glow * Math.Exp(-(d - thickness) * (d - thickness) / 45) * Clamp((Margin - d) / 4) : 0;
            return Over(shaded, band, colour, halo);
        }), "frame_" + name + ".png");
    }

    public static void Icon(string kind) {
        var b = new Bitmap(40, 40, PixelFormat.Format32bppArgb);
        using (var g = Start(b)) using (var pen = new Pen(Color.White, 2.6f)) {
            pen.LineJoin = LineJoin.Round; pen.StartCap = LineCap.Round; pen.EndCap = LineCap.Round;
            if (kind == "home") {
                g.FillPolygon(Brushes.White, new[] { new PointF(20, 5), new PointF(36, 20), new PointF(4, 20) });
                g.FillRectangle(Brushes.White, 9, 19, 8, 16); g.FillRectangle(Brushes.White, 23, 19, 8, 16); g.FillRectangle(Brushes.White, 9, 18, 22, 7);
            } else if (kind == "movies") {
                g.DrawEllipse(pen, 5, 5, 30, 30); g.FillEllipse(Brushes.White, 17.5f, 17.5f, 5, 5);
                for (int i = 0; i < 4; i++) { double t = Math.PI / 4 + i * Math.PI / 2; g.DrawEllipse(pen, 20 + (float)Math.Cos(t) * 9 - 3, 20 + (float)Math.Sin(t) * 9 - 3, 6, 6); }
            } else if (kind == "tv") {
                using (var p = Box(5, 11, 30, 21, 4)) g.DrawPath(pen, p);
                g.DrawLine(pen, 13, 4, 20, 11); g.DrawLine(pen, 27, 4, 20, 11); g.DrawLine(pen, 12, 36, 28, 36);
            } else if (kind == "library") {
                foreach (int x in new[] { 6, 23 }) foreach (int y in new[] { 6, 23 }) using (var p = Box(x, y, 11, 11, 2)) g.DrawPath(pen, p);
            } else if (kind == "settings") {
                g.DrawEllipse(pen, 14.5f, 14.5f, 11, 11); g.DrawEllipse(pen, 8.5f, 8.5f, 23, 23);
                using (var tooth = new Pen(Color.White, 5f)) for (int i = 0; i < 8; i++) { double t = i * Math.PI / 4; float c = (float)Math.Cos(t), s = (float)Math.Sin(t); g.DrawLine(tooth, 20 + c * 12, 20 + s * 12, 20 + c * 16.5f, 20 + s * 16.5f); }
            } else if (kind == "play") {
                g.FillPolygon(Brushes.White, new[] { new PointF(12, 8), new PointF(32, 20), new PointF(12, 32) });
            } else if (kind == "pause") {
                g.FillRectangle(Brushes.White, 11, 8, 6, 24); g.FillRectangle(Brushes.White, 23, 8, 6, 24);
            } else if (kind == "star") {
                g.FillPolygon(Brushes.White, StarPoints(20, 21, 18, 7.5f));
            } else if (kind == "collection") {
                using (var p = Box(9, 4, 22, 32, 3)) g.DrawPath(pen, p);
                g.FillPolygon(Brushes.White, StarPoints(20, 19, 7.5f, 3.2f));
            } else if (kind == "check") {
                using (var thick = new Pen(Color.White, 4f)) g.DrawLines(thick, new[] { new PointF(8, 21), new PointF(17, 30), new PointF(33, 11) });
            } else if (kind == "info") {
                g.DrawEllipse(pen, 6, 6, 28, 28); g.DrawLine(pen, 20, 19, 20, 27); g.FillEllipse(Brushes.White, 18, 11.5f, 4, 4);
            } else if (kind == "restart") {
                g.DrawArc(pen, 8, 8, 24, 24, -60, 300);
                g.FillPolygon(Brushes.White, new[] { new PointF(11, 3), new PointF(13, 15), new PointF(22, 8) });
            } else if (kind == "search") {
                g.DrawEllipse(pen, 6, 6, 21, 21); g.DrawLine(pen, 24.5f, 24.5f, 34, 34);
            } else if (kind == "sort") {
                g.DrawLine(pen, 13, 7, 13, 33); g.DrawLines(pen, new[] { new PointF(7, 13), new PointF(13, 7), new PointF(19, 13) });
                g.DrawLine(pen, 27, 7, 27, 33); g.DrawLines(pen, new[] { new PointF(21, 27), new PointF(27, 33), new PointF(33, 27) });
            } else if (kind == "filter") {
                g.DrawLine(pen, 6, 11, 34, 11); g.DrawLine(pen, 11, 20, 29, 20); g.DrawLine(pen, 16, 29, 24, 29);
            } else if (kind == "roulette") {
                g.DrawEllipse(pen, 6, 9, 28, 28);
                for (int i = 0; i < 4; i++) { double t = i * Math.PI / 4; float c = (float)Math.Cos(t), s = (float)Math.Sin(t); g.DrawLine(pen, 20 - c * 14, 23 - s * 14, 20 + c * 14, 23 + s * 14); }
                g.FillPolygon(Brushes.White, new[] { new PointF(14, 1), new PointF(26, 1), new PointF(20, 9) });
            } else if (kind == "circle") {
                using (var f = new SolidBrush(Color.FromArgb(120, 5, 6, 8))) g.FillEllipse(f, 2, 2, 36, 36);
                g.DrawEllipse(pen, 2, 2, 36, 36);
                g.FillPolygon(Brushes.White, new[] { new PointF(15, 12), new PointF(28, 20), new PointF(15, 28) });
            }
        }
        Png(b, "icon_" + kind + ".png");
    }

    // The MENDEZ word mark, 156 units wide and 46 high, with a blue arc above it.
    static void Logo(Graphics g, float x, float y, float s) { Letters(g, x, y, s); Arc(g, x, y, s); }

    static void Letters(Graphics g, float x, float y, float s) {
        using (var pen = new Pen(Color.White, 3.2f * s)) {
            pen.LineJoin = LineJoin.Miter;
            Func<float, float, PointF> at = (px, py) => new PointF(x + px * s, y + py * s);
            g.DrawLines(pen, new[] { at(2, 46), at(2, 27), at(12.5f, 40), at(23, 27), at(23, 46) });
            foreach (float e in new[] { 34f, 115f }) {
                g.DrawLines(pen, new[] { at(e + 14, 27.6f), at(e, 27.6f), at(e, 44.4f), at(e + 14, 44.4f) });
                g.DrawLine(pen, at(e, 36), at(e + 12, 36));
            }
            g.DrawLines(pen, new[] { at(58, 46), at(58, 27), at(77, 45), at(77, 26) });
            using (var d = new GraphicsPath()) {
                d.AddLine(at(88, 27.6f), at(95, 27.6f));
                d.AddArc(x + 86.6f * s, y + 27.6f * s, 16.8f * s, 16.8f * s, -90, 180);
                d.AddLine(at(95, 44.4f), at(88, 44.4f));
                d.CloseFigure();
                g.DrawPath(pen, d);
            }
            g.DrawLines(pen, new[] { at(138, 27.6f), at(153, 27.6f), at(139, 44.4f), at(155, 44.4f) });
        }
    }

    static void Arc(Graphics g, float x, float y, float s) {
        using (var brush = new LinearGradientBrush(new RectangleF(x - 2 * s, y, 124 * s, 24 * s), Color.FromArgb(0, 0, 168, 255), Color.FromArgb(255, 0, 168, 255), 0f)) {
            var blend = new ColorBlend(3);
            blend.Colors = new[] { Color.FromArgb(0, 0, 168, 255), Color.FromArgb(255, 60, 190, 255), Color.FromArgb(0, 0, 168, 255) };
            blend.Positions = new[] { 0f, .55f, 1f };
            brush.InterpolationColors = blend;
            using (var pen = new Pen(brush, 2.6f * s)) g.DrawArc(pen, x + 2 * s, y + 5 * s, 116 * s, 40 * s, 190, 160);
        }
    }

    public static void LogoFile() {
        var b = new Bitmap(164, 54, PixelFormat.Format32bppArgb);
        using (var g = Start(b)) Logo(g, 3, 3, 1);
        Png(b, "logo.png");
    }

    // The splash screen's logo in parts, so the app can animate it. Positions must match AnimatedLogo.xml.
    public static void LogoParts(float s) {
        int[] left = { -4, 126, 216, 334, 445, 531 }, width = { 107, 71, 99, 83, 71, 91 };
        for (int i = 0; i < 6; i++) {
            var b = new Bitmap(width[i], 119, PixelFormat.Format32bppArgb);
            using (var g = Start(b)) Letters(g, -left[i], -78, s);
            Png(b, "logo_" + i + ".png");
        }
        var arc = new Bitmap(481, 87, PixelFormat.Format32bppArgb);
        using (var g = Start(arc)) Arc(g, 4, -7, s);
        Png(arc, "logo_arc.png");
        // White, so the app can give them the colour of the hour. The glow is drawn at a quarter of its size.
        Png(Paint(250, 140, (x, y) => {
            double dx = (x - 124.5) / 125, dy = (y - 69.5) / 70, d = dx * dx + dy * dy;
            return new double[] { 255, 255, 255, .6 * Math.Exp(-d * 3.2) * Smooth((1 - d) / .5) };
        }), "logo_glow.png");
        Png(Paint(96, 96, (x, y) => {
            double d = Math.Sqrt(Math.Pow(x - 47.5, 2) + Math.Pow(y - 47.5, 2));
            return new double[] { 255, 255, 255, (Clamp(9 - d) + .55 * Math.Exp(-d * d / 260)) * Clamp((47 - d) / 8) };
        }), "logo_light.png");
    }

    // ---- The shows before a movie. Sizes must match BeforeMovie.xml and BeforeMovie.brs. ----

    static double Around(double x, double y, double c) { return Math.Sqrt((x - c) * (x - c) + (y - c) * (y - c)); }

    // Angle from the top of a circle, clockwise, between -pi and pi
    static double FromTop(double x, double y, double c) {
        double a = Math.Atan2(y - c, x - c) + Math.PI / 2;
        return a > Math.PI ? a - 2 * Math.PI : a;
    }

    static Bitmap RingPicture(int size, double r, double width, double[] colour, double alpha, double glow) {
        double c = size / 2.0 - .5;
        return Paint(size, size, (x, y) => {
            double d = Math.Abs(Around(x, y, c) - r);
            return Over(colour, Clamp(width / 2 + .5 - d) * alpha, colour, glow * Math.Exp(-d * d / 260));
        });
    }

    // A light at the top of a circle with a tail behind it. The app turns it clockwise.
    static Bitmap Comet(int size, double r, double tail, double width, double[] colour, double head) {
        double c = size / 2.0 - .5;
        return Paint(size, size, (x, y) => {
            double a = FromTop(x, y, c), d = Math.Abs(Around(x, y, c) - r);
            double fade = a <= 0 && a >= -tail ? Math.Pow(1 + a / tail, 2) : 0;
            double trail = (Clamp(width / 2 + .5 - d) + .45 * Math.Exp(-d * d / 90)) * fade;
            double h = Math.Sqrt((x - c) * (x - c) + (y - c + r) * (y - c + r));
            double glow = Clamp(head - h) + .7 * Math.Exp(-h * h / (head * head * 5));
            return Over(White, Clamp(head * .55 - h), colour, Clamp(trail + glow));
        });
    }

    public static void ShowParts() {
        // Logo and sound: a line of blue light under the logo
        Png(Paint(1200, 80, (x, y) => {
            double u = (x - 599.5) / 600, v = y - 39.5, along = Math.Pow(Clamp(1 - u * u), 1.6);
            return Over(White, Clamp(1.4 - Math.Abs(v)) * along, Blue, .6 * Math.Exp(-v * v / 110) * along);
        }), "show_beam.png");

        // Modern: a fine ring and a small light circling it
        Png(RingPicture(600, 260, 2, White, .28, 0), "show_ring_modern.png");
        Png(Comet(600, 260, .7, 2, Blue, 6), "show_dot_modern.png");

        // NOVA: neon ring and comet on near-black with a blue glow
        Png(RingPicture(700, 290, 4, new double[] { 70, 196, 255 }, 1, .5), "show_ring_nova.png");
        Png(Comet(700, 290, 1.5, 6, Blue, 10), "show_dot_nova.png");
        Jpeg(Paint(960, 540, (x, y) => {
            double dx = (x - 479.5) / 540, dy = (y - 269.5) / 540, g = .55 * Math.Exp(-(dx * dx + dy * dy) / .09);
            return new double[] { Mix(5, 0, g), Mix(6, 80, g), Mix(8, 150, g), 1 };
        }), "show_bg_nova.jpg", 90);

        // Vintage film: a sepia leader with a crosshair, rings, a sweeping hand and scratches
        var grain = new Random(3);
        Jpeg(Paint(960, 540, (x, y) => {
            double dx = (x - 479.5) / 540, dy = (y - 269.5) / 540, light = Mix(1, .22, Smooth(Math.Sqrt(dx * dx + dy * dy) / .8));
            double n = (grain.NextDouble() - .5) * 20;
            var c = new double[] { 206 * light + n, 172 * light + n, 120 * light + n, 1 };
            double line = Math.Max(Clamp(1.3 - Math.Abs(x - 479.5)), Clamp(1.3 - Math.Abs(y - 269.5)));
            for (int i = 0; i < 3; i++) c[i] = Mix(c[i], 46, line * .75);
            return c;
        }), "show_bg_vintage.jpg", 88);
        var brown = new double[] { 46, 34, 24 };
        Png(Paint(800, 800, (x, y) => {
            double d = Around(x, y, 399.5);
            return new double[] { brown[0], brown[1], brown[2], .85 * Math.Max(Clamp(4.5 - Math.Abs(d - 360)), Clamp(2 - Math.Abs(d - 300))) };
        }), "show_ring_vintage.png");
        Png(Paint(800, 800, (x, y) => {
            double a = FromTop(x, y, 399.5), d = Around(x, y, 399.5);
            if (d > 392) return new double[] { 0, 0, 0, 0 };
            double wedge = a <= 0 && a >= -.6 ? .32 * (1 + a / .6) : 0;
            double hand = y < 400 ? Clamp(2.2 - Math.Abs(x - 399.5)) * .9 : 0;
            return new double[] { brown[0], brown[1], brown[2], Clamp(wedge + hand) };
        }), "show_hand_vintage.png");
        var rs = new Random(11);
        var lines = new double[7]; var lineAlpha = new double[7];
        for (int i = 0; i < 7; i++) { lines[i] = rs.Next(960); lineAlpha[i] = .15 + rs.NextDouble() * .35; }
        var specks = new double[45, 4];
        for (int i = 0; i < 45; i++) { specks[i, 0] = rs.Next(960); specks[i, 1] = rs.Next(540); specks[i, 2] = .6 + rs.NextDouble() * 2.4; specks[i, 3] = rs.NextDouble(); }
        Png(Paint(960, 540, (x, y) => {
            double light = 0, dark = 0;
            for (int i = 0; i < 7; i++) light = Math.Max(light, Clamp(.9 - Math.Abs(x - lines[i] - Math.Sin(y * .02 + i) * 2)) * lineAlpha[i]);
            for (int i = 0; i < 45; i++) {
                double d = Math.Sqrt(Math.Pow(x - specks[i, 0], 2) + Math.Pow(y - specks[i, 1], 2));
                if (specks[i, 3] < .6) dark = Math.Max(dark, Clamp(specks[i, 2] - d) * .7); else light = Math.Max(light, Clamp(specks[i, 2] - d) * .6);
            }
            return dark > light ? new double[] { 30, 22, 14, dark } : new double[] { 255, 246, 225, light };
        }), "show_scratch.png");

        // Luxury theater: red velvet folds and a gold art deco ring
        Jpeg(Paint(960, 540, (x, y) => {
            double fold = .5 + .5 * Math.Sin(x / 960.0 * Math.PI * 2 * 7 + Math.Sin(x * .013) * 1.4);
            double shade = (.35 + .65 * Math.Pow(fold, 1.4)) * Mix(1, .35, Smooth(Math.Abs(x - 479.5) / 480));
            double dx = (x - 479.5) / 540, dy = (y - 140.0) / 540, warm = .22 * Math.Exp(-(dx * dx + dy * dy) / .12);
            shade *= Mix(1, .45, Smooth((double)y / 540 - .3));
            return new double[] { Mix(118 * shade, 255, warm), Mix(10 * shade, 190, warm), Mix(20 * shade, 110, warm), 1 };
        }), "show_bg_luxury.jpg", 90);
        Png(Paint(700, 700, (x, y) => {
            double c = 349.5, d = Around(x, y, c), a = FromTop(x, y, c);
            double t = Clamp(1 - y / 700.0 + .15 * Math.Sin(x * .02));
            var gold = new double[] { Mix(150, 255, t), Mix(104, 224, t), Mix(40, 150, t) };
            double line = Math.Max(Clamp(3 - Math.Abs(d - 300)), Clamp(1.4 - Math.Abs(d - 272)));
            // Twelve small diamonds on the outer ring
            double step = Math.PI / 6, nearest = Math.Round(a / step) * step;
            double along = (a - nearest) * 300, across = d - 300;
            line = Math.Max(line, Clamp(10 - (Math.Abs(along) * 1.6 + Math.Abs(across))));
            return new double[] { gold[0], gold[1], gold[2], line };
        }), "show_ring_luxury.png");

        // Theater doors: a lobby full of blue light behind two dark art deco doors
        Jpeg(Paint(960, 540, (x, y) => {
            double dx = (x - 479.5) / 540, dy = (y - 269.5) / 540;
            double g = .7 * Math.Exp(-(dx * dx / .05 + dy * dy / .5));
            foreach (double bar in new[] { -.42, -.3, .3, .42 }) g += .5 * Math.Exp(-Math.Pow((dx - bar) * 90, 2)) * Clamp(1 - Math.Abs(dy) * 2.6);
            g = Clamp(g);
            return new double[] { Mix(5, 90, g), Mix(6, 200, g), Mix(8, 255, g), 1 };
        }), "show_lobby.jpg", 90);
        var door = Paint(960, 1080, (x, y) => {
            double sheen = .07 * Math.Exp(-Math.Pow((x - 640) / 260.0, 2)) * (1 - .4 * y / 1080.0);
            var c = Over(White, sheen, new double[] { 9, 11, 16 }, 1);
            // Light from the lobby through the gap between the doors
            return Over(new double[] { 90, 200, 255 }, .9 * Math.Exp(-(959 - x) / 3.0), c, 1);
        });
        using (var g = Start(door)) {
            var gold = Color.FromArgb(255, 201, 160, 92);
            using (var pen = new Pen(gold, 5)) g.DrawRectangle(pen, 60, 60, 840, 960);
            using (var pen = new Pen(Color.FromArgb(170, 201, 160, 92), 2)) {
                g.DrawRectangle(pen, 92, 92, 776, 896);
                // Sun rays around a round window
                for (int i = 0; i < 24; i++) {
                    double t = i * Math.PI / 12;
                    float c = (float)Math.Cos(t), s = (float)Math.Sin(t);
                    g.DrawLine(pen, 480 + c * 140, 380 + s * 140, 480 + c * (i % 2 == 0 ? 270 : 220), 380 + s * (i % 2 == 0 ? 270 : 220));
                }
                // Two diamonds on the lower panel
                g.DrawPolygon(pen, new[] { new PointF(480, 600), new PointF(640, 780), new PointF(480, 960), new PointF(320, 780) });
                g.DrawPolygon(pen, new[] { new PointF(480, 650), new PointF(596, 780), new PointF(480, 910), new PointF(364, 780) });
            }
            using (var path = new GraphicsPath()) {
                path.AddEllipse(360, 260, 240, 240);
                using (var glow = new PathGradientBrush(path)) {
                    glow.CenterColor = Color.FromArgb(255, 150, 222, 255);
                    glow.SurroundColors = new[] { Color.FromArgb(255, 0, 70, 140) };
                    g.FillPath(glow, path);
                }
            }
            using (var pen = new Pen(gold, 6)) g.DrawEllipse(pen, 360, 260, 240, 240);
            using (var pen = new Pen(gold, 2)) g.DrawEllipse(pen, 346, 246, 268, 268);
            // A brass handle by the gap
            using (var brush = new LinearGradientBrush(new Rectangle(866, 0, 22, 10), Color.FromArgb(255, 120, 86, 40), Color.FromArgb(255, 240, 206, 130), 0f))
            using (var bar = Box(866, 470, 22, 310, 11)) g.FillPath(brush, bar);
        }
        var right = (Bitmap)door.Clone();
        right.RotateFlip(RotateFlipType.RotateNoneFlipX);
        Jpeg(door, "show_door_left.jpg", 90);
        Jpeg(right, "show_door_right.jpg", 90);
    }

    public static void Brand(int w, int h, double width, string name) {
        var b = Paint(w, h, (x, y) => {
            double dx = ((double)x / w - .5) * w / h, dy = (double)y / h - 1.15, a = .3 * Math.Exp(-(dx * dx * .5 + dy * dy) / .22);
            return new double[] { Mix(5, 0, a), Mix(6, 110, a), Mix(8, 190, a), 1 };
        });
        float s = (float)(w * width / 156);
        using (var g = Start(b)) Logo(g, w / 2f - 78 * s, h / 2f - 28 * s, s);
        if (name.EndsWith(".png")) Png(b, name); else Jpeg(b, name, 93);
    }

    public static void Chip() {
        Png(Paint(156, 40, (x, y) => {
            double d = Edge(x, y, 0, 0, 156, 40, 20), dot = Math.Sqrt(Math.Pow(x + .5 - 22, 2) + Math.Pow(y + .5 - 20, 2));
            var body = Over(White, Clamp(1.5 - Math.Abs(d + 1)) * .1, new double[] { 17, 23, 34 }, Clamp(.5 - d) * .8);
            return Over(Blue, Clamp(6.5 - dot), body, body[3]);
        }), "chip.png");
    }

    // The preview window: a dark panel with the same blue outline as a highlighted card.
    public static void Preview(int w, int h) {
        Png(Paint(w + Margin * 2, h + Margin * 2, (x, y) => {
            double d = Edge(x, y, Margin, Margin, w, h, 14);
            double glow = d > 0 ? .5 * Math.Exp(-d * d / 60) * Clamp((Margin - d) / 5) : 0;
            var body = Over(new double[] { 10, 13, 18 }, Clamp(.5 - d), Blue, glow);
            return Over(new double[] { 40, 184, 255 }, Clamp(2 - Math.Abs(d)), body, body[3]);
        }), "preview.png");
    }

    // Shade behind the playback bar. Drawn at half size.
    public static void PlayerFade(int w, int h) {
        Png(Paint(w, h, (x, y) => new double[] { 5, 6, 8, .92 * Smooth((double)y / h * 1.25) }), "player_fade.png");
    }

    public static void Knob() {
        Png(Paint(48, 48, (x, y) => {
            double d = Math.Sqrt(Math.Pow(x - 23.5, 2) + Math.Pow(y - 23.5, 2)) - 10;
            return Over(White, Clamp(.5 - d), Blue, d > 0 ? .7 * Math.Exp(-d * d / 40) * Clamp((13 - d) / 4) : 0);
        }), "knob.png");
    }

    // The roulette: the top of the wheel's rim, its pointer, and a frame for each poster.
    // The rim is part of a circle 1350 from the wheel's middle at (1111, 1700); the picture sits at [302, 330].
    public static void RouletteParts() {
        Png(Paint(1618, 320, (x, y) => {
            double d = Math.Abs(Math.Sqrt(Math.Pow(x - 809, 2) + Math.Pow(y - 1370, 2)) - 1350);
            return Over(White, Clamp(1.4 - d) * .85, Blue, .5 * Math.Exp(-d * d / 120));
        }), "roulette_ring.png");
        Png(Paint(64, 64, (x, y) => {
            // A triangle pointing down, its tip at (32, 54)
            double half = 20 * (54 - y) / 44.0, outside = Math.Max(Math.Abs(x - 31.5) - half, Math.Max(10 - y, y - 54));
            return Over(White, Clamp(.5 - outside), Blue, outside > 0 ? .8 * Math.Exp(-outside * outside / 30) : 0);
        }), "roulette_pointer.png");
        Png(Paint(260, 370, (x, y) => {
            double d = Edge(x, y, 20, 20, 220, 330, 10);
            return Over(Blue, Clamp(1.5 - Math.Abs(d)) * .9, Blue, d > 0 ? .45 * Math.Exp(-d * d / 40) : 0);
        }), "roulette_frame.png");
    }

    public static void Menu(int w, int h, string name) {
        Png(Paint(w, h, (x, y) => {
            double d = Edge(x, y, 0, 0, w, h, 28);
            return Over(White, Clamp(1.5 - Math.Abs(d + 1)) * .1, new double[] { 10, 13, 18 }, Clamp(.5 - d) * .95);
        }), name);
    }
}
'@

[Artwork]::Dir = $out
Get-ChildItem $out -File | Remove-Item

[Artwork]::Mask(208, 312, 14, 0, 'mask_poster.png')
[Artwork]::Mask(208, 312, 14, 0.85, 'mask_title.png')
[Artwork]::Mask(378, 200, 14, 0.92, 'mask_wide.png')
[Artwork]::Ring(208, 312, 14, 'ring_poster.png')
[Artwork]::Ring(378, 200, 14, 'ring_wide.png')
[Artwork]::Ring(264, 264, 2, 'ring_photo.png')
[Artwork]::Pill(240, 64, 'glass', 'button.png')
[Artwork]::Pill(240, 64, 'bright', 'button_focus.png')
[Artwork]::Pill(340, 64, 'glass', 'button_wide.png')
[Artwork]::Pill(340, 64, 'bright', 'button_wide_focus.png')
[Artwork]::Pill(66, 66, 'nav', 'key_focus.png')
[Artwork]::Pill(200, 66, 'current', 'nav_current.png')
[Artwork]::Pill(200, 66, 'nav', 'nav_focus.png')
[Artwork]::HeroFade(700, 320)
[Artwork]::DetailsFade(960, 540)
[Artwork]::Sidebar(250, 1080, 237)
[Artwork]::Menu(1860, 600, "menu.png")
[Artwork]::Menu(1000, 120, "notice_box.png")
[Artwork]::Pill(550, 56, 'nav', 'track_focus.png')
[Artwork]::PlayerFade(960, 220)
[Artwork]::Knob()
[Artwork]::Preview(528, 392)
[Artwork]::Chip()
[Artwork]::LogoFile()
[Artwork]::LogoParts(1920 * 0.32 / 156)
[Artwork]::ShowParts()
[Artwork]::RouletteParts()
[Artwork]::Frame('plain', [double[]](0, 168, 255), 3, 0.35, 0)
[Artwork]::Frame('bronze', [double[]](205, 127, 50), 7, 0.3, 0.3)
[Artwork]::Frame('silver', [double[]](205, 214, 228), 7, 0.35, 0.25)
[Artwork]::Frame('gold', [double[]](255, 198, 64), 8, 0.5, 0.3)
[Artwork]::Frame('neon', [double[]](70, 196, 255), 6, 0.95, 0)
[Artwork]::Frame('platinum', [double[]](236, 240, 255), 9, 0.65, 0.2)
foreach ($kind in 'home', 'movies', 'tv', 'library', 'settings', 'play', 'info', 'restart', 'circle', 'search', 'sort', 'filter', 'pause', 'check', 'roulette', 'star', 'collection') { [Artwork]::Icon($kind) }

# Sky and light colours for the stand-in landscapes
$scenes = @(
    @(@(34, 16, 10), @(232, 122, 46)), @(@(10, 22, 40), @(96, 156, 206)), @(@(30, 8, 14), @(196, 52, 50)),
    @(@(8, 28, 32), @(70, 168, 160)), @(@(24, 18, 40), @(168, 120, 190)), @(@(26, 24, 22), @(206, 178, 140))
)
for ($i = 0; $i -lt $scenes.Count; $i++) {
    $sky = [double[]]$scenes[$i][0]; $glow = [double[]]$scenes[$i][1]
    [Artwork]::Scene($i + 1, 1280, 720, 0.68, $sky, $glow, "scene$($i + 1).jpg")
    [Artwork]::Scene($i + 1, 480, 360, 0.56, $sky, $glow, "scene$($i + 1)_small.jpg")
}

[Artwork]::Brand(540, 405, 0.7, 'icon_fhd.png')
[Artwork]::Brand(290, 218, 0.7, 'icon_hd.png')
[Artwork]::Brand(1920, 1080, 0.32, 'splash_fhd.jpg')
[Artwork]::Brand(1280, 720, 0.32, 'splash_hd.jpg')
[Artwork]::Brand(720, 480, 0.36, 'splash_sd.jpg')
Get-ChildItem $out | Select-Object Name, Length
