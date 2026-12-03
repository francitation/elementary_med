$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Remove-Item Alias:R -Force -ErrorAction SilentlyContinue
Remove-Item Alias:H -Force -ErrorAction SilentlyContinue

$workspace = Split-Path -Parent $PSScriptRoot
$sourceDir = Join-Path $workspace 'craftpix-net-794432-free-urban-zombie-survival-pixel-art-minigame-kit\Characters\Character_5'
$outputDir = Join-Path $workspace 'art\sprite-proposals\20261014\hero-medic-craftpix5-v2'
New-Item -ItemType Directory -Path $outputDir -Force | Out-Null

$C = @{
  ink = [Drawing.Color]::FromArgb(255, 9, 8, 16)
  hair = [Drawing.Color]::FromArgb(255, 27, 23, 34)
  hairLight = [Drawing.Color]::FromArgb(255, 52, 42, 50)
  face = [Drawing.Color]::FromArgb(255, 255, 214, 172)
  faceShade = [Drawing.Color]::FromArgb(255, 224, 164, 139)
  navy = [Drawing.Color]::FromArgb(255, 49, 69, 116)
  navyLight = [Drawing.Color]::FromArgb(255, 69, 91, 147)
  navyDark = [Drawing.Color]::FromArgb(255, 30, 45, 79)
  boot = [Drawing.Color]::FromArgb(255, 47, 33, 39)
  brown = [Drawing.Color]::FromArgb(255, 105, 63, 51)
  brownLight = [Drawing.Color]::FromArgb(255, 148, 85, 58)
  brownDark = [Drawing.Color]::FromArgb(255, 65, 42, 43)
  gold = [Drawing.Color]::FromArgb(255, 248, 185, 55)
  goldLight = [Drawing.Color]::FromArgb(255, 255, 224, 111)
  herb = [Drawing.Color]::FromArgb(255, 109, 156, 76)
  ivory = [Drawing.Color]::FromArgb(255, 246, 231, 198)
  ivoryShade = [Drawing.Color]::FromArgb(255, 207, 185, 150)
  smile = [Drawing.Color]::FromArgb(255, 189, 69, 78)
  gun = [Drawing.Color]::FromArgb(255, 55, 53, 63)
  muzzle = [Drawing.Color]::FromArgb(255, 255, 221, 92)
}

function P([Drawing.Bitmap]$im, [int]$f, [int]$x, [int]$y, [Drawing.Color]$c) {
  if ($x -ge 0 -and $x -lt 32 -and $y -ge 0 -and $y -lt 32) { $im.SetPixel($f*32+$x,$y,$c) }
}
function H([Drawing.Bitmap]$im,[int]$f,[int]$x0,[int]$x1,[int]$y,[Drawing.Color]$c) {
  for($x=$x0;$x -le $x1;$x++){ P $im $f $x $y $c }
}
function R([Drawing.Bitmap]$im,[int]$f,[int]$x0,[int]$y0,[int]$x1,[int]$y1,[Drawing.Color]$c) {
  for($y=$y0;$y -le $y1;$y++){ H $im $f $x0 $x1 $y $c }
}

function SourceColor([Drawing.Color]$s,[int]$sy,[bool]$masked) {
  if ($s.A -eq 0) { return [Drawing.Color]::Transparent }
  $v = $s.ToArgb()
  if ($v -eq [Drawing.Color]::FromArgb(255,5,4,3).ToArgb()) { return $C.ink }
  if ($v -eq [Drawing.Color]::FromArgb(255,20,18,29).ToArgb() -or $v -eq [Drawing.Color]::FromArgb(255,6,6,8).ToArgb()) { return $C.boot }
  if ($v -eq [Drawing.Color]::FromArgb(255,232,138,54).ToArgb()) { if($sy -lt 24){return $C.hairLight}; return $C.navy }
  if ($v -eq [Drawing.Color]::FromArgb(255,176,91,44).ToArgb()) { if($sy -lt 24){return $C.hair}; return $C.navyDark }
  if ($v -eq [Drawing.Color]::FromArgb(255,255,255,255).ToArgb()) { if($masked){return $C.ivory}; return $C.face }
  if ($v -eq [Drawing.Color]::FromArgb(255,201,212,253).ToArgb()) { if($masked){return $C.ivoryShade}; return $C.faceShade }
  if ($v -eq [Drawing.Color]::FromArgb(255,248,197,58).ToArgb()) { return $C.gold }
  if ($v -eq [Drawing.Color]::FromArgb(255,147,148,70).ToArgb()) { return $C.gun }
  return $s
}

