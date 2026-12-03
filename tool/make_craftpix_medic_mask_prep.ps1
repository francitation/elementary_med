$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$workspace = Split-Path -Parent $PSScriptRoot
$folder = Join-Path $workspace 'art\sprite-proposals\20261014\hero-medic-craftpix3-v1'
$unmasked = [System.Drawing.Bitmap]::FromFile((Join-Path $folder 'Idle-unmasked.png'))
$masked = [System.Drawing.Bitmap]::FromFile((Join-Path $folder 'Idle.png'))
$combat = [System.Drawing.Bitmap]::FromFile((Join-Path $folder 'Shot.png'))
$atlas = [System.Drawing.Bitmap]::new(192, 32, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

try {
  $faceX = 15
  $faceY = 20
  $offsets = @(6, 4, 2, 1)
  $maskRows = @(
    @(2, 6, -1),
    @(1, 8, 0),
    @(1, 10, 1),
    @(2, 12, 2),
    @(3, 10, 3)
  )

  for ($frame = 0; $frame -lt 6; $frame++) {
    $source = if ($frame -lt 4) { $unmasked } elseif ($frame -eq 4) { $masked } else { $combat }
    for ($y = 0; $y -lt 32; $y++) {
      for ($x = 0; $x -lt 32; $x++) {
        $atlas.SetPixel($frame * 32 + $x, $y, $source.GetPixel($x, $y))
      }
    }
    if ($frame -lt 4) {
      $dy = $offsets[$frame]
      foreach ($row in $maskRows) {
        $left = [int]$row[0]
        $right = [int]$row[1]
        $localY = [int]$row[2]
        for ($localX = $left; $localX -le $right; $localX++) {
          $x = $faceX + $localX
          $sourceY = $faceY + $localY
          $targetY = $sourceY + $dy
          if ($x -ge 32 -or $targetY -ge 32) { throw 'Mask would be clipped' }
          $atlas.SetPixel($frame * 32 + $x, $targetY, $masked.GetPixel($x, $sourceY))
        }
      }
      # A small visible hand follows the mask upward.
      $handY = [Math]::Min(30, $faceY + $dy + 2)
      $atlas.SetPixel($frame * 32 + $faceX + 1, $handY, [System.Drawing.Color]::FromArgb(255, 255, 213, 171))
      $atlas.SetPixel($frame * 32 + $faceX + 2, $handY, [System.Drawing.Color]::FromArgb(255, 255, 213, 171))
    }
  }
  $output = Join-Path $folder 'MaskPrep.png'
  $atlas.Save($output, [System.Drawing.Imaging.ImageFormat]::Png)
  Write-Output $output
} finally {
  $atlas.Dispose()
  $combat.Dispose()
  $masked.Dispose()
  $unmasked.Dispose()
}
