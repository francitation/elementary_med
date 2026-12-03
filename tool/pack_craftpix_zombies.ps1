$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path -Parent $PSScriptRoot
$atlas = [System.Drawing.Bitmap]::new(96,96)
try {
  for ($v=1; $v -le 4; $v++) {
    $name = if ($v -eq 2) {'Walk-stationary.png'} else {'Walk.png'}
    $src = [System.Drawing.Bitmap]::new((Join-Path $root "art/sprite-proposals/20261014/craftpix-zombie-$v-green/$name"))
    try {
      if ($src.Width -ne 128 -or $src.Height -ne 32) {throw 'Unexpected source size'}
      $minX=32; $maxX=0; $minY=32; $maxY=0; $count=0
      for ($f=0; $f -lt 4; $f++) {for ($y=0; $y -lt 32; $y++) {for ($x=0; $x -lt 32; $x++) {
        if ($src.GetPixel($f*32+$x,$y).A -gt 0) {
          $minX=[Math]::Min($minX,$x); $maxX=[Math]::Max($maxX,$x)
          $minY=[Math]::Min($minY,$y); $maxY=[Math]::Max($maxY,$y); $count++
        }
      }}}
      if (($maxX-$minX+1) -gt 24 -or ($maxY-$minY+1) -gt 24) {throw 'Sprite would clip'}
      # One shared offset per variant, never recenter each frame independently.
      $offsetX=[int][Math]::Floor((24-($maxX-$minX+1))/2)
      $written=0
      for ($f=0; $f -lt 4; $f++) {for ($y=$minY; $y -le $maxY; $y++) {for ($x=$minX; $x -le $maxX; $x++) {
        $p=$src.GetPixel($f*32+$x,$y)
        if ($p.A -eq 0) {continue}
        # Sources face right; enemies approach the heroine toward the left.
        $tx=$f*24+$offsetX+($maxX-$x); $ty=($v-1)*24+23-($maxY-$y)
        $atlas.SetPixel($tx,$ty,$p); $written++
      }}}
      if ($written -ne $count) {throw 'Lost pixels'}
      Write-Output "Variant $v : $written pixels preserved; source $name; four frames facing left"
    } finally {$src.Dispose()}
  }
  $atlas.Save((Join-Path $root 'assets/story/story-zombies-craftpix-green-v1.png'),[System.Drawing.Imaging.ImageFormat]::Png)
} finally {$atlas.Dispose()}
