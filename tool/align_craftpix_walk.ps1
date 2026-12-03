param(
  [ValidateRange(1, 4)]
  [int]$Variant = 2
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$workspace = Split-Path -Parent $PSScriptRoot
$folder = Join-Path $workspace "art\sprite-proposals\20261014\craftpix-zombie-$Variant-green"
$sourcePath = Join-Path $folder 'Walk.png'
$outputPath = Join-Path $folder 'Walk-stationary.png'
$offsets = if ($Variant -eq 2) { @(3, 0, 0, 0) } else { @(0, 0, 0, 0) }

$source = [System.Drawing.Bitmap]::FromFile($sourcePath)
try {
  if ($source.Width -ne 128 -or $source.Height -ne 32) {
    throw "Unexpected walk atlas dimensions: $($source.Width)x$($source.Height)"
  }
  $aligned = New-Object System.Drawing.Bitmap(128, 32, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  try {
    for ($frame = 0; $frame -lt 4; $frame++) {
      $dx = $offsets[$frame]
      for ($y = 0; $y -lt 32; $y++) {
        for ($x = 0; $x -lt 32; $x++) {
          $pixel = $source.GetPixel($frame * 32 + $x, $y)
          if ($pixel.A -eq 0) { continue }
          $targetX = $x + $dx
          if ($targetX -lt 0 -or $targetX -ge 32) {
            throw "Frame $frame would clip an opaque pixel at x=$x"
          }
          $aligned.SetPixel($frame * 32 + $targetX, $y, $pixel)
        }
      }
    }
    $aligned.Save($outputPath, [System.Drawing.Imaging.ImageFormat]::Png)
    Write-Output "Saved $outputPath with horizontal frame offsets: $($offsets -join ', ')"
  } finally {
    $aligned.Dispose()
  }
} finally {
  $source.Dispose()
}
