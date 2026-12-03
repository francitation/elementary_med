$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
public static class HeroineMiniature {
    public static Rectangle Bounds(Bitmap b) {
        int x0=b.Width,y0=b.Height,x1=-1,y1=-1;
        for(int y=0;y<b.Height;y++)for(int x=0;x<b.Width;x++) {
            if(b.GetPixel(x,y).A<128)continue;
            x0=Math.Min(x0,x);y0=Math.Min(y0,y);x1=Math.Max(x1,x);y1=Math.Max(y1,y);
        }
        return Rectangle.FromLTRB(x0,y0,x1+1,y1+1);
    }
    public static Bitmap Resize(Bitmap b,Rectangle crop,int height,int canvas) {
        int width=(int)Math.Round(crop.Width*(double)height/crop.Height);
        Bitmap result=new Bitmap(canvas,canvas,PixelFormat.Format32bppArgb);
        int ox=(canvas-width)/2,oy=canvas-height-2;
        for(int y=0;y<height;y++)for(int x=0;x<width;x++) {
            Color c=b.GetPixel(crop.X+Math.Min(crop.Width-1,(int)((x+.5)*crop.Width/width)),crop.Y+Math.Min(crop.Height-1,(int)((y+.5)*crop.Height/height)));
            if(c.A>=128)result.SetPixel(ox+x,oy+y,Color.FromArgb(255,c.R,c.G,c.B));
        }
        return result;
    }
}
'@
$outDir=Join-Path $PSScriptRoot '..\art\sprite-proposals\20261015'
$source=[System.Drawing.Bitmap]::new((Join-Path $outDir 'heroine-base-concept-v5.png'))
$bounds=[HeroineMiniature]::Bounds($source)
$large=[HeroineMiniature]::Resize($source,$bounds,48,64)
$small=[HeroineMiniature]::Resize($source,$bounds,32,48)
$large.Save((Join-Path $outDir 'heroine-v5-height48.png'),[System.Drawing.Imaging.ImageFormat]::Png)
$small.Save((Join-Path $outDir 'heroine-v5-height32.png'),[System.Drawing.Imaging.ImageFormat]::Png)
$sheet=[System.Drawing.Bitmap]::new(820,490)
$g=[System.Drawing.Graphics]::FromImage($sheet)
$g.Clear([System.Drawing.ColorTranslator]::FromHtml('#D9DCD9'))
$font=[System.Drawing.Font]::new('Segoe UI',16)
$ink=[System.Drawing.SolidBrush]::new([System.Drawing.ColorTranslator]::FromHtml('#27313B'))
$g.DrawString('48 px de alto',$font,$ink,100,20)
$g.DrawString('32 px de alto',$font,$ink,510,20)
function Show-Pixels($bitmap,[int]$left,[int]$scale) {
    $bb=[HeroineMiniature]::Bounds($bitmap)
    $offset=$left+[int]((390-$bb.Width*$scale)/2)
    for($y=0;$y -lt $bb.Height;$y++) {for($x=0;$x -lt $bb.Width;$x++) {
        $c=$bitmap.GetPixel($bb.X+$x,$bb.Y+$y)
        if($c.A -eq 0){continue}
        $brush=[System.Drawing.SolidBrush]::new($c)
        $g.FillRectangle($brush,$offset+$x*$scale,70+$y*$scale,$scale,$scale)
        $brush.Dispose()
    }}
}
Show-Pixels $large 10 8
Show-Pixels $small 420 12
$sheet.Save((Join-Path $outDir 'heroine-v5-size-comparison.png'),[System.Drawing.Imaging.ImageFormat]::Png)
Write-Output "Source bounds: $bounds. Exported 48px and 32px tall transparent sprites."
$font.Dispose();$ink.Dispose();$g.Dispose();$sheet.Dispose();$large.Dispose();$small.Dispose();$source.Dispose()
