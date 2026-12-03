const fs = require('node:fs');
const path = require('node:path');
const sharp = require('sharp');
const {PNG} = require('pngjs');
const root = path.resolve(__dirname, '..');
const out = path.join(root, 'art/sprite-proposals/20261015/hero-aim-idle');
fs.mkdirSync(out, {recursive:true});
const source = PNG.sync.read(fs.readFileSync(path.join(root,'assets/story/story-hero-actions-v1.png')));
function frame(n) {
  const p = new PNG({width:64,height:64});
  for(let y=0;y<64;y++) source.data.copy(p.data,y*256,((Math.floor(n/8)*64+y)*source.width+n%8*64)*4,((Math.floor(n/8)*64+y)*source.width+n%8*64+64)*4);
  return p;
}
async function main() {
  for(const n of [0,1,2,3,4,5,6,7,11,16]) {
    const p=frame(n);
    await sharp(PNG.sync.write(p)).resize(512,512,{kernel:'nearest'}).png().toFile(path.join(out,`source-${n}.png`));
  }
  const aim=frame(11), frames=[], offsets=[0,0,1,1,1,1,0,0];
  const atlas=new PNG({width:512,height:64});
  for(let f=0;f<8;f++) {
    const idle=frame(f), p=new PNG({width:64,height:64});
    aim.data.copy(p.data);
    // Retain the original knees/coat/boots below the waist. The old lowered
    // pistol lies to the right of this region and is deliberately excluded.
    for(let y=42;y<64;y++)for(let x=0;x<28;x++) {
      const k=(y*64+x)*4;idle.data.copy(p.data,k,k,k+4);
    }
    // Upper body translates as ONE rigid pixel layer: gun angle never changes.
    p.data.fill(0,0,42*256);
    for(let y=0;y<42;y++)for(let x=0;x<64;x++) {
      const k=(y*64+x)*4;
      if(aim.data[k+3]) aim.data.copy(p.data,((y+offsets[f])*64+x)*4,k,k+4);
    }
    // Keep all pixels of the feet exactly fixed, including transparent padding.
    aim.data.copy(p.data,58*256,58*256);
    for(let y=0;y<64;y++)p.data.copy(atlas.data,(y*512+f*64)*4,y*256,(y+1)*256);
    frames.push(p);
    fs.writeFileSync(path.join(out,`idle-${f}.png`),PNG.sync.write(p));
  }
  fs.writeFileSync(path.join(out,'hero-aim-idle-atlas.png'),PNG.sync.write(atlas));
  const pages=[];
  for(const p of frames) pages.push(await sharp(PNG.sync.write(p)).resize(384,384,{kernel:'nearest'}).raw().toBuffer());
  await sharp(Buffer.concat(pages),{raw:{width:384,height:384*8,channels:4,pageHeight:384}})
    .gif({loop:0,delay:Array(8).fill(120),effort:7,dither:0,keepDuplicateFrames:true}).toFile(path.join(out,'hero-aim-idle.gif'));
  await sharp(PNG.sync.write(atlas)).resize(2048,256,{kernel:'nearest'}).png().toFile(path.join(out,'hero-aim-idle-preview.png'));
  for(const p of frames)if(!p.data.subarray(58*256).equals(aim.data.subarray(58*256)))throw Error('Foot drift');
  const meta=await sharp(path.join(out,'hero-aim-idle.gif'),{animated:true}).metadata();
  if(meta.pages!==8 || meta.delay.reduce((a,b)=>a+b,0)!==960)throw Error('Incorrect GIF timing');
  fs.writeFileSync(path.join(out,'manifest.json'),JSON.stringify({source:'assets/story/story-hero-actions-v1.png',aimFrame:11,frames:8,frameWidth:64,frameHeight:64,delayMs:120,bodyOffsetY:offsets,feetFixedFromY:58},null,2));
  console.log('PASS: eight GIF frames, native 64x64 cells, fixed feet. Preview only; game assets unchanged.');
}
main().catch(e=>{console.error(e);process.exitCode=1});
