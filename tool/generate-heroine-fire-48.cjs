// Native 48x48 pixel drawing. No source-image resizing or external packages.
const fs = require('node:fs');
const path = require('node:path');
const zlib = require('node:zlib');
const out = path.resolve(__dirname, '../art/sprite-proposals/20261015/heroine-fire-48');
fs.mkdirSync(out, { recursive: true });
const P = {o:'#201725',h:'#42232a',b:'#713b32',c:'#a7553c',d:'#cb7047',l:'#f5cfaa',s:'#d79c83',w:'#ffead0',e:'#211b25',n:'#151b39',a:'#24356d',u:'#334f99',v:'#4967b0',g:'#4e6629',i:'#89a438',y:'#edbd26',f:'#fff1bc',k:'#343443',t:'#787d91'};
function canvas(w,h){return {w,h,data:Buffer.alloc(w*h*4)};}
let img;
function dot(x,y,c){if(x<0||y<0||x>=img.w||y>=img.h)return;const k=(y*img.w+x)*4;const n=parseInt((P[c]||c).slice(1),16);img.data[k]=n>>16;img.data[k+1]=(n>>8)&255;img.data[k+2]=n&255;img.data[k+3]=255;}
function rect(x,y,w,h,c){for(let j=y;j<y+h;j++)for(let i=x;i<x+w;i++)dot(i,j,c);}
function poly(points,c){const ys=points.map(p=>p[1]);for(let y=Math.min(...ys);y<=Math.max(...ys);y++)for(let x=0;x<48;x++){let inside=false;for(let i=0,j=points.length-1;i<points.length;j=i++){const a=points[i],b=points[j];if((a[1]>y+.5)!=(b[1]>y+.5)&&x+.5<(b[0]-a[0])*(y+.5-a[1])/(b[1]-a[1])+a[0])inside=!inside;}if(inside)dot(x,y,c);}}
function draw(recoil,flash){img=canvas(48,48);
 // Fixed legs, boots, and ground line (y=45) throughout the cycle.
 rect(17,34,5,9,'o');rect(24,34,5,9,'o');rect(18,35,3,6,'h');rect(25,35,3,6,'b');
 rect(16,41,6,5,'o');rect(24,41,7,5,'o');rect(17,41,4,3,'b');rect(25,41,4,3,'b');rect(17,44,4,1,'c');rect(25,44,5,1,'c');
 // Coat silhouette, narrow waist, separated tails.
 poly([[16,23],[27,23],[29,29],[27,32],[29,37],[32,40],[26,41],[23,38],[23,33],[21,33],[20,39],[14,41],[10,39],[14,35],[16,30]],'o');
 poly([[17,23],[26,23],[27,29],[25,31],[27,37],[30,39],[26,39],[23,34],[22,29],[20,34],[18,39],[12,39],[16,34]],'a');
 poly([[17,24],[20,25],[19,31],[17,36],[14,38],[17,38],[21,31],[22,25]],'u');
 poly([[24,25],[26,26],[25,31],[27,36],[28,38],[26,37],[23,30]],'u');
 rect(20,30,6,2,'n');rect(22,30,2,1,'y');
 // Hair and head: original proportions retained across all frames.
 poly([[14,10],[25,10],[29,14],[28,21],[29,25],[26,27],[24,24],[16,24],[13,27],[10,25],[12,21],[10,18]],'o');
 poly([[14,11],[25,11],[27,15],[26,21],[27,25],[25,25],[23,21],[16,21],[14,25],[11,25],[14,20],[12,17]],'b');
 rect(17,14,9,8,'s');rect(18,14,8,7,'l');rect(19,15,7,5,'w');rect(20,21,4,3,'l');
 poly([[14,12],[25,12],[26,14],[23,14],[21,16],[18,17],[17,22],[15,24],[14,21],[15,16]],'h');
 poly([[15,13],[23,13],[20,15],[17,16],[16,21],[15,21]],'c');
 rect(20,17,1,2,'e');rect(24,17,1,2,'e');rect(19,19,1,1,'s');rect(25,19,1,1,'s');
 // Broad-brim herb hat, white flower, gold buckle.
 poly([[11,8],[15,6],[16,4],[21,2],[25,3],[28,7],[31,8],[33,10],[29,12],[21,12],[15,11],[10,12],[8,10]],'o');
 poly([[12,8],[16,7],[17,4],[21,3],[24,4],[27,8],[31,9],[29,11],[21,11],[16,10],[10,11],[10,9]],'b');
 poly([[17,5],[21,4],[24,5],[26,8],[21,8],[18,7]],'c');rect(19,4,3,1,'d');
 rect(16,8,11,2,'h');rect(16,8,2,2,'y');rect(18,10,10,1,'c');
 rect(12,7,2,3,'g');rect(10,8,2,1,'i');rect(13,6,1,2,'i');rect(12,9,2,2,'g');dot(14,8,'f');dot(13,9,'f');dot(15,9,'f');dot(14,10,'f');dot(14,9,'y');
 // Both arms meet at one grip. Recoil is local, never a full-sprite jump.
 const r=recoil;
 poly([[17,24],[20,24],[23,26],[29-r,24],[32-r,24],[32-r,27],[23,29],[18,27]],'n');
 poly([[17,24],[20,25],[23,27],[29-r,25],[31-r,25],[30-r,27],[23,28],[18,26]],'u');
 poly([[25,23],[28,23],[30-r,24],[33-r,23],[34-r,25],[31-r,27],[27,26]],'a');
 rect(29-r,24,4,2,'s');rect(30-r,23,3,2,'l');rect(32-r,22,2,3,'w');dot(31-r,25,'l');
 // Small pistol, with a slight muzzle lift at peak recoil.
 const gy=r===2?20:21;
 rect(33-r,gy,7,3,'o');rect(34-r,gy,6,2,'k');rect(34-r,gy,5,1,'t');rect(33-r,gy+2,2,3,'o');rect(33-r,gy+2,1,2,'k');
 if(flash){poly([[40-r,gy],[42-r,gy-2],[42-r,gy],[45-r,gy+1],[42-r,gy+2],[43-r,gy+4],[40-r,gy+2]],'y');rect(40-r,gy+1,3,1,'f');}
 return img;
}
function crc(b){let n=0xffffffff;for(const v of b){n^=v;for(let k=0;k<8;k++)n=(n>>>1)^((n&1)?0xedb88320:0);}return (n^0xffffffff)>>>0;}
function chunk(type,data){const t=Buffer.from(type),s=Buffer.alloc(4),c=Buffer.alloc(4);s.writeUInt32BE(data.length);c.writeUInt32BE(crc(Buffer.concat([t,data])));return Buffer.concat([s,t,data,c]);}
function png(a){const h=Buffer.alloc(13);h.writeUInt32BE(a.w);h.writeUInt32BE(a.h,4);h[8]=8;h[9]=6;const rows=[];for(let y=0;y<a.h;y++)rows.push(Buffer.from([0]),a.data.subarray(y*a.w*4,(y+1)*a.w*4));return Buffer.concat([Buffer.from('89504e470d0a1a0a','hex'),chunk('IHDR',h),chunk('IDAT',zlib.deflateSync(Buffer.concat(rows))),chunk('IEND',Buffer.alloc(0))]);}
function blit(dst,src,x,y,scale=1){for(let j=0;j<src.h;j++)for(let i=0;i<src.w;i++)for(let dy=0;dy<scale;dy++)for(let dx=0;dx<scale;dx++)src.data.copy(dst.data,((y+j*scale+dy)*dst.w+x+i*scale+dx)*4,(j*src.w+i)*4,(j*src.w+i)*4+4);}
const poses=[[0,false,220],[0,false,100],[1,true,60],[2,false,80],[1,false,90],[1,false,90],[0,false,110],[0,false,250]];
const frames=poses.map(([r,f])=>draw(r,f));
const atlas=canvas(384,48),preview=canvas(768,384);
frames.forEach((f,i)=>{blit(atlas,f,i*48,0);blit(preview,f,(i%4)*192,Math.floor(i/4)*192,4);fs.writeFileSync(path.join(out,`frame-${i}.png`),png(f));});
fs.writeFileSync(path.join(out,'heroine-fire-atlas.png'),png(atlas));fs.writeFileSync(path.join(out,'heroine-fire-preview.png'),png(preview));
fs.writeFileSync(path.join(out,'heroine-fire-atlas.json'),JSON.stringify({image:'heroine-fire-atlas.png',frameWidth:48,frameHeight:48,groundY:45,loop:true,frames:poses.map((p,i)=>({x:i*48,y:0,w:48,h:48,durationMs:p[2]}))},null,2));
const html=`<!doctype html><meta charset="utf-8"><title>Heroína · disparo 48×48</title><style>body{background:#202638;color:#fff;font:16px system-ui;text-align:center}canvas{image-rendering:pixelated;width:384px;height:384px;max-width:90vw}img{image-rendering:pixelated;max-width:100%}</style><h1>Disparo · 8 cuadros de 48 × 48</h1><canvas width="48" height="48"></canvas><p>Dos manos · pies fijos · retroceso y recuperación</p><button onclick="paused=!paused">Pausar / Reanudar</button><p><img src="heroine-fire-preview.png"></p><script>const im=new Image();im.src='heroine-fire-atlas.png';const ctx=document.querySelector('canvas').getContext('2d');let i=0,paused=false;const times=${JSON.stringify(poses.map(p=>p[2]))};function tick(){ctx.clearRect(0,0,48,48);ctx.drawImage(im,i*48,0,48,48,0,0,48,48);const wait=times[i];if(!paused)i=(i+1)%8;setTimeout(tick,wait)}im.onload=tick;</script>`;
fs.writeFileSync(path.join(out,'preview.html'),html);
for(const f of frames){if(f.w!==48||f.h!==48)throw Error('Wrong dimensions');for(let y=40;y<48;y++)if(!f.data.subarray(y*192,(y+1)*192).equals(frames[0].data.subarray(y*192,(y+1)*192)))throw Error('Ground drift');}
console.log(`Created 8 native 48x48 frames, 384x48 atlas, JSON and animated preview in ${out}. Fixed feet verified.`);
