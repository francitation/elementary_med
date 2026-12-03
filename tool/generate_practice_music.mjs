import fs from 'node:fs';
import {execFileSync} from 'node:child_process';

const rate = 22050;
const tau = Math.PI * 2;
const folder = 'build_today/audio';
fs.mkdirSync(folder, {recursive: true});
const encoder = process.argv[2];
const tracks = [
  ['practice_avenida', 110, 136, 0, 0],
  ['practice_neon', 124, 80, 2, 1],
  ['practice_costa', 114, 80, 5, 2],
  ['practice_paseo', 104, 72, -2, 3],
  ['practice_luces', 118, 88, 3, 4],
  ['practice_horizonte', 112, 88, 7, 5],
];
const harmony = [
  [[48,55,59,62,64],[45,52,55,59,60],[41,48,52,55,57],[43,50,53,57,59]],
  [[41,48,52,55,57],[43,50,53,57,59],[40,47,50,55,59],[45,52,55,59,60]],
  [[50,57,60,64,65],[43,50,53,57,59],[48,55,59,62,64],[45,52,55,59,60]],
];
for (const [name,bpm,bars,transpose,variation] of tracks) {
  const beat = 60/bpm;
  const frames = Math.round(bars*4*beat*rate);
  const mix = new Float32Array(frames);
  let seed = 13+variation;
  const noise = () => {
    seed = (Math.imul(seed,1664525)+1013904223)>>>0;
    return seed / 2147483648 - 1;
  };
  function add(at,duration,render) {
    const start = Math.round(at*rate);
    for(let i=0;i<duration*rate;i++) mix[(start+i)%frames] += render(i/rate);
  }
  function note(at,duration,pitch,volume,decay,brightness) {
    const freq = tau*440*2**((pitch+transpose-69)/12);
    add(at,duration,t=>{
      const phase = freq*t;
      const envelope = Math.min(t/.025,1)*Math.min((duration-t)/.06,1)*Math.exp(-t*decay);
      return volume*envelope*(Math.sin(phase)+brightness*Math.sin(phase*2)+brightness*.25*Math.sin(phase*3));
    });
  }
  for(let bar=0;bar<bars;bar++) {
    const section = Math.floor(bar/8);
    const mode = [0,1,2,3,1,4,2,0,3,1,4,2,3,0,2,1,0][section%17];
    const chord = harmony[(mode+variation)%3][bar%4];
    const start = bar*4;
    const quiet = mode===3;
    const bass = mode===2?[0,.5,1.75,2.5,3.5]:[0,.75,1.5,2.5,3.25];
    for(const [i,at] of bass.entries())
      note((start+at)*beat,beat*.43,chord[0]+[0,0,12,7,12][i],quiet?.09:.14,4,.43);
    for(const at of (mode===4?[0,2.5]:[.5,1.5,2.75,3.5]))
      for(const pitch of chord.slice(1))
        note((start+at)*beat,quiet?.45:.29,pitch+12,.039,quiet?2.6:4.7,quiet?.11:.26);
    // Use pitches from the backing chord. The older high phrase moved those
    // pitches up a fifth independently, putting some notes outside the chord.
    const hooks = [
      [[.5,.33,2],[1.25,.45,3],[2,.65,2],[3.5,.30,1]],
      [[.75,.32,1],[1.5,.35,2],[2.5,.75,4]],
      [[0,.68,3],[1.5,.31,2],[2.25,.34,1],[3,.62,0]],
      [[.5,.40,4],[1.75,.58,3],[3,.63,0]],
    ];
    const hook = hooks[(bar+variation+mode)%hooks.length];
    for (const [i,[at,length,degree]] of hook.entries()) {
      if (quiet && (bar%2!==0 || i>1)) continue;
      if (mode===4 && i===1) continue;
      const pitch = chord[degree] + (degree===0 ? 24 : 12);
      note((start+at)*beat,beat*length,pitch,quiet?.026:.053,3.2,
        variation===1?.23:.13);
    }
    for(let b=0;b<4;b++) {
      if(b%2===0) add((start+b)*beat,.17,t=>.17*Math.sin(tau*(49*t+1.8*(1-Math.exp(-t*44))))*Math.exp(-t*28));
      if(b%2&&!quiet) add((start+b)*beat,.13,t=>.105*(noise()*.8+.2*Math.sin(tau*175*t))*Math.exp(-t*40));
      for(const off of (quiet?[.5]:[0,.5])) add((start+b+off)*beat,.05,t=>.034*noise()*Math.exp(-t*76));
    }
  }
  const pcm=Buffer.alloc(frames*2);
  for(let i=0;i<frames;i++) pcm.writeInt16LE(Math.round(Math.tanh(mix[i])*32767),2*i);
  const target=folder+'/'+name+'.ogg';
  execFileSync(encoder,['-hide_banner','-loglevel','error','-y','-f','s16le','-ar',String(rate),'-ac','1','-i','pipe:0','-c:a','libvorbis','-q:a','4',target],{input:pcm});
  console.log(name, (frames/rate).toFixed(1)+' s', fs.statSync(target).size+' bytes');
}
