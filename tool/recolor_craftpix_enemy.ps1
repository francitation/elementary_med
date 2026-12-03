param(
  [ValidateRange(1, 4)]
  [int]$Variant = 2
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$workspace = Split-Path -Parent $PSScriptRoot
$sourceDir = Join-Path $workspace "craftpix-net-794432-free-urban-zombie-survival-pixel-art-minigame-kit\Enimies\Enimies_$Variant"
$outputDir = Join-Path $workspace "art\sprite-proposals\20261014\craftpix-zombie-$Variant-green"
New-Item -ItemType Directory -Path $outputDir -Force | Out-Null

$skinBefore = [System.Drawing.Color]::FromArgb(255, 199, 176, 139)
$skinAfter = [System.Drawing.Color]::FromArgb(255, 155, 207, 134)

$names = @('Idle', 'Walk', 'Attack', 'Hart', 'Dead')
foreach ($optionalName in @('Walk+Attack', 'Attack+Walk', '3')) {
  if (Test-Path -LiteralPath (Join-Path $sourceDir "$optionalName.png")) {
    $names += $optionalName
  }
}

foreach ($name in $names) {
  $sourcePath = Join-Path $sourceDir "$name.png"
  $outputPath = Join-Path $outputDir "$name.png"
  $source = [System.Drawing.Bitmap]::FromFile($sourcePath)
  try {
    $edited = New-Object System.Drawing.Bitmap($source.Width, $source.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
      $changed = 0
      for ($y = 0; $y -lt $source.Height; $y++) {
        for ($x = 0; $x -lt $source.Width; $x++) {
          $pixel = $source.GetPixel($x, $y)
          if ($pixel.ToArgb() -eq $skinBefore.ToArgb()) {
            $edited.SetPixel($x, $y, $skinAfter)
            $changed++
          } else {
            $edited.SetPixel($x, $y, $pixel)
          }
        }
      }
      $edited.Save($outputPath, [System.Drawing.Imaging.ImageFormat]::Png)
      Write-Output "$name : $($source.Width)x$($source.Height), $changed skin pixels recolored"
    } finally {
      $edited.Dispose()
    }
  } finally {
    $source.Dispose()
  }
}
