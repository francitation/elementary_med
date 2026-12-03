$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$workspace = Split-Path -Parent $PSScriptRoot
$sourceDir = Join-Path $workspace 'craftpix-net-794432-free-urban-zombie-survival-pixel-art-minigame-kit\Characters\Character_3'
$outputDir = Join-Path $workspace 'art\sprite-proposals\20261014\hero-medic-craftpix3-v1'
New-Item -ItemType Directory -Path $outputDir -Force | Out-Null

$colors = @{
  outline = [System.Drawing.Color]::FromArgb(255, 5, 4, 3)
  hair = [System.Drawing.Color]::FromArgb(255, 25, 21, 29)
  navyLight = [System.Drawing.Color]::FromArgb(255, 58, 76, 119)
  navyMid = [System.Drawing.Color]::FromArgb(255, 37, 55, 94)
  navyDark = [System.Drawing.Color]::FromArgb(255, 27, 41, 68)
  skin = [System.Drawing.Color]::FromArgb(255, 255, 213, 171)
  hat = [System.Drawing.Color]::FromArgb(255, 79, 48, 42)
  hatShade = [System.Drawing.Color]::FromArgb(255, 51, 33, 38)
  hatLight = [System.Drawing.Color]::FromArgb(255, 111, 67, 51)
  hatBand = [System.Drawing.Color]::FromArgb(255, 169, 96, 54)
  gold = [System.Drawing.Color]::FromArgb(255, 246, 185, 57)
  goldLight = [System.Drawing.Color]::FromArgb(255, 255, 221, 92)
  green = [System.Drawing.Color]::FromArgb(255, 91, 135, 62)
  greenLight = [System.Drawing.Color]::FromArgb(255, 155, 188, 88)
  ivory = [System.Drawing.Color]::FromArgb(255, 244, 232, 201)
  ivoryShade = [System.Drawing.Color]::FromArgb(255, 202, 185, 151)
  bag = [System.Drawing.Color]::FromArgb(255, 150, 82, 51)
  bagShade = [System.Drawing.Color]::FromArgb(255, 91, 50, 39)
  smile = [System.Drawing.Color]::FromArgb(255, 181, 65, 69)
}

function Pixel([System.Drawing.Bitmap]$image, [int]$frame, [int]$x, [int]$y, [System.Drawing.Color]$color) {
  if ($x -ge 0 -and $x -lt 32 -and $y -ge 0 -and $y -lt 32) {
    $image.SetPixel($frame * 32 + $x, $y, $color)
  }
}

function Line([System.Drawing.Bitmap]$image, [int]$frame, [int]$left, [int]$right, [int]$y, [System.Drawing.Color]$color) {
  for ($x = $left; $x -le $right; $x++) { Pixel $image $frame $x $y $color }
}

function Box([System.Drawing.Bitmap]$image, [int]$frame, [int]$left, [int]$top, [int]$right, [int]$bottom, [System.Drawing.Color]$color) {
  for ($y = $top; $y -le $bottom; $y++) { Line $image $frame $left $right $y $color }
}

