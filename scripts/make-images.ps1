# Draws the app's icons, splash screens and home screen artwork.
# Panels, rounded corners and gradients are drawn here once, so the TV only has to show pictures.
# Only needed when the look changes. Panel positions must match components/HomeView.xml.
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

public static class Art {
    public static readonly Color Panel = Color.FromArgb(0x0E, 0x1A, 0x30);
    public static readonly Color Card = Color.FromArgb(0x18, 0x2A, 0x4A);
    static readonly Color Purple = Color.FromArgb(0x8B, 0x4D, 0xFF);
    static readonly Color Coral = Color.FromArgb(0xFF, 0x5A, 0x4E);

    public static GraphicsPath Round(float x, float y, float w, float h, float r) {
        var p = new GraphicsPath();
        float d = r * 2;
        p.AddArc(x, y, d, d, 180, 90);
        p.AddArc(x + w - d, y, d, d, 270, 90);
        p.AddArc(x + w - d, y + h - d, d, d, 0, 90);
        p.AddArc(x, y + h - d, d, d, 90, 90);
        p.CloseFigure();
        return p;
    }

    static Graphics Start(Bitmap b) {
        var g = Graphics.FromImage(b);
        g.SmoothingMode = SmoothingMode.AntiAlias;
        g.PixelOffsetMode = PixelOffsetMode.HighQuality;
        return g;
    }

    static Brush Accent(float x, float y, float w, float h) {
        return new LinearGradientBrush(new RectangleF(x - 1, y - 1, w + 2, h + 2), Purple, Coral, 20f);
    }

