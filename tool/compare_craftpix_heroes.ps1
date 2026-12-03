$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$workspace = Split-Path -Parent $PSScriptRoot
$root = Join-Path $workspace 'craftpix-net-794432-free-urban-zombie-survival-pixel-art-minigame-kit\Characters'
$output = Join-Path $workspace 'art\sprite-proposals\20261014\hero-bases-comparison.png'
$scale = 8
$cellSize = 32 * $scale
$margin = 16
$labelHeight = 30
$canvas = [System.Drawing.Bitmap]::new((($cellSize + $margin) * 5), (($cellSize + $labelHeight + $margin) * 2))
$graphics = [System.Drawing.Graphics]::FromImage($canvas)
try {
  $graphics.Clear([System.Drawing.Color]::FromArgb(28, 42, 52))
  $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
  $font = New-Object System.Drawing.Font('Arial', 12)
  try {
    foreach ($variant in 1..5) {
      $left = ($variant - 1) * ($cellSize + $margin)
      foreach ($entry in @(@('Idle', 0), @('Shot', 1))) {
        $name = [string]$entry[0]
        $row = [int]$entry[1]
        $top = $row * ($cellSize + $labelHeight + $margin)
        $sourcePath = Join-Path $root "Character_$variant\$name.png"
        $source = [System.Drawing.Bitmap]::FromFile($sourcePath)
        try {
          $sourceRect = [System.Drawing.Rectangle]::new(0, 0, 32, 32)
          $destinationRect = [System.Drawing.Rectangle]::new($left, ($top + $labelHeight), $cellSize, $cellSize)
          $graphics.DrawImage($source, $destinationRect, $sourceRect, [System.Drawing.GraphicsUnit]::Pixel)
          $graphics.DrawString("$variant / $name", $font, $brush, $left, $top)
        } finally {
          $source.Dispose()
        }
      }
    }
  } finally {
    $font.Dispose()
    $brush.Dispose()
  }
  $canvas.Save($output, [System.Drawing.Imaging.ImageFormat]::Png)
  Write-Output $output
} finally {
  $graphics.Dispose()
  $canvas.Dispose()
}
