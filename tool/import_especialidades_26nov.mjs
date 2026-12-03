import fs from 'node:fs';
import crypto from 'node:crypto';

const dir = 'build_today/nuevas_especialidades';
const bankPath = 'assets/content/clinical.json';
const bank = JSON.parse(fs.readFileSync(bankPath, 'utf8'));
const visual = JSON.parse(fs.readFileSync(`${dir}/visuales.json`, 'utf8').replace(/^\uFEFF/, ''));
const files = [
  {base:'Dermatologia_prevalente_Guevara', id:'1mVOP7bXuTbPiWXWSZrSNtgqeo82Cc7yF', folder:'dermatologia', name:'Dermatología'},
  {base:'Traumatologia_Guevara', id:'1glbSQ3G1SelyYWo95v3i6CYA_meSRhA-', folder:'traumatologia', name:'Traumatología'},
  {base:'Oftalmologia_prevalente_Guevara', id:'1C-z193MTUtaMbhe5Ht-QJJ_yihDhGX6C', folder:'oftalmologia', name:'Oftalmología'},
  {base:'ORL_prevalente_Guevara', id:'1Hkih2TV7Xqdbn8xjaXn6QMOdXynZ0XvB', folder:'otorrinolaringologia', name:'Otorrinolaringología'},
];
const clean = s => s.replace(/\s+/g, ' ').trim();
const norm = s => clean(s).normalize('NFKD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim();
const signature = q => norm(q.prompt)+'|'+q.options.map(norm).sort().join('|');
const classify = prompt => {
  const s=norm(prompt).slice(-300);
  if (/prevencion|prevenir|profilaxis|vacun/.test(s)) return 'Prevención y salud pública';
  if (/complicacion|efecto adverso/.test(s)) return 'Complicaciones';
  if (/pronostico|mortalidad/.test(s)) return 'Pronóstico';
  if (/seguimiento|control posterior/.test(s)) return 'Seguimiento';
  if (/tratamiento|manejo|conducta|terapia|tratar/.test(s)) return 'Tratamiento';
  if (/diagnostico|examen|confirmar|diagnosticar|agente causal/.test(s)) return 'Criterios y confirmación diagnóstica';
  return 'Sin clasificar';
};
const existing = new Map();
for (const q of bank.templates) { const k=signature(q); if(!existing.has(k)) existing.set(k,[]); existing.get(k).push(q); }
let next = Math.max(...bank.templates.map(q=>Number(q.sourceMetadata?.shortCode?.replace('CL-',''))||0));
const report = [];
for (const f of files) {
  const input=fs.readFileSync(`${dir}/${f.base}.txt`,'utf8').replace(/\r/g,'');
  const markers=[...input.matchAll(/^Pregunta\s+(\d+)\s*$/gm)];
  const record={file:f.base+'.docx',total:markers.length,added:[],duplicates:[],pending:[]};
  let folder=bank.folders.find(x=>x.id===f.folder);
  if (!folder) {folder={id:f.folder,name:f.name,themeIds:[]};bank.folders.push(folder);}
  for(let i=0;i<markers.length;i++){
    const n=+markers[i][1], chunk=input.slice(markers[i].index+markers[i][0].length,markers[i+1]?.index??input.length).trim();
    const get=r=>chunk.match(r)?.[1]?.trim();
    const answerLine=get(/^Respuesta del banco\.\s*(.+)$/m), match=answerLine?.match(/^([A-E])\.\s*(.*)$/);
    const head=chunk.search(/^Respuesta del banco\./m), source=chunk.slice(0,head<0?undefined:head);
    const markersOptions=[...source.matchAll(/^([A-E])\.\s*/gm)];
    const prompt=clean(source.slice(0,markersOptions[0]?.index??0));
    const options=markersOptions.map((m,j)=>clean(source.slice(m.index+m[0].length,markersOptions[j+1]?.index??source.length)));
    const answer=match?options[match[1].charCodeAt(0)-65]:null;
    const subtheme=get(/^Subtema:\s*(.+)$/m),reference=get(/^Procedencia\.\s*(.+)$/m);
    const explanation=clean(chunk.match(/^Explicación original\.\s*([\s\S]*?)(?=^Tema:|^Procedencia\.|$)/m)?.[1]??'');
    const reason=!match?'clave no identificada':markersOptions.map(x=>x[1]).join('')!=='ABCDE'||options.some(x=>!x)||!prompt?'enunciado o alternativas incompletos':!answer||norm(answer)!==norm(match[2])?'la clave no coincide con la alternativa':!reference||!subtheme?'falta procedencia o subtema':(visual[f.base]??[]).includes(n)?'contiene imagen o tabla para recuperar':/(?:imagen|figura|tabla|fotograf[ií]a|gr[aá]fic[oa]|radiograf[ií]a)\s+(?:adjunt[ao]|siguiente|que se (?:muestra|observa)|a continuaci[oó]n)/i.test(prompt)?'requiere revisar recurso visual':null;
    if(reason){record.pending.push({number:n,reason,prompt});continue;}
    const q={prompt,options,answer}, key=signature(q), hits=existing.get(key)??[];
    const ref={bank:f.base+'.docx',section:subtheme,exam:null,questionNumber:null,compilationQuestionNumber:n,rawReference:reference,sourceUrl:`https://drive.google.com/file/d/${f.id}/view`};
    const theme=`${f.folder}_${norm(subtheme).replace(/ /g,'_')}`;
    if(!bank.themes.some(x=>x.id===theme))bank.themes.push({id:theme,name:subtheme});
    if(!folder.themeIds.includes(theme))folder.themeIds.push(theme);
    if(hits.length){
      if(hits.some(x=>norm(x.answer)!==norm(answer))){record.pending.push({number:n,reason:'respuesta distinta en copia existente',codes:hits.map(x=>x.sourceMetadata?.shortCode),prompt});continue;}
      for(const item of hits){item.sourceMetadata.allReferences??=[];if(!item.sourceMetadata.allReferences.some(x=>x.bank===ref.bank&&x.compilationQuestionNumber===n))item.sourceMetadata.allReferences.push(ref);item.clinicalThemes=[...new Set([...(item.clinicalThemes??[item.clinicalTheme]),theme])];}
      record.duplicates.push({number:n,codes:hits.map(x=>x.sourceMetadata?.shortCode)});continue;
    }
    const id=`clinic_${f.folder}_${crypto.createHash('sha256').update(key).digest('hex').slice(0,16)}`;
    const item={id,moduleId:'clinical',kind:'clinical_single',status:'personal_use',version:`clinical-${f.folder}-26nov`,topic:f.folder,clinicalPath:['Clínica',f.name,f.name,subtheme],clinicalTheme:theme,conceptId:id,skillId:'clinical_question',title:'Pregunta de banco',prompt,options,answer,correctAnswers:[answer],level:1,explanation,sources:[reference],sourceMetadata:{internalId:id,shortCode:`CL-${String(++next).padStart(3,'0')}`,bank:f.base+'.docx',section:subtheme,exam:null,questionNumber:null,specialty:f.name,area:f.name,clinicalTheme:theme,compilationQuestionNumber:n,allReferences:[ref],answerKeySources:[f.base+'.docx'],analysisCategory:classify(prompt)},variantFingerprint:id};
    bank.templates.push(item);existing.set(key,[item]);record.added.push({number:n,code:item.sourceMetadata.shortCode,subtheme,category:item.sourceMetadata.analysisCategory});
  }
  report.push(record);
}
fs.writeFileSync(`${dir}/informe.json`,JSON.stringify(report,null,2)+'\n');
if(process.argv.includes('--apply'))fs.writeFileSync(bankPath,JSON.stringify(bank,null,2)+'\n');
console.log(JSON.stringify(report.map(r=>({file:r.file,total:r.total,added:r.added.length,duplicates:r.duplicates.length,pending:r.pending.length,unclassified:r.added.filter(x=>x.category==='Sin clasificar').length})),null,2));