    // Soft glows on a dark base. glows: x, y, radius (all relative), r, g, b. A little noise hides banding.
    public static Bitmap Glow(int w, int h, double[] b, double[][] glows) {
        var bmp = new Bitmap(w, h, PixelFormat.Format24bppRgb);
        var data = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, bmp.PixelFormat);
        var row = new byte[data.Stride];
        var rnd = new Random(7);
        double aspect = (double)w / h;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                double r = b[0], gr = b[1], bl = b[2];
                foreach (var s in glows) {
                    double dx = ((double)x / w - s[0]) * aspect, dy = (double)y / h - s[1];
                    double a = Math.Exp(-(dx * dx + dy * dy) / (s[2] * s[2]));
                    r += (s[3] - r) * a; gr += (s[4] - gr) * a; bl += (s[5] - bl) * a;
                }
                double n = rnd.NextDouble();
                row[x * 3] = (byte)Math.Min(255, bl + n);
                row[x * 3 + 1] = (byte)Math.Min(255, gr + n);
                row[x * 3 + 2] = (byte)Math.Min(255, r + n);
            }
            System.Runtime.InteropServices.Marshal.Copy(row, 0, data.Scan0 + y * data.Stride, data.Stride);
        }
        bmp.UnlockBits(data);
        return bmp;
    }

    public static void Jpeg(Bitmap b, string path, long quality) {
        var p = new EncoderParameters(1);
        p.Param[0] = new EncoderParameter(Encoder.Quality, quality);
        b.Save(path, Array.Find(ImageCodecInfo.GetImageEncoders(), c => c.MimeType == "image/jpeg"), p);
    }

    static void DrawPanel(Graphics g, float x, float y, float w, float h, float r) {
        using (var p = Round(x, y, w, h, r)) using (var f = new SolidBrush(Panel)) g.FillPath(f, p);
        using (var p = Round(x + 1, y + 1, w - 2, h - 2, r - 1)) using (var pen = new Pen(Color.FromArgb(46, 255, 255, 255), 2)) g.DrawPath(pen, p);
    }

    static void Play(Graphics g, Brush brush, float cx, float cy, float u) {
        g.FillPolygon(brush, new[] { new PointF(cx - u * .6f, cy - u * .8f), new PointF(cx - u * .6f, cy + u * .8f), new PointF(cx + u * .8f, cy) });
    }

    public static void Home(Bitmap b, string dir) {
        using (var g = Start(b)) {
            DrawPanel(g, 40, 40, 80, 1000, 40);
            DrawPanel(g, 144, 40, 1216, 76, 38);
            DrawPanel(g, 144, 632, 1216, 408, 32);
            DrawPanel(g, 1384, 40, 496, 76, 38);
            DrawPanel(g, 1384, 140, 496, 900, 32);

            using (var a = Accent(52, 52, 56, 56)) g.FillEllipse(a, 52, 52, 56, 56);
            Play(g, Brushes.White, 80, 80, 15);

            using (var pen = new Pen(Color.FromArgb(0xD6, 0xE2, 0xF5), 4)) {
                // Scan again: a circle with an arrowhead
                g.DrawArc(pen, 66, 486, 28, 28, -20, 290);
                g.FillPolygon(new SolidBrush(pen.Color), new[] { new PointF(99, 484), new PointF(99, 500), new PointF(84, 498) });
                // Settings: a gear
                g.DrawEllipse(pen, 71, 591, 18, 18);
                for (int i = 0; i < 8; i++) {
                    double t = i * Math.PI / 4;
                    float c = (float)Math.Cos(t), s = (float)Math.Sin(t);
                    g.DrawLine(pen, 80 + c * 10, 600 + s * 10, 80 + c * 17, 600 + s * 17);
                }
            }
        }
        Jpeg(b, Path.Combine(dir, "home.jpg"), 93);
        Hero(b, 144, 140, 1216, 468, 32, Path.Combine(dir, "hero.png"));
    }

    // Lies over the hero picture: text area on the left, and the page itself outside the rounded corners.
    static void Hero(Bitmap page, int left, int top, int w, int h, int r, string path) {
        using (var b = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
            for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
                double t = Math.Max(0, Math.Min(1, (x - 384) / 480.0));
                double a = 1 - t * t * (3 - 2 * t);
                double low = Math.Max(0, (y - h * .65) / (h * .35));
                a = Math.Max(a, low * low * .6);
                b.SetPixel(x, y, Color.FromArgb((int)Math.Round(a * 255), Panel));
            }
            using (var g = Start(b)) using (var p = Round(1, 1, w - 2, h - 2, r - 1)) using (var pen = new Pen(Color.FromArgb(46, 255, 255, 255), 2)) g.DrawPath(pen, p);
            Corners(b, r, (x, y) => page.GetPixel(left + x, top + y));
            b.Save(path, ImageFormat.Png);
        }
    }

    // Paints the area outside the rounded corners, with a soft edge.
    static void Corners(Bitmap b, int r, Func<int, int, Color> outside) {
        int w = b.Width, h = b.Height;
        for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
            bool cornerX = x < r || x >= w - r, cornerY = y < r || y >= h - r;
            if (!cornerX || !cornerY) continue;
            double dx = x < r ? r - x - .5 : x + .5 - (w - r), dy = y < r ? r - y - .5 : y + .5 - (h - r);
            double o = Math.Max(0, Math.Min(1, Math.Sqrt(dx * dx + dy * dy) - r + .5));
            if (o <= 0) continue;
            Color under = b.GetPixel(x, y), c = outside(x, y);
            double ua = under.A / 255.0 * (1 - o), a = o + ua;
            b.SetPixel(x, y, Color.FromArgb((int)Math.Round(a * 255),
                (int)((c.R * o + under.R * ua) / a), (int)((c.G * o + under.G * ua) / a), (int)((c.B * o + under.B * ua) / a)));
        }
    }

    // Lies over a tile's picture. pictureHeight below h leaves a solid text area underneath.
    public static void Tile(int w, int h, int r, int pictureHeight, string path) {
        using (var b = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
            if (pictureHeight < h)
                for (int y = 0; y < h; y++) {
                    double t = Math.Max(0, Math.Min(1, (y - pictureHeight + 70) / 68.0));
                    for (int x = 0; x < w; x++) b.SetPixel(x, y, Color.FromArgb((int)(t * 255), Card));
                }
            Corners(b, r, (x, y) => Panel);
            b.Save(path, ImageFormat.Png);
        }
    }

    public static void Ring(int w, int h, int r, int t, string path) {
        using (var b = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
            using (var g = Start(b)) using (var a = Accent(0, 0, w, h)) using (var pen = new Pen(a, t)) using (var p = Round(t / 2f, t / 2f, w - t, h - t, r - t / 2f)) g.DrawPath(pen, p);
            b.Save(path, ImageFormat.Png);
        }
    }

    public static void Pill(int w, int h, string path) {
        using (var b = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
            using (var g = Start(b)) using (var a = Accent(0, 0, w, h)) using (var p = Round(0, 0, w, h, h / 2f)) g.FillPath(a, p);
            b.Save(path, ImageFormat.Png);
        }
    }

    public static void Menu(int w, int h, string path) {
        using (var b = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
            using (var g = Start(b)) {
                using (var p = Round(0, 0, w, h, 32)) using (var f = new SolidBrush(Color.FromArgb(240, Panel))) g.FillPath(f, p);
                using (var p = Round(1, 1, w - 2, h - 2, 31)) using (var pen = new Pen(Color.FromArgb(46, 255, 255, 255), 2)) g.DrawPath(pen, p);
            }
            b.Save(path, ImageFormat.Png);
        }
    }

    public static void WhiteRing(int w, int h, string path) {
        using (var b = new Bitmap(w, h, PixelFormat.Format32bppArgb)) {
            using (var g = Start(b)) using (var pen = new Pen(Color.White, 4)) using (var p = Round(2, 2, w - 4, h - 4, h / 2f - 2)) g.DrawPath(pen, p);
            b.Save(path, ImageFormat.Png);
        }
    }

    public static void Brand(Bitmap b, double scale, string path) {
        float u = (float)(b.Height * scale), cx = b.Width / 2f, cy = b.Height / 2f - u * .6f;
        using (var g = Start(b)) {
            g.TextRenderingHint = System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
            using (var a = Accent(cx - u * 1.2f, cy - u * 1.2f, u * 2.4f, u * 2.4f)) g.FillEllipse(a, cx - u * 1.2f, cy - u * 1.2f, u * 2.4f, u * 2.4f);
            Play(g, Brushes.White, cx, cy, u * .65f);
            using (var f = new Font("Segoe UI Semibold", u * .55f, GraphicsUnit.Pixel)) using (var s = new StringFormat { Alignment = StringAlignment.Center })
                g.DrawString("Home Cinema", f, Brushes.White, cx, cy + u * 1.45f, s);
        }
        if (path.EndsWith(".png")) b.Save(path, ImageFormat.Png); else Jpeg(b, path, 93);
    }
}
'@

