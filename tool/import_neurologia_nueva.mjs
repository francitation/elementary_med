import fs from 'node:fs';
import crypto from 'node:crypto';
const bankPath='assets/content/clinical.json';
const bank=JSON.parse(fs.readFileSync(bankPath,'utf8'));
const batch=process.argv[2]??'neurologia';
if(!['neurologia','cardiologia','cardio2','ginecologia','obstetricia','cirugia'].includes(batch))throw Error('Tanda desconocida');
const group=batch==='cardio2'?'cardiologia':batch;
const specialty={neurologia:'Neurología',cardiologia:'Cardiología',ginecologia:'Ginecología',obstetricia:'Obstetricia',cirugia:'Cirugía'}[group];
const audit=JSON.parse(fs.readFileSync(`build_today/nuevos_bancos/${batch}_revision.json`,'utf8'));
const norm=s=>s.normalize('NFKD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim().replace(/\s+/g,' ');
const slug=s=>norm(s).replace(/ /g,'_');
const folder=bank.folders.find(f=>f.id===group);if(!folder)throw Error(`Falta carpeta ${specialty}`);
const aliases={'ACV':'Accidente cerebrovascular','Cefalea':'Cefaleas','Pares craneales y neurooftalmología':'Pares craneales','Neuropatías periféricas y radiculopatías':'Neuropatías periféricas'};
const themeId=label=>{const name=aliases[label]??label;let id=folder.themeIds.find(id=>norm(bank.themes.find(t=>t.id===id)?.name??'')===norm(name));if(!id){id=`${group}_${slug(name)}`;if(bank.themes.some(t=>t.id===id))throw Error(`Identificador ocupado: ${id}`);bank.themes.push({id,name});folder.themeIds.push(id);}if(group==='cirugia'&&name==='Urología quirúrgica'){const sub=folder.subfolders?.find(f=>f.id==='urologia');if(!sub)throw Error('Falta subcarpeta Urología');if(!sub.themeIds.includes(id))sub.themeIds.push(id);}return id;};
const classify=q=>{const s=norm(q.prompt).slice(-250);if(/prevencion|prevenir|profilaxis|vacun|transmision/.test(s))return 'Prevención y salud pública';if(/complicacion|efecto adverso/.test(s))return 'Complicaciones';if(/pronostico|mortalidad/.test(s))return 'Pronóstico';if(/seguimiento|control posterior/.test(s))return 'Seguimiento';if(/tratamiento|manejo|conducta|terapia|tratar/.test(s))return 'Tratamiento';if(/diagnostico|examen|confirmar|etiologia|diagnosticar|agente causal/.test(s))return 'Criterios y confirmación diagnóstica';return 'Sin clasificar';};
let next=Math.max(...bank.templates.map(q=>Number(q.sourceMetadata?.shortCode?.replace('CL-',''))||0));
const report={added:[],duplicates:[],conflicts:[],issues:audit.issues.map(q=>({file:q.title,number:q.n,reason:q.reason,prompt:q.prompt}))};
for(const g of audit.groups){if(g.conflict){for(const hit of g.hits){const item=bank.templates.find(x=>x.id===hit.id);if(item&&!item.sourceMetadata?.answerKeyResolution){item.status='pending';item.pendingReason='Las fuentes presentan respuestas distintas; requiere cotejo antes de practicar.';item.sourceMetadata.conflictingAnswerSources=g.copies.map(q=>({bank:q.title,questionNumber:q.n,answer:q.answer,sourceUrl:`https://drive.google.com/file/d/${q.id}/view`}));}}report.conflicts.push({copies:g.copies.map(q=>({file:q.title,number:q.n,answer:q.answer})),existing:g.hits});continue;}
 const q=g.copies[0],existing=g.hits.length?bank.templates.find(x=>x.id===g.hits[0].id):null;
 const refs=g.copies.map(x=>({bank:x.title,section:x.subtheme,exam:null,questionNumber:null,compilationQuestionNumber:x.n,rawReference:x.reference,sourceUrl:`https://drive.google.com/file/d/${x.id}/view`}));
 if(existing){existing.sourceMetadata.allReferences??=[];for(const ref of refs)if(!existing.sourceMetadata.allReferences.some(r=>r.bank===ref.bank&&r.compilationQuestionNumber===ref.compilationQuestionNumber))existing.sourceMetadata.allReferences.push(ref);const linked=themeId(q.subtheme);existing.clinicalThemes=[...new Set([...(existing.clinicalThemes??[existing.clinicalTheme]),linked])];report.duplicates.push({file:q.title,number:q.n,code:existing.sourceMetadata.shortCode});continue;}
 const theme=themeId(q.subtheme), id=`clinic_${group}_${crypto.createHash('sha256').update(g.signature).digest('hex').slice(0,16)}`;
 if(bank.templates.some(x=>x.id===id))throw Error(`ID duplicado ${id}`);
 const cat=classify(q), item={id,moduleId:'clinical',kind:'clinical_single',status:'personal_use',version:`clinical-${group}-v1`,topic:group,clinicalPath:['Clínica','Medicina Interna',specialty,q.subtheme],clinicalTheme:theme,conceptId:id,skillId:'clinical_question',title:'Pregunta de banco',prompt:q.prompt,options:q.options,answer:q.answer,correctAnswers:[q.answer],level:1,explanation:q.explanation,sources:[q.reference],sourceMetadata:{internalId:id,shortCode:`CL-${String(++next).padStart(3,'0')}`,bank:q.title,section:q.subtheme,exam:null,questionNumber:null,specialty:'Medicina Interna',area:specialty,clinicalTheme:theme,compilationQuestionNumber:q.n,allReferences:refs,answerKeySources:[q.title],analysisCategory:cat},variantFingerprint:id};
 bank.templates.push(item);report.added.push({file:q.title,number:q.n,code:item.sourceMetadata.shortCode,theme:q.subtheme,category:cat});
}
fs.writeFileSync(bankPath,JSON.stringify(bank,null,2)+'\n');fs.writeFileSync(`build_today/nuevos_bancos/${batch}_importacion.json`,JSON.stringify(report,null,2)+'\n');console.log(JSON.stringify({added:report.added.length,duplicates:report.duplicates.length,conflicts:report.conflicts.length,issues:report.issues.length,unclassified:report.added.filter(q=>q.category==='Sin clasificar').length},null,2));
