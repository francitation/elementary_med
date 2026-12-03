import fs from 'node:fs';
const path='assets/content/clinical.json',bank=JSON.parse(fs.readFileSync(path,'utf8'));
const cleaned=[];
for(const q of bank.templates.filter(x=>x.version?.includes('bancos-pendientes')&&x.status==='personal_use')){
 let text=q.prompt;
 text=text.replace(/^Pregunta\s+\d+\s+(?:Incorrecta|Correcta)\s+Puntúa\s+\d+\s+sobre\s+\d+\s+/i,'');
 text=text.replace(/^\d+\s+segundos\s+/i,'').replace(/^pregunta\s*\d+\s*:\s*/i,'');
 const code=q.sourceMetadata?.shortCode;
 for(const [c,prefix] of Object.entries({'CL-4543':'U j d 20 ñ ','CL-4818':'U i t d 30 ñ ','CL-5991':'Anticuerpos ASO, proteinuria cuantitativa y decidir conducta según hallazgos '}))if(code===c&&text.startsWith(prefix))text=text.slice(prefix.length);
 if(text!==q.prompt){q.prompt=text;q.sourceMetadata.extractionCorrections??=[];q.sourceMetadata.extractionCorrections.push('Se retiró un marcador de la interfaz o un fragmento ajeno al enunciado.');cleaned.push(code);}
}
const norm=s=>s.normalize('NFKD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim().replace(/\s+/g,' '),key=q=>norm(q.prompt)+'|'+q.options.map(norm).sort().join('|'),seen=new Map(),deduped=[],conflicts=[];
for(const q of bank.templates){const k=key(q),prior=seen.get(k),code=q.sourceMetadata?.shortCode;if(prior&&cleaned.includes(code)&&prior.status==='personal_use'){
 if(norm(prior.answer)!==norm(q.answer)){q.status='pending';q.pendingReason=`La copia ${prior.sourceMetadata?.shortCode??prior.id} tiene una clave distinta tras limpiar la extracción.`;conflicts.push(code);continue;}
 q.status='pending';q.pendingReason=`Duplicada de ${prior.sourceMetadata?.shortCode??prior.id} tras limpiar la extracción.`;prior.clinicalThemes=[...new Set([...(prior.clinicalThemes??[prior.clinicalTheme]),...(q.clinicalThemes??[q.clinicalTheme])])];prior.sourceMetadata.allReferences??=[];for(const ref of q.sourceMetadata.allReferences??[])if(!prior.sourceMetadata.allReferences.some(x=>x.bank===ref.bank&&x.compilationQuestionNumber===ref.compilationQuestionNumber))prior.sourceMetadata.allReferences.push(ref);deduped.push(code);
 }else if(!prior||prior.status!=='personal_use'&&q.status==='personal_use')seen.set(k,q);}
fs.writeFileSync(path,JSON.stringify(bank,null,2)+'\n');console.log(JSON.stringify({cleaned:cleaned.length,deduped,conflicts}));
