$ErrorActionPreference = 'Stop'

$sourceDir = 'C:\Proyectos\App Medicine\craftpix-net-794432-free-urban-zombie-survival-pixel-art-minigame-kit\Enimies\Enimies_1'
$outputDir = Split-Path -Parent $PSCommandPath
$skinBefore = [System.Drawing.Color]::FromArgb(255, 199, 176, 139)
$skinAfter = [System.Drawing.Color]::FromArgb(255, 155, 207, 134)

Add-Type -AssemblyName System.Drawing

foreach ($name in @('Idle', 'Walk', 'Walk+Attack', 'Attack', 'Hart', 'Dead')) {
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
