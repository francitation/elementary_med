import fs from 'node:fs';
import crypto from 'node:crypto';

const dir='build_today/bancos_pendientes', bankPath='assets/content/clinical.json';
const bank=JSON.parse(fs.readFileSync(bankPath,'utf8'));
const manifest=JSON.parse(fs.readFileSync(`${dir}/manifest.json`,'utf8'));
const visuals=JSON.parse(fs.readFileSync(`${dir}/visuales.json`,'utf8').replace(/^\uFEFF/,''));
const config={
 '1jTpE7nK2qZfECOxFPv-lm3YyH4ZV3xCW':['nefrologia','Nefrología','Nefrología general'],
 '1SZjHgUbsfnuuCKamdlwZvJ5ByqDszh0Y':['hematologia','Hematología','Anemias'],
 '13cD_Ycn34FFcXDNJU8ZRedNC25e-CYl2':['hematologia','Hematología','Trastornos de coagulación'],
 '1-KeH5siX6ieXbIm12zbcXqDLiFmHmfqA':['reumatologia','Reumatología','Reumatología general'],
 '1LeXz0PcDW3kjViVCP3c3XSJHtc8Lo_W1':['medicina_interna','Medicina interna','Medicina interna general'],
 '1L2orWJQ4flFvY9QTbi76fXdaKrdULzto':['endocrinologia','Endocrinología','Nutrición'],
 '1Jr6bR6E6fFgrLljLFtx2nyxOzaeazdBj':['endocrinologia','Endocrinología','Diabetes'],
 '1-7N9ItVCs0B_LFIc37m4tZknR9SGWUMn':['cirugia','Cirugía','Trauma, quemaduras y anestesia'],
 '172JowP3ynvPR4XdP_L8XAEPu3q8RwnpB':['cirugia','Cirugía','Abdomen agudo y urgencias digestivas'],
 '1syKWfX9xaH2BwIvb2MMQpwSefzH52ABK':['cardiologia','Cardiología','Electrocardiograma'],
 '1xrzhGAyDS1PtzfbSmyQNmHtasBANYp2F':['cardiologia','Cardiología','Dolor torácico'],
 '1GWurdrJv1fM5Vjnd7qLiVEcX0XVZLjGi':['cardiologia','Cardiología','Síncope'],
 '1P0euND_g-Ro6XRtbN9cnO2XbasCH0TU8':['cardiologia','Cardiología','Arritmias'],
 '1jFcdQ5b38LpA_7ElO-pSfBp3v12XpSvx':['cardiologia','Cardiología','Insuficiencia cardíaca'],
 '1hsY7sJrf7NFTh6dglC0ys24QPaI2p3bR':['obstetricia','Obstetricia','Trabajo de parto'],
 '1KqYU6TXoJNYJjwwQLlWne2OA0n3InYXz':['obstetricia','Obstetricia','Control prenatal'],
 '1LDZbD0Jty8rkUHpGuVn936Ay-71qsV0V':['obstetricia','Obstetricia','Hipertensión del embarazo'],
 '1l63q3y2DZAlP9v__uDweTttpqBYGOBgQ':['ginecologia','Ginecología','Ginecología general'],
};
const clean=s=>s.replace(/\s+/g,' ').trim();
const norm=s=>clean(s).normalize('NFKD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim();
const signature=q=>norm(q.prompt)+'|'+q.options.map(norm).sort().join('|');
const headings={cardiologia:['cardiologia','Cardiología'],respiratorio:['respiratorio','Respiratorio'],diabetes:['endocrinologia','Endocrinología'],endocrinologia:['endocrinologia','Endocrinología'],'endocrinologia diabetes y nutricion':['endocrinologia','Endocrinología'],gastroenterologia:['digestivo','Digestivo'],hematologia:['hematologia','Hematología'],'hemato oncologia':['hematologia','Hematología'],infectologia:['infeccioso','Enfermedades infecciosas'],nefrologia:['nefrologia','Nefrología'],neurologia:['neurologia','Neurología'],reumatologia:['reumatologia','Reumatología']};
function category(prompt){const s=norm(prompt).slice(-300);if(/prevencion|prevenir|profilaxis|vacun/.test(s))return 'Prevención y salud pública';if(/complicacion|efecto adverso/.test(s))return 'Complicaciones';if(/pronostico|mortalidad/.test(s))return 'Pronóstico';if(/seguimiento|control posterior/.test(s))return 'Seguimiento';if(/tratamiento|manejo|conducta|terapia|tratar/.test(s))return 'Tratamiento';if(/diagnostico|examen|confirmar|diagnosticar|agente causal/.test(s))return 'Criterios y confirmación diagnóstica';return 'Sin clasificar';}
const existing=new Map();for(const q of bank.templates){const k=signature(q);if(!existing.has(k))existing.set(k,[]);existing.get(k).push(q)}
let next=Math.max(...bank.templates.map(q=>Number(q.sourceMetadata?.shortCode?.replace('CL-',''))||0));
function findTheme(folderId,folderName,name){let f=bank.folders.find(x=>x.id===folderId);if(!f){f={id:folderId,name:folderName,themeIds:[]};bank.folders.push(f)}let id=f.themeIds.find(id=>norm(bank.themes.find(x=>x.id===id)?.name??'')===norm(name));if(!id){id=`${folderId}_${norm(name).replace(/ /g,'_')}`;let existingTheme=bank.themes.find(x=>x.id===id);if(existingTheme&&norm(existingTheme.name)!==norm(name))throw Error(`Colisión de tema ${id}`);if(!existingTheme)bank.themes.push({id,name});if(!f.themeIds.includes(id))f.themeIds.push(id)}return id;}
const reports=[];
for(const f of manifest){
 const cfg=config[f.id];if(!cfg)throw Error(`Falta clasificación de ${f.name}`);
 const text=fs.readFileSync(`${dir}/${f.id}.txt`,'utf8').replace(/\r/g,'');const markers=[...text.matchAll(/^Pregunta\s+(\d+)\s*$/gm)];
 const report={file:f.name,id:f.id,total:markers.length,added:[],duplicates:[],pending:[]};
 let lastHeading='';
 for(let i=0;i<markers.length;i++){
  const m=markers[i],number=+m[1],before=text.slice(i?markers[i-1].index:0,m.index).trim().split('\n').at(-1)?.trim();
  if(before&&!/^Procedencia\./.test(before)&&!/^Fuentes\./.test(before)&&before.length<100)lastHeading=before;
  const chunk=text.slice(m.index+m[0].length,markers[i+1]?.index??text.length).trim(),get=re=>chunk.match(re)?.[1]?.trim();
  const answerLine=get(/^Respuesta del banco\.\s*(.+)$/m),a=answerLine?.match(/^([A-E])\.\s*(.*)$/),head=chunk.search(/^Respuesta del banco\./m),pre=chunk.slice(0,head<0?undefined:head),matches=[...pre.matchAll(/^([A-E])\.\s*/gm)],options=matches.map((v,j)=>clean(pre.slice(v.index+v[0].length,matches[j+1]?.index??pre.length))),prompt=clean(pre.slice(0,matches[0]?.index??0)),answer=a?options[a[1].charCodeAt(0)-65]:null;
  const reference=get(/^Procedencia\.\s*(.+)$/m)??get(/^(Cuestionario\s+[^\n]+)$/m)??'',explanation=clean(chunk.match(/^Explicación original\.\s*([\s\S]*?)(?=^Tema:|^Subtema:|^Procedencia\.|^Cuestionario\s+|$)/m)?.[1]??'');
  let [folder,folderName,subtheme]=cfg;
  if(f.id==='1LeXz0PcDW3kjViVCP3c3XSJHtc8Lo_W1'){const mapped=headings[norm(lastHeading)];if(mapped){[folder,folderName]=mapped;subtheme=`${folderName} general`}}
  else {const tagged=get(/^Subtema:\s*(.+)$/m);if(tagged)subtheme=tagged;else if(f.id==='1jTpE7nK2qZfECOxFPv-lm3YyH4ZV3xCW'&&lastHeading)subtheme=lastHeading;else if(f.id==='1-7N9ItVCs0B_LFIc37m4tZknR9SGWUMn'&&lastHeading)subtheme=lastHeading;}
  const ref={bank:f.name,section:subtheme,exam:null,questionNumber:null,compilationQuestionNumber:number,rawReference:reference,sourceUrl:`https://drive.google.com/file/d/${f.id}/view`};
  let reason=!a?'respuesta no identificada':matches.map(x=>x[1]).join('')!=='ABCDE'||options.some(x=>!x)||!prompt?'enunciado o alternativas incompletos':!answer||norm(answer)!==norm(a[2])?'clave no coincide con alternativa':!reference?'procedencia incompleta':(visuals[f.id]??[]).includes(number)?'contiene imagen o tabla para revisar':['1L2orWJQ4flFvY9QTbi76fXdaKrdULzto','1Jr6bR6E6fFgrLljLFtx2nyxOzaeazdBj'].includes(f.id)?'texto extraído con palabras adheridas; requiere cotejo':/(?:imagen|figura|tabla|fotograf[ií]a|gr[aá]fic[oa]|radiograf[ií]a|ecg|electrocardiograma)\s+(?:adjunt[ao]|siguiente|que se (?:muestra|observa)|a continuaci[oó]n)/i.test(prompt)?'requiere revisar recurso visual':null;
  if(reason){report.pending.push({number,reason,prompt,reference,sourceUrl:ref.sourceUrl});continue;}
  const key=signature({prompt,options}),hits=existing.get(key)??[];const theme=findTheme(folder,folderName,subtheme);
  if(hits.length){
   if(hits.some(x=>norm(x.answer)!==norm(answer))){for(const q of hits){q.sourceMetadata.conflictingAnswerSources??=[];q.sourceMetadata.conflictingAnswerSources.push({...ref,answer});if(!q.sourceMetadata.answerKeyResolution){q.status='pending';q.pendingReason='Las fuentes presentan respuestas distintas; requiere cotejo.'}}report.pending.push({number,reason:'clave distinta en ficha existente',codes:hits.map(x=>x.sourceMetadata?.shortCode),prompt,reference,sourceUrl:ref.sourceUrl});continue;}
   for(const q of hits){q.sourceMetadata.allReferences??=[];if(!q.sourceMetadata.allReferences.some(x=>x.bank===f.name&&x.compilationQuestionNumber===number))q.sourceMetadata.allReferences.push(ref);q.clinicalThemes=[...new Set([...(q.clinicalThemes??[q.clinicalTheme]),theme])];}
   report.duplicates.push({number,codes:hits.map(x=>x.sourceMetadata?.shortCode),theme});continue;
  }
  const id=`clinic_${folder}_${crypto.createHash('sha256').update(key).digest('hex').slice(0,16)}`;if(bank.templates.some(x=>x.id===id))throw Error(`ID duplicado ${id}`);
  const specialty=['cirugia','ginecologia','obstetricia'].includes(folder)?folderName:'Medicina Interna';
  const q={id,moduleId:'clinical',kind:'clinical_single',status:'personal_use',version:`clinical-${folder}-bancos-pendientes-v1`,topic:folder,clinicalPath:['Clínica',specialty,folderName,subtheme],clinicalTheme:theme,conceptId:id,skillId:'clinical_question',title:'Pregunta de banco',prompt,options,answer,correctAnswers:[answer],level:1,explanation,sources:[reference],sourceMetadata:{internalId:id,shortCode:`CL-${String(++next).padStart(3,'0')}`,bank:f.name,section:subtheme,exam:null,questionNumber:null,specialty,area:folderName,clinicalTheme:theme,compilationQuestionNumber:number,allReferences:[ref],answerKeySources:[f.name],analysisCategory:category(prompt)},variantFingerprint:id};
  bank.templates.push(q);existing.set(key,[q]);report.added.push({number,code:q.sourceMetadata.shortCode,theme,category:q.sourceMetadata.analysisCategory});
 }
 reports.push(report);
}
fs.writeFileSync(`${dir}/importacion.json`,JSON.stringify(reports,null,2)+'\n');
if(process.argv.includes('--apply'))fs.writeFileSync(bankPath,JSON.stringify(bank,null,2)+'\n');
console.log(JSON.stringify(reports.map(x=>({file:x.file,total:x.total,added:x.added.length,duplicates:x.duplicates.length,pending:x.pending.length,unclassified:x.added.filter(y=>y.category==='Sin clasificar').length})),null,2));
