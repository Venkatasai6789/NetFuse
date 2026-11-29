param(
  [Parameter(Mandatory=$true)][ValidateSet("crop","sheet","cvd")][string]$Cmd,
  [string]$Ref,
  [string]$Region,
  [string]$Ours,
  [string]$Theirs,
  [string]$Kind,
  [Parameter(Mandatory=$true)][string]$Out
)
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$regions = Get-Content (Join-Path $PSScriptRoot "ref_regions.json") -Raw | ConvertFrom-Json

$outDir = Split-Path -Parent $Out
if ($outDir -and -not (Test-Path $outDir)) { New-Item -ItemType Directory -Force -Path $outDir | Out-Null }

if ($Cmd -eq "crop") {
  $spec = $regions.$Ref
  $box = $spec.regions.$Region
  $srcPath = Join-Path $root $spec.file
  $src = [System.Drawing.Bitmap]::new($srcPath)
  $rect = [System.Drawing.Rectangle]::new($box[0], $box[1], ($box[2] - $box[0]), ($box[3] - $box[1]))
  $cropped = $src.Clone($rect, $src.PixelFormat)
  $cropped.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
  $cropped.Dispose(); $src.Dispose()
  Write-Output "Cropped $Ref/$Region -> $Out"
} elseif ($Cmd -eq "sheet") {
  $a = [System.Drawing.Bitmap]::new($Ours)
  $b = [System.Drawing.Bitmap]::new($Theirs)
  $h = 900
  $aw = [int]($a.Width * $h / $a.Height)
  $bw = [int]($b.Width * $h / $b.Height)
  $canvas = [System.Drawing.Bitmap]::new($aw + $bw + 60, $h + 60)
  $g = [System.Drawing.Graphics]::FromImage($canvas)
  $g.Clear([System.Drawing.Color]::FromArgb(24, 24, 26))
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.DrawImage($a, 20, 40, $aw, $h)
  $g.DrawImage($b, $aw + 40, 40, $bw, $h)
  $font = [System.Drawing.Font]::new("Segoe UI", 14, [System.Drawing.FontStyle]::Bold)
  $brush = [System.Drawing.SolidBrush]::new([System.Drawing.Color]::FromArgb(245, 245, 246))
  $g.DrawString("NETFUSE (ours)", $font, $brush, 20, 10)
  $g.DrawString("REFERENCE", $font, $brush, $aw + 40, 10)
  $canvas.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $canvas.Dispose(); $a.Dispose(); $b.Dispose()
  Write-Output "Built comparison sheet -> $Out"
} elseif ($Cmd -eq "cvd") {
  # Machado 2009 severity 1.0 approximation
  $src = [System.Drawing.Bitmap]::new($Ours)
  $dst = [System.Drawing.Bitmap]::new($src.Width, $src.Height)
  $m = if ($Kind -eq "protanopia") {
    @(@(0.152286, 1.052583, -0.204868), @(0.114503, 0.786281, 0.099216), @(-0.003882, -0.048116, 1.051998))
  } else {
    @(@(0.367322, 0.860646, -0.227968), @(0.280085, 0.672501, 0.047413), @(-0.011820, 0.042940, 0.968881))
  }
  for ($y = 0; $y -lt $src.Height; $y++) {
    for ($x = 0; $x -lt $src.Width; $x++) {
      $p = $src.GetPixel($x, $y)
      $r = $p.R / 255.0; $gr = $p.G / 255.0; $bl = $p.B / 255.0
      $nr = [math]::Min(255, [math]::Max(0, [int](($m[0][0]*$r + $m[0][1]*$gr + $m[0][2]*$bl) * 255)))
      $ng = [math]::Min(255, [math]::Max(0, [int](($m[1][0]*$r + $m[1][1]*$gr + $m[1][2]*$bl) * 255)))
      $nb = [math]::Min(255, [math]::Max(0, [int](($m[2][0]*$r + $m[2][1]*$gr + $m[2][2]*$bl) * 255)))
      $dst.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($p.A, $nr, $ng, $nb))
    }
  }
  $dst.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
  $dst.Dispose(); $src.Dispose()
  Write-Output "Simulated $Kind -> $Out"
}
