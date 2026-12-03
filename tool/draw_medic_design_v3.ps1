$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$outDir = Join-Path $root 'art\sprite-proposals\20261014\hero-medic-design-v3'
New-Item -ItemType Directory -Path $outDir -Force | Out-Null

$ink = [Drawing.Color]::FromArgb(255,18,15,24)
$hair = [Drawing.Color]::FromArgb(255,35,27,37)
$hairHi = [Drawing.Color]::FromArgb(255,71,49,56)
$skin = [Drawing.Color]::FromArgb(255,255,218,183)
$skinShade = [Drawing.Color]::FromArgb(255,225,171,145)
$navy = [Drawing.Color]::FromArgb(255,47,65,119)
$navyHi = [Drawing.Color]::FromArgb(255,76,95,162)
$navyShade = [Drawing.Color]::FromArgb(255,30,43,81)
$hat = [Drawing.Color]::FromArgb(255,98,59,48)
$hatHi = [Drawing.Color]::FromArgb(255,144,85,58)
$hatShade = [Drawing.Color]::FromArgb(255,64,43,47)
$bag = [Drawing.Color]::FromArgb(255,162,86,49)
$bagHi = [Drawing.Color]::FromArgb(255,204,116,61)
$gold = [Drawing.Color]::FromArgb(255,250,183,47)
$goldHi = [Drawing.Color]::FromArgb(255,255,223,90)
$herb = [Drawing.Color]::FromArgb(255,106,161,66)
$ivory = [Drawing.Color]::FromArgb(255,246,232,202)
$ivoryShade = [Drawing.Color]::FromArgb(255,205,181,149)
$red = [Drawing.Color]::FromArgb(255,185,67,77)
$boot = [Drawing.Color]::FromArgb(255,65,42,45)

function Dot([Drawing.Bitmap]$im,[int]$x,[int]$y,[Drawing.Color]$c){
  if($x -ge 0 -and $x -lt 32 -and $y -ge 0 -and $y -lt 40){$im.SetPixel($x,$y,$c)}
}
function Row([Drawing.Bitmap]$im,[int]$left,[int]$right,[int]$y,[Drawing.Color]$c){
  for($x=$left;$x -le $right;$x++){Dot $im $x $y $c}
}
function Rect([Drawing.Bitmap]$im,[int]$left,[int]$top,[int]$right,[int]$bottom,[Drawing.Color]$c){
  for($y=$top;$y -le $bottom;$y++){Row $im $left $right $y $c}
}

