# Draws the app icons and splash screens at the sizes Roku requires.
# Only needed when the app's name or look changes.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$out = Join-Path (Split-Path -Parent $PSScriptRoot) 'images'
New-Item -ItemType Directory -Force $out | Out-Null

function New-Artwork([string]$Name, [int]$Width, [int]$Height, [double]$Scale) {
    $bitmap = New-Object Drawing.Bitmap $Width, $Height, ([Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g = [Drawing.Graphics]::FromImage($bitmap)
    $g.SmoothingMode = 'AntiAlias'
    $g.TextRenderingHint = 'AntiAliasGridFit'
    $g.Clear([Drawing.ColorTranslator]::FromHtml('#0B0B0D'))

    $amber = New-Object Drawing.SolidBrush ([Drawing.ColorTranslator]::FromHtml('#F2A93B'))
    $white = New-Object Drawing.SolidBrush ([Drawing.ColorTranslator]::FromHtml('#F4F1EA'))
    $unit = $Height * $Scale
    $cx = $Width / 2
    $cy = $Height / 2 - $unit * 0.6

    # Play symbol, nudged right so it looks centred.
    $points = [Drawing.PointF[]]@(
        (New-Object Drawing.PointF ($cx - $unit * 0.6), ($cy - $unit * 0.8)),
        (New-Object Drawing.PointF ($cx - $unit * 0.6), ($cy + $unit * 0.8)),
        (New-Object Drawing.PointF ($cx + $unit * 0.8), $cy)
    )
    $g.FillPolygon($amber, $points)

    $font = New-Object Drawing.Font 'Segoe UI Semibold', ($unit * 0.55), ([Drawing.GraphicsUnit]::Pixel)
    $format = New-Object Drawing.StringFormat
    $format.Alignment = 'Center'
    $g.DrawString('Home Cinema', $font, $white, $cx, ($cy + $unit * 1.15), $format)

    $type = if ($Name.EndsWith('.png')) { [Drawing.Imaging.ImageFormat]::Png } else { [Drawing.Imaging.ImageFormat]::Jpeg }
    $bitmap.Save((Join-Path $out $Name), $type)
    $font, $format, $amber, $white, $g, $bitmap | ForEach-Object { $_.Dispose() }
    Write-Host "$Name ${Width}x$Height"
}

# Blends the home screen backdrop into the page on its left and bottom edges.
function New-Fade([int]$Width, [int]$Height) {
    $bitmap = New-Object Drawing.Bitmap $Width, $Height, ([Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [Drawing.Graphics]::FromImage($bitmap)
    $solid = [Drawing.ColorTranslator]::FromHtml('#0B0B0D')
    $clear = [Drawing.Color]::FromArgb(0, $solid)
    # Gradient boxes are slightly larger than the areas they fill, which avoids a stray edge line.
    $w = [int]($Width * 0.6)
    $left = New-Object Drawing.Drawing2D.LinearGradientBrush (New-Object Drawing.Rectangle -1, 0, ($w + 2), $Height), $solid, $clear, 0.0
    $g.FillRectangle($left, 0, 0, $w, $Height)
    $h = [int]($Height * 0.6)
    $bottom = New-Object Drawing.Drawing2D.LinearGradientBrush (New-Object Drawing.Rectangle 0, ($Height - $h - 1), $Width, ($h + 2)), $clear, $solid, 90.0
    $g.FillRectangle($bottom, 0, ($Height - $h), $Width, $h)
    $bitmap.Save((Join-Path $out 'fade.png'), [Drawing.Imaging.ImageFormat]::Png)
    $left, $bottom, $g, $bitmap | ForEach-Object { $_.Dispose() }
    Write-Host "fade.png ${Width}x$Height"
}

New-Fade 640 360
New-Artwork 'icon_fhd.png' 540 405 0.2
New-Artwork 'icon_hd.png' 290 218 0.2
New-Artwork 'splash_fhd.jpg' 1920 1080 0.12
New-Artwork 'splash_hd.jpg' 1280 720 0.12
New-Artwork 'splash_sd.jpg' 720 480 0.12
