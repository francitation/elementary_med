const fs = require('fs');
const data = JSON.parse(fs.readFileSync('assets/content/clinical.json', 'utf8'));
const lines = fs.readFileSync('build_today/libro_medicina_original.txt', 'utf8').split(/\r?\n/);
const norm = s => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
const clinical = s => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9+\-<>]+/g, ' ').trim().replace(/\s+/g,' ');
const overlap = (a,b) => { const x=new Set(norm(a).split(' ')), y=new Set(norm(b).split(' ')); let n=0; for(const t of x)if(y.has(t))n++; return n/Math.max(x.size,y.size); };
const heading = lines.findIndex(x=>x.includes('III) GASTROENTEROLOGÍA PRUEBAS'));
const answerStart = lines.findIndex(x=>x.trim()==='GASTROENTEROLOGÍA RESPUESTAS');
let exam=0, num=0, current=null; const originals={};
for(const raw of lines.slice(heading+1,answerStart)) {
 const s=raw.trim(); let m=s.match(/^Prueba\s*(\d+)/i); if(m){exam=+m[1];current=null;continue;}
 m=s.match(/^(\d+)\)\s*(.+)/); if(m){num=+m[1];current={prompt:m[2],options:[]};originals[`${exam}:${num}`]=current;continue;}
 m=s.match(/^([a-e])\)\s*(.+)/i); if(m&&current){current.options[m[1].toLowerCase().charCodeAt(0)-97]=m[2];continue;}
 if(s&&current){if(current.options.length)current.options[current.options.length-1]+=' '+s;else current.prompt+=' '+s;}
}
const keys={}; exam=0; let prior=null;
for(const raw of lines.slice(answerStart+1)) { const s=raw.trim(); if(/^IV\)/.test(s))break;let m=s.match(/^Prueba\s*(\d+)/i);if(m){exam=+m[1];keys[exam]={};prior=null;continue;}if(/^\d+$/.test(s)){prior=+s;continue;}if(/^[A-E]$/i.test(s)&&prior!==null&&exam){keys[exam][prior]=s.toUpperCase();prior=null;} }
const rows=[];
for(const q of data.templates){const refs=(q.sourceMetadata?.allReferences||[]).filter(r=>/GASTROENTEROLOG[IÍ]A\s*,?\s*prueba\s*\d+\s*,?\s*pregunta\s*\d+/i.test(r.rawReference||''));const seen=new Set();for(const r of refs){const m=r.rawReference.match(/prueba\s*(\d+)\s*,?\s*pregunta\s*(\d+)/i);const e=+m[1],n=+m[2], id=`${e}:${n}`;if(seen.has(id))continue;seen.add(id);const o=originals[id],k=keys[e]?.[n];if(!o||!k){rows.push({code:q.sourceMetadata?.shortCode,id,reason:'original o pauta ausente'});continue;}const text=o.options[k.charCodeAt(0)-65];const candidates=q.options.map((s,i)=>({i,score:overlap(s,text)})).sort((a,b)=>b.score-a.score);const exact=q.options.find(s=>clinical(s)===clinical(text));rows.push({code:q.sourceMetadata?.shortCode,id,status:q.status,promptScore:overlap(q.prompt,o.prompt),promptOriginal:o.prompt,prompt:q.prompt,optionsOriginal:o.options,options:q.options,optionsCount:o.options.length,letter:k,originalAnswer:text,answer:q.answer,matchingOption:exact??q.options[candidates[0].i],optionScore:exact?1:candidates[0].score,secondScore:exact?0:candidates[1]?.score,match:clinical(q.answer)===clinical(exact??q.options[candidates[0].i])});}}
fs.writeFileSync('build_today/auditoria_gastro.json', JSON.stringify({keys,rows},null,2)+'\n');
console.log('Preguntas originales:',Object.keys(originals).length,'referencias en app:',rows.length,'claves:',Object.values(keys).reduce((n,x)=>n+Object.keys(x).length,0));
console.log('Comparación segura:',rows.filter(r=>r.promptScore>=0.75&&r.optionScore>=0.85&&r.optionScore-r.secondScore>=0.12).length,'diferencias:',rows.filter(r=>r.promptScore>=0.75&&r.optionScore>=0.85&&r.optionScore-r.secondScore>=0.12&&!r.match).length);
console.log('Requieren revisión:',rows.filter(r=>!(r.promptScore>=0.75&&r.optionScore>=0.85&&r.optionScore-r.secondScore>=0.12)).length);