function Decorate([System.Drawing.Bitmap]$image, [int]$frame, [int]$faceX, [int]$faceY, [bool]$masked) {
  # Bag and strap: behind the arm, with one warm buckle pixel.
  Box $image $frame ($faceX - 8) ($faceY + 5) ($faceX - 4) ($faceY + 8) $colors.outline
  Box $image $frame ($faceX - 7) ($faceY + 5) ($faceX - 5) ($faceY + 7) $colors.bag
  Line $image $frame ($faceX - 7) ($faceX - 5) ($faceY + 6) $colors.bagShade
  Pixel $image $frame ($faceX - 6) ($faceY + 6) $colors.gold
  Pixel $image $frame ($faceX - 1) ($faceY + 5) $colors.gold

  # Short hair and the little gold bow remain visible under the hat.
  Pixel $image $frame ($faceX - 7) ($faceY + 2) $colors.gold
  Line $image $frame ($faceX - 8) ($faceX - 6) ($faceY + 3) $colors.gold
  Pixel $image $frame ($faceX - 7) ($faceY + 4) $colors.goldLight
  Pixel $image $frame ($faceX - 6) ($faceY + 4) $colors.hair

  # Low-crown broad-brim hat with one small herb sprig in its band.
  Line $image $frame ($faceX - 4) ($faceX + 4) ($faceY - 8) $colors.outline
  Box $image $frame ($faceX - 5) ($faceY - 7) ($faceX + 5) ($faceY - 5) $colors.outline
  Box $image $frame ($faceX - 4) ($faceY - 7) ($faceX + 4) ($faceY - 5) $colors.hat
  Line $image $frame ($faceX - 2) ($faceX + 2) ($faceY - 7) $colors.hatLight
  Line $image $frame ($faceX - 6) ($faceX + 6) ($faceY - 4) $colors.hatBand
  Line $image $frame ($faceX - 8) ($faceX + 10) ($faceY - 3) $colors.outline
  Line $image $frame ($faceX - 7) ($faceX + 9) ($faceY - 2) $colors.hatShade
  Pixel $image $frame ($faceX - 4) ($faceY - 5) $colors.green
  Pixel $image $frame ($faceX - 3) ($faceY - 6) $colors.greenLight
  Pixel $image $frame ($faceX - 2) ($faceY - 5) $colors.green
  Pixel $image $frame ($faceX - 1) ($faceY - 4) $colors.goldLight

  if ($masked) {
    # Exactly one mask: ivory eye plate and beak, on the face only.
    Line $image $frame ($faceX + 2) ($faceX + 6) ($faceY - 1) $colors.outline
    Line $image $frame ($faceX + 1) ($faceX + 8) $faceY $colors.outline
    Line $image $frame ($faceX + 1) ($faceX + 10) ($faceY + 1) $colors.outline
    Line $image $frame ($faceX + 2) ($faceX + 12) ($faceY + 2) $colors.outline
    Line $image $frame ($faceX + 3) ($faceX + 10) ($faceY + 3) $colors.outline
    Line $image $frame ($faceX + 2) ($faceX + 6) $faceY $colors.ivory
    Line $image $frame ($faceX + 2) ($faceX + 8) ($faceY + 1) $colors.ivory
    Line $image $frame ($faceX + 3) ($faceX + 10) ($faceY + 2) $colors.ivory
    Line $image $frame ($faceX + 4) ($faceX + 9) ($faceY + 3) $colors.ivoryShade
    Pixel $image $frame ($faceX + 4) $faceY $colors.outline
  } else {
    # Side-view gold lens and a tiny smile; the mask is absent, not doubled.
    Line $image $frame ($faceX + 2) ($faceX + 5) ($faceY + 2) $colors.skin
    Line $image $frame ($faceX + 3) ($faceX + 4) ($faceY - 1) $colors.gold
    Pixel $image $frame ($faceX + 2) $faceY $colors.gold
    Pixel $image $frame ($faceX + 5) $faceY $colors.gold
    Pixel $image $frame ($faceX + 3) ($faceY + 1) $colors.gold
    Pixel $image $frame ($faceX + 4) ($faceY + 1) $colors.gold
    Pixel $image $frame ($faceX + 4) $faceY $colors.hair
    Pixel $image $frame ($faceX + 5) ($faceY + 2) $colors.smile
  }
}

$recolors = @{
  ([System.Drawing.Color]::FromArgb(255, 20, 18, 29).ToArgb()) = $colors.hair
  ([System.Drawing.Color]::FromArgb(255, 105, 102, 130).ToArgb()) = $colors.navyLight
  ([System.Drawing.Color]::FromArgb(255, 70, 71, 98).ToArgb()) = $colors.navyMid
  ([System.Drawing.Color]::FromArgb(255, 40, 44, 60).ToArgb()) = $colors.navyDark
  ([System.Drawing.Color]::FromArgb(255, 255, 224, 183).ToArgb()) = $colors.skin
}
$sourceSkin = [System.Drawing.Color]::FromArgb(255, 255, 224, 183).ToArgb()

foreach ($name in @('Idle', 'Walk', 'Shot', 'Walk+Shot', 'Racharge', 'Attack', 'Cast', 'Dead')) {
  $source = [System.Drawing.Bitmap]::FromFile((Join-Path $sourceDir "$name.png"))
  try {
    foreach ($variant in $(if ($name -eq 'Idle') { @('masked', 'unmasked') } else { @('masked') })) {
      $image = New-Object System.Drawing.Bitmap($source.Width, $source.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
      try {
        for ($y = 0; $y -lt $source.Height; $y++) {
          for ($x = 0; $x -lt $source.Width; $x++) {
            $pixel = $source.GetPixel($x, $y)
            if ($recolors.ContainsKey($pixel.ToArgb())) { $pixel = $recolors[$pixel.ToArgb()] }
            $image.SetPixel($x, $y, $pixel)
          }
        }
        for ($frame = 0; $frame -lt ($source.Width / 32); $frame++) {
          $minFaceX = 32
          $minFaceY = 32
          for ($y = 0; $y -lt 32; $y++) {
            for ($x = 0; $x -lt 32; $x++) {
              if ($source.GetPixel($frame * 32 + $x, $y).ToArgb() -eq $sourceSkin) {
                if ($x -lt $minFaceX) { $minFaceX = $x }
                if ($y -lt $minFaceY) { $minFaceY = $y }
              }
            }
          }
          if ($minFaceX -eq 32) { throw "Missing face in $name frame $frame" }
          Decorate $image $frame $minFaceX $minFaceY ($variant -eq 'masked')
        }
        $outputName = if ($variant -eq 'unmasked') { 'Idle-unmasked.png' } else { "$name.png" }
        $output = Join-Path $outputDir $outputName
        $image.Save($output, [System.Drawing.Imaging.ImageFormat]::Png)
        Write-Output "$outputName : $($image.Width)x$($image.Height)"
      } finally {
        $image.Dispose()
      }
    }
  } finally {
    $source.Dispose()
  }
}
