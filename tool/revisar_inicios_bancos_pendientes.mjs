import fs from 'node:fs';
const path='assets/content/clinical.json',bank=JSON.parse(fs.readFileSync(path,'utf8'));
const prefixes={
 'CL-4458':'sedimento de orina, ANA, ANCA y complemento ',
 'CL-4990':'p ', 'CL-5706':'p ',
 'CL-5759':'iniciar solución lipídica endovenosa ',
 'CL-5765':'blando y sin signos peritoneales ',
 'CL-5801':'atenolol ', 'CL-5815':'agudo ',
 'CL-5919':'quirúrgicamente de inmediato ', 'CL-6224':'inmovilización con yesos ',
};
const incomplete=['CL-4481','CL-4526','CL-5503','CL-5794','CL-5806'];
const numbered=['CL-5737','CL-5768','CL-5769','CL-5770','CL-5771','CL-5779','CL-5796','CL-5807'];
const byCode=c=>{const q=bank.templates.find(x=>x.sourceMetadata?.shortCode===c);if(!q)throw Error(`No existe ${c}`);return q};
for(const [code,prefix] of Object.entries(prefixes)){const q=byCode(code);if(!q.prompt.startsWith(prefix))throw Error(`Inicio diferente ${code}`);q.prompt=q.prompt.slice(prefix.length);q.sourceMetadata.extractionCorrections??=[];q.sourceMetadata.extractionCorrections.push('Se retiró un fragmento ajeno al inicio del enunciado.');}
for(const code of numbered){const q=byCode(code);if(!/^\d+\/\d+\s+/.test(q.prompt))throw Error(`Sin numeración ${code}`);q.prompt=q.prompt.replace(/^\d+\/\d+\s+/,'');q.sourceMetadata.extractionCorrections??=[];q.sourceMetadata.extractionCorrections.push('Se retiró un marcador de paginación ajeno al enunciado.');}
for(const code of incomplete){const q=byCode(code);q.status='pending';q.pendingReason='El enunciado comienza incompleto o contiene un fragmento de extracción que requiere cotejo con el original.';}
const norm=s=>s.normalize('NFKD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim().replace(/\s+/g,' '),key=q=>norm(q.prompt)+'|'+q.options.map(norm).sort().join('|');
const target=new Set([...Object.keys(prefixes),...numbered]),seen=new Map(),deduped=[];
for(const q of bank.templates){const k=key(q),prior=seen.get(k);if(prior&&target.has(q.sourceMetadata?.shortCode)&&prior.status==='personal_use'&&norm(prior.answer)===norm(q.answer)){q.status='pending';q.pendingReason=`Duplicada de ${prior.sourceMetadata?.shortCode??prior.id} tras corregir un fragmento de extracción.`;prior.clinicalThemes=[...new Set([...(prior.clinicalThemes??[prior.clinicalTheme]),...(q.clinicalThemes??[q.clinicalTheme])])];prior.sourceMetadata.allReferences??=[];for(const ref of q.sourceMetadata.allReferences??[])if(!prior.sourceMetadata.allReferences.some(x=>x.bank===ref.bank&&x.compilationQuestionNumber===ref.compilationQuestionNumber))prior.sourceMetadata.allReferences.push(ref);deduped.push(q.sourceMetadata.shortCode);}else if(!prior||prior.status!=='personal_use'&&q.status==='personal_use')seen.set(k,q);}
fs.writeFileSync(path,JSON.stringify(bank,null,2)+'\n');console.log(JSON.stringify({cleaned:Object.keys(prefixes).length+numbered.length,incomplete,deduped}));
