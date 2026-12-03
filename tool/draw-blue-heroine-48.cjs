// Hand-authored pixel geometry in JavaScript, not a resized generated image.
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const out = path.resolve(__dirname, '../art/sprite-proposals/20261015/blue-heroine-native48');
fs.mkdirSync(out, { recursive: true });
const palette = { outline:'#101528', shadow:'#1b2858', blue:'#30458d', light:'#405ca9', white:'#faf5e8', skin:'#fff0cb', blush:'#efb69b', trim:'#ddd0aa', black:'#17151a', gold:'#edb72e', goldLight:'#ffe17a' };
const pixels = Array.from({length:48},()=>Array(48).fill(null));
// The reference uses broad two-pixel clusters. All coordinates are integral.
function block(x,y,w,h,c){for(let j=2+y*2;j<2+(y+h)*2;j++)for(let i=6+x*2;i<6+(x+w)*2;i++){if(i<0||i>=48||j<0||j>=48)throw Error('Out of bounds');pixels[j][i]=c;}}
function shape(points,c){for(let y=0;y<22;y++)for(let x=0;x<18;x++){let inside=false;for(let i=0,j=points.length-1;i<points.length;j=i++){const a=points[i],b=points[j];if((a[1]>y+.5)!=(b[1]>y+.5)&&x+.5<(b[0]-a[0])*(y+.5-a[1])/(b[1]-a[1])+a[0])inside=!inside;}if(inside)block(x,y,1,1,c);}}
// Outer silhouette: hood, flowing cloak and the small forward hem.
shape([[7,0],[14,0],[14,1],[15,1],[15,2],[16,2],[16,3],[17,3],[17,6],[16,6],[16,15],[17,15],[17,19],[18,19],[18,22],[16,22],[16,20],[15,20],[15,18],[14,18],[14,13],[11,13],[11,18],[10,18],[10,19],[9,19],[9,20],[7,20],[7,22],[1,22],[1,21],[0,21],[0,20],[1,20],[1,19],[2,19],[2,18],[3,18],[3,15],[4,15],[4,11],[3,11],[3,8],[2,8],[2,5],[3,5],[3,3],[4,3],[4,2],[5,2],[5,1],[7,1]],'outline');
// Hood highlight and shaded side.
shape([[7,1],[14,1],[14,2],[15,2],[15,3],[16,3],[16,6],[15,6],[15,5],[14,5],[14,4],[10,4],[10,5],[9,5],[9,6],[8,6],[8,7],[6,7],[6,8],[4,8],[4,6],[3,6],[3,5],[4,5],[4,3],[5,3],[5,2],[7,2]],'blue');
block(10,3,4,1,'light');block(3,6,2,2,'shadow');block(3,8,4,5,'shadow');
// Black inner garment and clasp, no added weapons or accessories.
block(8,11,7,2,'black');block(11,13,3,5,'black');block(11,12,1,1,'gold');
// Blue cloth descending and trailing left.
shape([[5,11],[7,11],[7,14],[9,14],[9,16],[10,16],[10,18],[9,18],[9,19],[7,19],[7,20],[1,20],[1,19],[3,19],[3,18],[4,18],[4,15],[5,15]],'blue');
block(1,20,6,1,'light');block(3,18,4,1,'shadow');block(7,19,2,1,'light');
block(8,14,1,2,'light');block(9,14,1,4,'shadow');block(10,14,1,4,'blue');
shape([[14,11],[15,11],[15,15],[16,15],[16,17],[17,17],[17,20],[16,20],[16,19],[15,19],[15,18],[14,18]],'shadow');
block(14,14,1,4,'blue');block(15,17,1,2,'light');block(16,19,1,2,'light');
// Pale hair framing the face, unchanged from the approved blue design.
shape([[10,4],[14,4],[14,5],[15,5],[15,6],[16,6],[16,15],[15,15],[15,11],[9,11],[9,10],[8,10],[8,15],[7,15],[7,8],[8,8],[8,6],[9,6],[9,5],[10,5]],'white');
block(8,8,7,3,'skin');block(10,7,5,1,'skin');block(11,6,3,1,'blush');block(10,7,1,1,'blush');block(8,8,2,1,'blush');block(8,9,1,1,'blush');
block(7,7,1,1,'trim');block(14,7,1,1,'trim');block(15,6,1,1,'trim');
// Both eyes share the exact same y and height, high below the hood.
block(11,7,1,2,'black');block(14,7,1,2,'black');
// Existing small golden tie behind the head.
block(1,9,1,1,'goldLight');block(1,10,2,1,'gold');block(0,9,1,2,'black');
function crc(b){let n=0xffffffff;for(const v of b){n^=v;for(let k=0;k<8;k++)n=(n>>>1)^((n&1)?0xedb88320:0);}return(n^0xffffffff)>>>0;}
function chunk(t,d){const type=Buffer.from(t),size=Buffer.alloc(4),sum=Buffer.alloc(4);size.writeUInt32BE(d.length);sum.writeUInt32BE(crc(Buffer.concat([type,d])));return Buffer.concat([size,type,d,sum]);}
function png(scale){const w=48*scale,h=w,header=Buffer.alloc(13),raw=Buffer.alloc((w*4+1)*h);header.writeUInt32BE(w);header.writeUInt32BE(h,4);header[8]=8;header[9]=6;for(let y=0;y<h;y++)for(let x=0;x<w;x++){const color=pixels[Math.floor(y/scale)][Math.floor(x/scale)];if(!color)continue;const n=parseInt(palette[color].slice(1),16),o=y*(w*4+1)+1+x*4;raw[o]=n>>16;raw[o+1]=(n>>8)&255;raw[o+2]=n&255;raw[o+3]=255;}return Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',header),chunk('IDAT',zlib.deflateSync(raw)),chunk('IEND',Buffer.alloc(0))]);}
fs.writeFileSync(path.join(out,'heroine-blue-48.png'),png(1));
fs.writeFileSync(path.join(out,'heroine-blue-preview-480.png'),png(10));
fs.writeFileSync(path.join(out,'heroine-blue-pixels.json'),JSON.stringify({width:48,height:48,palette,pixels},null,2));
for(let y=16;y<20;y++)if(pixels[y][28]!=='black'||pixels[y][34]!=='black')throw Error('Eyes misaligned');
console.log('Created transparent 48x48 PNG and exact 10x preview. Eye alignment verified. '+out);