function DrawHero([Drawing.Bitmap]$im,[int]$f,[string]$name,[bool]$masked) {
  # Bob silhouette, separate from the hat and the face. The short, stepped
  # ends are deliberate: this should not read as the old hood or long locks.
  R $im $f 10 14 17 21 $C.ink
  R $im $f 11 15 16 20 $C.hair
  H $im $f 11 15 16 $C.hairLight
  H $im $f 11 13 20 $C.hairLight
  R $im $f 10 21 12 23 $C.ink
  R $im $f 11 21 13 22 $C.hairLight
  P $im $f 14 23 $C.hair

  # Face facing right. The unmasked expression must remain legible at 1x.
  R $im $f 16 15 24 21 $C.ink
  R $im $f 16 16 23 19 $C.face
  H $im $f 17 23 20 $C.face
  H $im $f 18 22 21 $C.faceShade
  P $im $f 15 19 $C.faceShade
  H $im $f 15 18 15 $C.hair
  P $im $f 16 16 $C.hair
  R $im $f 24 15 25 19 $C.ink
  R $im $f 24 16 24 19 $C.hairLight
  P $im $f 25 20 $C.hair
  P $im $f 24 21 $C.hair

  # Fitted upper coat and outward-flaring lower hem; do not hide moving feet.
  H $im $f 13 22 22 $C.ink
  R $im $f 15 23 21 25 $C.navy
  H $im $f 16 20 23 $C.navyLight
  H $im $f 13 23 26 $C.ink
  H $im $f 12 24 27 $C.navy
  H $im $f 10 15 28 $C.navyDark
  H $im $f 21 26 28 $C.navyDark
  H $im $f 16 20 28 $C.navyLight
  H $im $f 9 14 29 $C.navy
  H $im $f 22 27 29 $C.navy
  H $im $f 9 10 30 $C.ink
  H $im $f 26 27 30 $C.ink
  P $im $f 10 27 $C.ink
  P $im $f 26 27 $C.ink
  H $im $f 16 20 27 $C.navyDark
  P $im $f 18 23 $C.gold
  H $im $f 16 21 25 $C.brown
  P $im $f 19 25 $C.goldLight

  # Small doctor's bag at the side, with shoulder strap and clasp.
  P $im $f 14 21 $C.brownLight
  P $im $f 13 22 $C.brownLight
  P $im $f 12 23 $C.brownLight
  R $im $f 7 24 12 28 $C.ink
  R $im $f 8 24 11 27 $C.brown
  H $im $f 8 11 25 $C.brownLight
  P $im $f 10 26 $C.gold

  # Arm and gun are on top of the coat; shot frames retain their recoil.
  $gunY = if($name -eq 'Shot' -and ($f -eq 1 -or $f -eq 2)){23}else{24}
  H $im $f 20 25 $gunY $C.ink
  H $im $f 20 27 ($gunY+1) $C.gun
  H $im $f 24 29 ($gunY+2) $C.ink
  P $im $f 21 ($gunY+1) $C.face
  P $im $f 19 25 $C.navyLight

  # Gold hair bow, kept distinct from the satchel buckle.
  P $im $f 8 17 $C.gold
  H $im $f 7 12 18 $C.gold
  P $im $f 9 18 $C.goldLight
  H $im $f 7 9 19 $C.gold
  H $im $f 11 12 19 $C.gold

  # Low-crown hat, wide brim, and one herb sprig. No second beak on the hat.
  H $im $f 11 21 7 $C.ink
  R $im $f 10 8 22 11 $C.ink
  R $im $f 11 8 21 10 $C.brown
  H $im $f 12 18 8 $C.brownLight
  H $im $f 10 22 11 $C.brownDark
  H $im $f 10 22 12 $C.gold
  H $im $f 5 26 13 $C.ink
  H $im $f 6 25 14 $C.brownDark
  P $im $f 12 11 $C.herb
  P $im $f 13 10 $C.herb
  P $im $f 14 11 $C.herb
  P $im $f 13 12 $C.goldLight

  if ($masked) {
    # One ivory beak fitted to the face, with one dark eye socket.
    H $im $f 18 24 17 $C.ink
    H $im $f 18 27 18 $C.ink
    H $im $f 18 29 19 $C.ink
    H $im $f 20 29 21 $C.ink
    H $im $f 19 23 18 $C.ivory
    H $im $f 19 27 19 $C.ivory
    H $im $f 21 28 20 $C.ivoryShade
    P $im $f 20 18 $C.ink
    P $im $f 21 18 $C.ink
  } else {
    # One gold round spectacle in profile and a visible smile.
    P $im $f 18 16 $C.gold
    P $im $f 22 16 $C.gold
    P $im $f 17 17 $C.gold
    P $im $f 19 17 $C.gold
    P $im $f 20 17 $C.gold
    P $im $f 21 17 $C.gold
    P $im $f 23 17 $C.gold
    P $im $f 18 17 $C.hair
    P $im $f 22 17 $C.hair
    P $im $f 18 18 $C.gold
    P $im $f 22 18 $C.gold
    H $im $f 21 23 20 $C.smile
  }

  if($name -eq 'Shot' -and ($f -eq 1 -or $f -eq 2)) {
    H $im $f 28 30 ($gunY+1) $C.gold
    P $im $f 30 $gunY $C.goldLight
    P $im $f 30 ($gunY+2) $C.goldLight
    if($f -eq 1){P $im $f 29 ($gunY-1) $C.goldLight}
  }
}

