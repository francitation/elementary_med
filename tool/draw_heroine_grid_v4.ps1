Add-Type -AssemblyName System.Drawing
$outDir = Join-Path $PSScriptRoot '..\art\sprite-proposals\20261015'
$palette = [System.Collections.Generic.Dictionary[string,string]]::new([System.StringComparer]::Ordinal)
foreach ($entry in @('K:#201B27','h:#49302C','b:#79503A','t:#A7734B',
    'y:#D8A746','g:#385538','G:#88A94E','W:#F4E6BD',
    's:#D9A77D','S:#F7DDB4','r:#98524A',
    'n:#202C50','B:#354F86','L:#6479AB',
    'M:#26323D','m:#4E747C','c:#8EADB0')) {
    $parts=$entry.Split(':');$palette.Add($parts[0],$parts[1])
}
$sprite = [System.Drawing.Bitmap]::new(32, 32, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
function Put-Row([int]$x, [int]$y, [string]$pixels) {
    for ($i=0; $i -lt $pixels.Length; $i++) {
        $key = [string]$pixels[$i]
        if ($key -eq '.') { continue }
        if (-not $palette.ContainsKey($key)) { throw "Unknown palette key $key" }
        $sprite.SetPixel($x+$i, $y, [System.Drawing.ColorTranslator]::FromHtml($palette[$key]))
    }
}
# A native 32x32 grid: silhouette occupies rows 4..27 (24 pixels).
# Hat and its small herb cluster.
Put-Row 11 4 'KKKKKK'
Put-Row 10 5 'KbbtbbK'
Put-Row  8 6 'g.KbbtbbbK'
Put-Row  7 7 'gGgKbbbbbK'
Put-Row  7 8 'GWGyyyyyyyyK'
Put-Row  5 9 'KKbbbbbbbbbbbbKK'
Put-Row  6 10 'KbbbhhhhhhhhKK'
# Shoulder-length brown hair and simple pale face with two one-pixel eyes.
Put-Row  8 11 'KhhSSSSShK'
Put-Row  8 12 'KhhsKssKsK'
Put-Row  8 13 'KhhsSSSSsK'
Put-Row  8 14 'KhhhsSsrK'
Put-Row  8 15 'KhhhhssK'
Put-Row  7 16 'KhhhKBBBLBK'
Put-Row  7 17 'KhhKBBLBBBK'
Put-Row  8 18 'KhhKnBBBKn'
Put-Row  8 19 'KhK.nBBn'
Put-Row  9 20 'K..nBBn'
# Fitted blue clothing, separated legs, flat-soled boots.
Put-Row 11 21 'nBBBBn'
Put-Row 10 22 'KnBBBBnK'
Put-Row 11 23 'KnB.nBK'
Put-Row 11 24 'KnB.nBK'
Put-Row 11 25 'Kbb.bbK'
Put-Row 10 26 'KbtK.KbtK'
Put-Row 10 27 'KKKK.KKKKK'
# Arms and a compact block-shaped pistol; no firing effects.
Put-Row 16 17 'LBBSSM'
Put-Row 17 18 'nBSSMM'
Put-Row 25 15 'M'
Put-Row 21 16 'MmmmcMM'
Put-Row 21 17 'McmcmM'
Put-Row 21 18 'MM'
Put-Row 21 19 'M'
$spritePath = Join-Path $outDir 'heroine-grid-v4-32x32.png'
$sprite.Save($spritePath, [System.Drawing.Imaging.ImageFormat]::Png)
# Exact nearest-neighbor preview: each source pixel becomes a 16x16 square.
$preview = [System.Drawing.Bitmap]::new(512,512)
$canvas = [System.Drawing.Graphics]::FromImage($preview)
$canvas.Clear([System.Drawing.ColorTranslator]::FromHtml('#D7D8D4'))
for($yy=0;$yy -lt 32;$yy++) {
    for($xx=0;$xx -lt 32;$xx++) {
        $color=$sprite.GetPixel($xx,$yy)
        if($color.A -eq 0){continue}
        $brush=[System.Drawing.SolidBrush]::new($color)
        $canvas.FillRectangle($brush,$xx*16,$yy*16,16,16)
        $brush.Dispose()
    }
}
$previewPath = Join-Path $outDir 'heroine-grid-v4-preview.png'
$preview.Save($previewPath,[System.Drawing.Imaging.ImageFormat]::Png)
$canvas.Dispose();$preview.Dispose();$sprite.Dispose()
Write-Output $spritePath
Write-Output $previewPath
