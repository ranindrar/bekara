<#
.SYNOPSIS
  Builds Bekara logo assets from the single source image.

.DESCRIPTION
  Source: a flat two-ink logo (teal house/"B", orange family) on white.
  Every pixel is unmixed into "coverage of one ink over white", the ink is
  swapped for the brand color, and coverage becomes alpha. Outputs:
    assets/brand/bekara_mark.png              512, transparent (in-app)
    tool/brand/out/icon_foreground.png        1024, mark at 52% (adaptive fg)
    tool/brand/out/icon_monochrome.png        same alpha as fg, white
    tool/brand/out/icon_legacy.png            1024, cream bg, mark at 70%
    android/.../drawable-*dpi/launch_logo.png 96dp splash logo (pre-Android 12)
    android/.../drawable-*dpi/splash_icon.png 240dp, mark at 52% (Android 12+)

  Run from the repo root:
    powershell -ExecutionPolicy Bypass -File tool/brand/make_brand_assets.ps1
#>
param(
  [string]$Source = 'tool/brand/source/bekara_logo_source.webp'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore, System.Drawing

# Inks as measured in the source, and the brand colors they become.
$SrcTeal = '#319D92'; $SrcOrange = '#F19030'
$Teal = '#2A9D8F'; $Orange = '#E07A3F'; $Cream = '#FFF8EF'

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @"
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class BrandMark {
  // Unmix BGRA-on-white into a straight-alpha mark cropped to its bounding
  // box plus a 2% margin, padded to a transparent square.
  public static Bitmap Extract(byte[] px, int w, int h,
      Color srcA, Color srcB, Color dstA, Color dstB) {
    double[][] inks = {
      new double[]{srcA.R, srcA.G, srcA.B},
      new double[]{srcB.R, srcB.G, srcB.B}
    };
    Color[] dst = { dstA, dstB };
    var outPx = new byte[w * h * 4];
    int minX = w, minY = h, maxX = -1, maxY = -1;
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
      int i = (y * w + x) * 4;
      double[] c = { px[i + 2], px[i + 1], px[i] };
      if (c[0] + c[1] + c[2] < 690) {
        if (x < minX) minX = x; if (x > maxX) maxX = x;
        if (y < minY) minY = y; if (y > maxY) maxY = y;
      }
      double bestA = 0, bestErr = double.MaxValue; int best = 0;
      for (int n = 0; n < 2; n++) {
        double num = 0, den = 0;
        for (int k = 0; k < 3; k++) {
          double d = 255 - inks[n][k];
          num += (255 - c[k]) * d; den += d * d;
        }
        double a = Math.Max(0, Math.Min(1, num / den));
        double err = 0;
        for (int k = 0; k < 3; k++) {
          double p = 255 - a * (255 - inks[n][k]);
          err += (p - c[k]) * (p - c[k]);
        }
        if (err < bestErr) { bestErr = err; bestA = a; best = n; }
      }
      // Snap near-solid/near-empty coverage so JPEG-ish noise does not leave
      // a faint haze or a speckled interior.
      if (bestA > 0.96) bestA = 1; else if (bestA < 0.04) bestA = 0;
      outPx[i] = dst[best].B; outPx[i + 1] = dst[best].G; outPx[i + 2] = dst[best].R;
      outPx[i + 3] = (byte)Math.Round(255 * bestA);
    }
    if (maxX < 0) throw new InvalidOperationException("No logo pixels found");
    int bw = maxX - minX + 1, bh = maxY - minY + 1;
    int side = (int)Math.Ceiling(Math.Max(bw, bh) * 1.04);
    var sq = new Bitmap(side, side, PixelFormat.Format32bppArgb);
    var data = sq.LockBits(new Rectangle(0, 0, side, side), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
    var sqPx = new byte[side * side * 4];
    int ox = (side - bw) / 2, oy = (side - bh) / 2;
    for (int y = 0; y < bh; y++)
      Buffer.BlockCopy(outPx, ((minY + y) * w + minX) * 4, sqPx, ((oy + y) * side + ox) * 4, bw * 4);
    Marshal.Copy(sqPx, 0, data.Scan0, sqPx.Length);
    sq.UnlockBits(data);
    return sq;
  }

  // Same alpha, every pixel white.
  public static Bitmap White(Bitmap src) {
    var dst = new Bitmap(src.Width, src.Height, PixelFormat.Format32bppArgb);
    var r = new Rectangle(0, 0, src.Width, src.Height);
    var sd = src.LockBits(r, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    var px = new byte[src.Width * src.Height * 4];
    Marshal.Copy(sd.Scan0, px, 0, px.Length); src.UnlockBits(sd);
    for (int i = 0; i < px.Length; i += 4) { px[i] = 255; px[i + 1] = 255; px[i + 2] = 255; }
    var dd = dst.LockBits(r, ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
    Marshal.Copy(px, 0, dd.Scan0, px.Length); dst.UnlockBits(dd);
    return dst;
  }

  // Draw the square mark centered on a canvas at `scale` of its width.
  public static Bitmap Render(Bitmap mark, int canvas, double scale, Color bg) {
    var bmp = new Bitmap(canvas, canvas, PixelFormat.Format32bppPArgb);
    using (var g = Graphics.FromImage(bmp)) {
      g.Clear(bg);
      g.CompositingMode = CompositingMode.SourceOver;
      g.CompositingQuality = CompositingQuality.HighQuality;
      // Bilinear, not bicubic: bicubic overshoots at edges and leaves
      // off-palette opaque pixels.
      g.InterpolationMode = InterpolationMode.HighQualityBilinear;
      g.PixelOffsetMode = PixelOffsetMode.HighQuality;
      g.SmoothingMode = SmoothingMode.HighQuality;
      int s = (int)Math.Round(canvas * scale);
      int o = (canvas - s) / 2;
      using (var attrs = new ImageAttributes()) {
        attrs.SetWrapMode(WrapMode.TileFlipXY);
        g.DrawImage(mark, new Rectangle(o, o, s, s), 0, 0, mark.Width, mark.Height, GraphicsUnit.Pixel, attrs);
      }
    }
    var straight = bmp.Clone(new Rectangle(0, 0, canvas, canvas), PixelFormat.Format32bppArgb);
    bmp.Dispose();
    return straight;
  }
}
"@

function Get-Color([string]$hex) { [System.Drawing.ColorTranslator]::FromHtml($hex) }

function Save-Png([System.Drawing.Bitmap]$bmp, [string]$path) {
  $dir = Split-Path -Parent $path
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
  $bmp.Save((Join-Path (Get-Location) $path), [System.Drawing.Imaging.ImageFormat]::Png)
  "{0,-60} {1}x{2}" -f $path, $bmp.Width, $bmp.Height
  $bmp.Dispose()
}

$stream = [IO.File]::OpenRead((Resolve-Path $Source))
try {
  $decoder = [System.Windows.Media.Imaging.BitmapDecoder]::Create($stream, 'None', 'OnLoad')
  $frame = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap(
    $decoder.Frames[0], [System.Windows.Media.PixelFormats]::Bgra32, $null, 0)
  $w = $frame.PixelWidth; $h = $frame.PixelHeight
  $px = New-Object byte[] ($w * $h * 4)
  $frame.CopyPixels($px, $w * 4, 0)
} finally { $stream.Close() }

$mark = [BrandMark]::Extract($px, $w, $h,
  (Get-Color $SrcTeal), (Get-Color $SrcOrange), (Get-Color $Teal), (Get-Color $Orange))
$white = [BrandMark]::White($mark)
$clear = [System.Drawing.Color]::Transparent

Save-Png ([BrandMark]::Render($mark, 512, 1.0, $clear)) 'assets/brand/bekara_mark.png'
Save-Png ([BrandMark]::Render($mark, 1024, 0.52, $clear)) 'tool/brand/out/icon_foreground.png'
Save-Png ([BrandMark]::Render($white, 1024, 0.52, $clear)) 'tool/brand/out/icon_monochrome.png'
Save-Png ([BrandMark]::Render($mark, 1024, 0.70, (Get-Color $Cream))) 'tool/brand/out/icon_legacy.png'
$densities = [ordered]@{ mdpi = 96; hdpi = 144; xhdpi = 192; xxhdpi = 288; xxxhdpi = 384 }
foreach ($d in $densities.Keys) {
  Save-Png ([BrandMark]::Render($mark, $densities[$d], 1.0, $clear)) "android/app/src/main/res/drawable-$d/launch_logo.png"
  # Android 12+ splash icon canvas is 240dp (2.5x the 96dp launch logo).
  Save-Png ([BrandMark]::Render($mark, [int]($densities[$d] * 2.5), 0.52, $clear)) "android/app/src/main/res/drawable-$d/splash_icon.png"
}
$mark.Dispose(); $white.Dispose()