$base = [double[]](5, 13, 30)
$glows = [double[][]]@(
    [double[]](0.12, 0.1, 0.55, 16, 66, 152),
    [double[]](0.95, 0.15, 0.5, 8, 88, 142),
    [double[]](0.6, 1.05, 0.5, 14, 52, 136)
)
function New-Page([int]$Width, [int]$Height) { [Art]::Glow($Width, $Height, $base, $glows) }
function Out([string]$Name) { Join-Path $out $Name }

[Art]::Home((New-Page 1920 1080), $out)
[Art]::Jpeg((New-Page 960 540), (Out 'plain.jpg'), 93)

[Art]::Tile(210, 315, 20, 315, (Out 'tile_poster.png'))
[Art]::Tile(368, 315, 20, 207, (Out 'tile_wide.png'))
[Art]::Tile(120, 76, 12, 76, (Out 'tile_small.png'))
[Art]::Ring(210, 315, 20, 6, (Out 'ring_poster.png'))
[Art]::Ring(368, 315, 20, 6, (Out 'ring_wide.png'))
[Art]::Ring(448, 96, 20, 5, (Out 'ring_recent.png'))
[Art]::Ring(68, 68, 34, 5, (Out 'ring_round.png'))
[Art]::Pill(220, 56, (Out 'tab_active.png'))
[Art]::Menu(1260, 600, (Out 'menu.png'))
[Art]::WhiteRing(220, 56, (Out 'tab_focus.png'))

# Stand-ins for titles without a picture
$stand = @(
    @(20, 46, 104, 255, 110, 96), @(14, 50, 112, 60, 140, 250),
    @(18, 72, 92, 60, 160, 190), @(30, 44, 76, 250, 170, 90)
)
for ($i = 0; $i -lt 4; $i++) {
    $c = $stand[$i]
    $image = [Art]::Glow(480, 320, [double[]]($c[0], $c[1], $c[2]), [double[][]]@(
        [double[]](0.9, 0.05, 0.6, ($c[3] * 0.75), ($c[4] * 0.75), ($c[5] * 0.75)),
        [double[]](0.1, 1.0, 0.6, 8, 18, 40)))
    [Art]::Jpeg($image, (Out "art$($i + 1).jpg"), 90)
}

[Art]::Brand((New-Page 540 405), 0.17, (Out 'icon_fhd.png'))
[Art]::Brand((New-Page 290 218), 0.17, (Out 'icon_hd.png'))
[Art]::Brand((New-Page 1920 1080), 0.1, (Out 'splash_fhd.jpg'))
[Art]::Brand((New-Page 1280 720), 0.1, (Out 'splash_hd.jpg'))
[Art]::Brand((New-Page 720 480), 0.1, (Out 'splash_sd.jpg'))
Get-ChildItem $out | Select-Object Name, Length