function Draw([bool]$masked){
  $im=New-Object Drawing.Bitmap(32,40,[Drawing.Imaging.PixelFormat]::Format32bppArgb)

  # Two distinct legs and gold-buckled boots: same foot baseline in both poses.
  Rect $im 13 29 16 38 $ink
  Rect $im 20 29 23 38 $ink
  Rect $im 14 31 15 38 $boot
  Rect $im 21 31 22 38 $boot
  Row $im 11 17 39 $ink
  Row $im 19 25 39 $ink
  Row $im 12 16 38 $boot
  Row $im 20 24 38 $boot
  Dot $im 14 35 $gold
  Dot $im 22 35 $gold

  # An unmistakable A-line coat: narrow waist, wide swinging hem.
  Row $im 13 22 19 $ink
  Rect $im 12 20 23 23 $ink
  Rect $im 13 20 22 23 $navy
  Row $im 14 21 20 $navyHi
  Row $im 14 21 24 $ink
  Row $im 15 20 24 $navy
  Row $im 14 21 25 $ink
  Row $im 15 20 25 $hatShade
  Row $im 14 21 26 $ink
  Row $im 15 20 26 $navyShade
  Row $im 13 22 27 $navy
  Row $im 11 24 28 $navy
  Row $im 10 26 29 $navy
  Row $im 9 27 30 $navy
  Row $im 9 27 31 $navy
  Row $im 9 27 32 $ink
  Row $im 10 15 30 $navyHi
  Row $im 10 14 31 $navyShade
  Row $im 21 26 30 $navyHi
  Row $im 22 26 31 $navyShade
  Row $im 16 20 27 $ink
  Row $im 17 19 28 $navyShade
  Row $im 16 18 29 $navyShade
  Row $im 16 17 30 $navyShade
  Row $im 15 20 25 $hatShade
  Dot $im 18 26 $goldHi

  # Asymmetric short bob with two outward-curled ends, not a solid hood.
  Row $im 10 23 11 $ink
  Rect $im 9 12 24 18 $ink
  Rect $im 10 12 23 17 $hair
  Row $im 10 16 12 $hairHi
  Row $im 9 13 18 $hair
  Row $im 8 13 19 $ink
  Row $im 9 13 20 $hair
  Row $im 7 12 21 $ink
  Row $im 8 11 21 $hairHi
  Row $im 11 12 22 $hair
  Row $im 23 26 19 $ink
  Row $im 23 25 20 $hair
  Row $im 23 26 21 $ink
  Dot $im 24 21 $hairHi

  # Larger open face, visible ear and cheek. Three-quarter angle faces right.
  Rect $im 14 12 23 19 $ink
  Rect $im 15 13 22 18 $skin
  Row $im 16 22 19 $skinShade
  Dot $im 14 16 $skinShade
  Dot $im 23 17 $skin
  Row $im 14 18 12 $hair
  Row $im 14 16 13 $hair
  Row $im 22 23 13 $hair
  Dot $im 23 14 $hair
  Dot $im 24 15 $hair
  Dot $im 24 16 $hairHi

  # Collar, small hands and the diagonally worn medical bag.
  Row $im 14 16 20 $navyHi
  Row $im 20 23 20 $navyHi
  Dot $im 18 20 $gold
  Rect $im 10 21 12 25 $ink
  Rect $im 11 22 12 24 $navy
  Dot $im 11 26 $skin
  Rect $im 23 21 25 25 $ink
  Rect $im 23 22 24 24 $navy
  Dot $im 24 26 $skin
  Dot $im 13 20 $bagHi
  Dot $im 14 22 $bagHi
  Dot $im 15 24 $bagHi
  Dot $im 16 26 $bagHi
  Rect $im 5 25 11 30 $ink
  Rect $im 6 25 10 29 $bag
  Row $im 6 10 26 $bagHi
  Dot $im 8 28 $gold

  # Low-crown hat and brim; herbs, NOT a second mask.
  Row $im 11 21 6 $ink
  Rect $im 9 7 23 10 $ink
  Rect $im 10 7 22 9 $hat
  Row $im 11 20 7 $hatHi
  Row $im 9 23 10 $hatShade
  Row $im 10 22 11 $gold
  Row $im 4 27 12 $ink
  Row $im 5 26 13 $hatShade
  Dot $im 11 8 $herb
  Dot $im 12 7 $herb
  Dot $im 13 8 $herb
  Dot $im 14 9 $herb
  Dot $im 15 10 $goldHi

  # Gold bow tied in her hair remains readable at native resolution.
  Row $im 6 11 16 $gold
  Row $im 5 12 17 $gold
  Dot $im 8 17 $goldHi
  Row $im 5 7 18 $gold
  Dot $im 11 18 $gold
  Dot $im 6 19 $gold
  Dot $im 11 19 $gold

  if($masked){
    # One mask only, attached to face and tapering into a rightward beak.
    Row $im 16 23 14 $ink
    Row $im 15 25 15 $ink
    Row $im 15 27 16 $ink
    Row $im 16 29 17 $ink
    Row $im 17 28 18 $ink
    Row $im 18 25 19 $ink
    Row $im 16 22 15 $ivory
    Row $im 16 25 16 $ivory
    Row $im 17 27 17 $ivory
    Row $im 18 26 18 $ivoryShade
    Dot $im 18 15 $ink
    Dot $im 19 15 $ink
  }else{
    # Two small round lenses, warm eyes, and a smile.
    Row $im 15 17 14 $goldHi
    Row $im 20 22 14 $goldHi
    Dot $im 15 15 $gold
    Dot $im 17 15 $gold
    Dot $im 18 15 $gold
    Dot $im 20 15 $gold
    Dot $im 22 15 $gold
    Row $im 15 17 16 $gold
    Row $im 20 22 16 $gold
    Dot $im 16 15 $hair
    Dot $im 21 15 $hair
    Row $im 19 21 18 $red
    Dot $im 21 17 $skinShade
  }
  return $im
}

foreach($masked in @($false,$true)){
  $name=if($masked){'masked'}else{'unmasked'}
  $im=Draw $masked
  try{
    $im.Save((Join-Path $outDir "$name.png"),[Drawing.Imaging.ImageFormat]::Png)
    $preview=New-Object Drawing.Bitmap(320,400,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try{
      $g=[Drawing.Graphics]::FromImage($preview)
      try{
        $g.Clear([Drawing.Color]::FromArgb(255,28,42,52))
        $g.InterpolationMode=[Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
        $g.PixelOffsetMode=[Drawing.Drawing2D.PixelOffsetMode]::Half
        $g.DrawImage($im,[Drawing.Rectangle]::new(0,0,320,400),[Drawing.Rectangle]::new(0,0,32,40),[Drawing.GraphicsUnit]::Pixel)
      }finally{$g.Dispose()}
      $preview.Save((Join-Path $outDir "$name-preview.png"),[Drawing.Imaging.ImageFormat]::Png)
    }finally{$preview.Dispose()}
  }finally{$im.Dispose()}
}
Write-Output $outDir