foreach($name in @('Idle','Walk','Shot')) {
  $source = [Drawing.Bitmap]::FromFile((Join-Path $sourceDir "$name.png"))
  try {
    foreach($variant in $(if($name -eq 'Idle'){@('unmasked','masked')}else{@('masked')})) {
      $masked = $variant -eq 'masked'
      $out = New-Object Drawing.Bitmap($source.Width,32,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
      try {
        $frames = [int]($source.Width/32)
        for($f=0;$f -lt $frames;$f++) {
          $shift = if($name -eq 'Walk'){2}else{0}
          for($dy=10;$dy -lt 32;$dy++) {
            for($dx=0;$dx -lt 32;$dx++) {
              $sx=[int][Math]::Round(16+($dx-16)/1.25)-$shift
              $sy=[int][Math]::Round(31-(31-$dy)/1.25)
              if($sx -lt 0 -or $sx -ge 32 -or $sy -lt 0 -or $sy -ge 32){continue}
              $sc=$source.GetPixel($f*32+$sx,$sy)
              if($sc.A -eq 0){continue}
              $out.SetPixel($f*32+$dx,$dy,(SourceColor $sc $sy $masked))
            }
          }
          DrawHero $out $f $name $masked
        }
        $filename=if($variant -eq 'unmasked'){'Idle-unmasked.png'}else{"$name.png"}
        $out.Save((Join-Path $outputDir $filename),[Drawing.Imaging.ImageFormat]::Png)
        Write-Output "$filename $($out.Width)x$($out.Height)"
      }finally{$out.Dispose()}
    }
  }finally{$source.Dispose()}
}
