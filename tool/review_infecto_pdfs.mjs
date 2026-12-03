import fs from 'node:fs';
const root='build_today/infecto_pdf';
const bank=JSON.parse(fs.readFileSync('assets/content/clinical.json','utf8'));
const norm=s=>s.normalize('NFKD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim().replace(/\s+/g,' ');
const clean=s=>s.replace(/[\f\r]/g,' ').replace(/\s+/g,' ').trim();
const signature=(p,o)=>norm(p)+'|'+o.map(norm).sort().join('|');
const known=new Map();
for(const q of bank.templates){let k=signature(q.prompt,q.options);if(!known.has(k))known.set(k,[]);known.get(k).push(q);}
const parsed=[], issues=[], duplicates=[], conflicts=[];
for(const file of fs.readdirSync(root).filter(f=>/^\d+\.txt$/.test(f)).sort((a,b)=>parseInt(a)-parseInt(b))){
 const exam=parseInt(file);const data=fs.readFileSync(`${root}/${file}`,'utf8');const split=data.search(/^Respuestas:\s*$/m);if(split<0){issues.push({exam,reason:'pauta ausente'});continue;}
 const body=data.slice(0,split),key=data.slice(split);const answers=new Map();
 for(const m of key.matchAll(/^(\d+)\)?\s+(?:\(?([A-E])\)?\s*)?(Anulada)?\s*$/gmi)){const num=+m[1];if(answers.has(num))issues.push({exam,num,reason:'clave repetida'});answers.set(num,m[3]?'anulada':m[2]?.toUpperCase());}
 const markers=[...body.matchAll(/^(\d+)\)\s*/gm)];
 for(let i=0;i<markers.length;i++){
  const m=markers[i],num=+m[1],chunk=body.slice(m.index+m[0].length,markers[i+1]?.index??body.length);const opts=[...chunk.matchAll(/^([a-e])\)\s*/gmi)];
  let prompt=clean(chunk.slice(0,opts[0]?.index??0)),options=opts.map((v,j)=>clean(chunk.slice(v.index+v[0].length,opts[j+1]?.index??chunk.length)));
  const letter=answers.get(num),page=body.slice(0,m.index).split('\f').length;
  let reason=!letter?'pauta ausente':letter==='anulada'?'anulada en pauta':opts.map(o=>o[1].toLowerCase()).join('')!=='abcde'?'alternativas incompletas o formato irregular':!prompt||options.some(o=>!o)?'enunciado o alternativa vacío':/(?:imagen|figura|tabla|radiograf[ií]a|fotograf[ií]a|gr[aá]fic[oa])\s+(?:adjunt[ao]|siguiente|que se (?:muestra|observa)|a continuaci[oó]n)/i.test(prompt)?'posible recurso visual faltante':null;
  const q={exam,num,page,prompt,options,letter,answer:letter&&letter!=='anulada'?options[letter.charCodeAt(0)-65]:null};
  if(reason){issues.push({exam,num,page,reason,prompt:prompt.slice(0,100)});continue;}
  const sig=signature(prompt,options), matches=known.get(sig)??[];
  if(matches.length){let differing=matches.filter(a=>norm(a.answer)!==norm(q.answer));const row={exam,num,page,signature:sig,against:matches.map(a=>a.sourceMetadata?.shortCode??`${a.exam}/${a.num}`),answer:q.answer};if(differing.length)conflicts.push(row);else duplicates.push(row);matches.push(q);known.set(sig,matches);continue;}
  known.set(sig,[q]);parsed.push(q);
 }
 if(markers.length!==answers.size)issues.push({exam,reason:`preguntas ${markers.length}, claves ${answers.size}`});
}
const report={parsed,issues,duplicates,conflicts};fs.writeFileSync(`${root}/review.json`,JSON.stringify(report,null,2));console.log(JSON.stringify({new:parsed.length,issues,duplicates:duplicates.length,conflicts},null,2));
