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
  # Machado 2009 severity 1.0 approximation via GDI+ ColorMatrix (transposed for row-vector multiply)
  $src = [System.Drawing.Bitmap]::new($Ours)
  $dst = [System.Drawing.Bitmap]::new($src.Width, $src.Height)
  $g = [System.Drawing.Graphics]::FromImage($dst)
  $rows = if ($Kind -eq "protanopia") {
    @(
      [float[]]@(0.152286, 0.114503, -0.003882, 0.0, 0.0),
      [float[]]@(1.052583, 0.786281, -0.048116, 0.0, 0.0),
      [float[]]@(-0.204868, 0.099216, 1.051998, 0.0, 0.0),
      [float[]]@(0.0, 0.0, 0.0, 1.0, 0.0),
      [float[]]@(0.0, 0.0, 0.0, 0.0, 1.0)
    )
  } else {
    @(
      [float[]]@(0.367322, 0.280085, -0.011820, 0.0, 0.0),
      [float[]]@(0.860646, 0.672501,  0.042940, 0.0, 0.0),
      [float[]]@(-0.227968, 0.047413, 0.968881, 0.0, 0.0),
      [float[]]@(0.0, 0.0, 0.0, 1.0, 0.0),
      [float[]]@(0.0, 0.0, 0.0, 0.0, 1.0)
    )
  }
  $cm = [System.Drawing.Imaging.ColorMatrix]::new($rows)
  $ia = [System.Drawing.Imaging.ImageAttributes]::new()
  $ia.SetColorMatrix($cm)
  $rect = [System.Drawing.Rectangle]::new(0, 0, $src.Width, $src.Height)
  $g.DrawImage($src, $rect, 0, 0, $src.Width, $src.Height, [System.Drawing.GraphicsUnit]::Pixel, $ia)
  $dst.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
  $ia.Dispose(); $g.Dispose(); $dst.Dispose(); $src.Dispose()
  Write-Output "Simulated $Kind -> $Out"
}
