import fs from 'node:fs';
import crypto from 'node:crypto';
const path='assets/content/clinical.json', reportPath='build_today/infecto_pdf';
const bank=JSON.parse(fs.readFileSync(path,'utf8'));
const audit=JSON.parse(fs.readFileSync(`${reportPath}/review.json`,'utf8'));
const overrides=fs.existsSync(`${reportPath}/category_overrides.json`)?JSON.parse(fs.readFileSync(`${reportPath}/category_overrides.json`,'utf8')):{};
const norm=s=>s.normalize('NFKD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim().replace(/\s+/g,' ');
const signature=(p,o)=>norm(p)+'|'+o.map(norm).sort().join('|');
const conflicts=new Set(audit.conflicts.map(x=>x.signature));
const items=new Map(bank.templates.map(q=>[signature(q.prompt,q.options),q]));
const folder=bank.folders.find(f=>f.id==='infeccioso');
let next=Math.max(...bank.templates.map(q=>Number(q.sourceMetadata?.shortCode?.replace('CL-',''))||0));
const topic=q=>{const s=norm(q.prompt);if(/\b(vih|sida|antirretroviral|cd4)\b/.test(s))return 'vih';if(/\b(sifilis|gonorrea|gonococ|transmision sexual|vaginosis|vulvovaginitis|clamidia|linfogranuloma venereo)\b/.test(s))return 'its';if(/\b(sepsis|septico|shock septico)\b/.test(s))return 'sepsis';return 'infecciones_frecuentes';};
const category=q=>{const s=norm(q.prompt), tail=s.slice(-220);if(/\b(prevencion|prevenir|profilaxis|vacun|contactos cercanos|precauciones|transmision|contagio)\b/.test(tail))return 'Prevención y salud pública';if(/\b(complicacion|efecto adverso)\b/.test(tail))return 'Complicaciones';if(/\b(pronostico|mortalidad|supervivencia)\b/.test(tail))return 'Pronóstico';if(/\b(seguimiento|control posterior)\b/.test(tail))return 'Seguimiento';if(/\b(tratamiento|manejo|conducta|terapia|antibiotico de eleccion)\b/.test(tail))return 'Tratamiento';if(/\b(diagnostico|sospecha|confirmar|examen|etiologico|agente causal|agente etiologico|microorganismo|causa mas probable)\b/.test(tail))return 'Criterios y confirmación diagnóstica';return 'Sin clasificar';};
const source=(q)=>({bank:`Prueba ${q.exam} Infectología – Dr. Guevara.pdf`,section:'Infectología',exam:`Prueba ${q.exam}`,questionNumber:q.num,page:q.page,answerKey:'Pauta del mismo PDF'});
const out={added:[],duplicates:[],conflicts:[],excluded:audit.issues};
for(const q of bank.templates){const sig=signature(q.prompt,q.options);if(!conflicts.has(sig))continue;if(q.status==='personal_use'){q.status='pending';q.pendingReason='Pautas de fuentes coincidentes indican respuestas diferentes; requiere revisión.';}q.sourceMetadata.conflictingAnswerSources=audit.conflicts.filter(x=>x.signature===sig).map(x=>({exam:`Prueba ${x.exam}`,questionNumber:x.num,page:x.page,answer:x.answer}));out.conflicts.push({code:q.sourceMetadata?.shortCode,id:q.id,sources:q.sourceMetadata.conflictingAnswerSources});}
for(const q of audit.parsed){const sig=signature(q.prompt,q.options);if(conflicts.has(sig))continue;if(items.has(sig))continue;
 const id=`clinic_infecto_prueba_${q.exam}_${q.num}_${crypto.createHash('sha256').update(sig).digest('hex').slice(0,8)}`;
 const theme=topic(q),categoryName=overrides[`${q.exam}/${q.num}`]??category(q), ref=source(q),label=bank.themes.find(t=>t.id===theme)?.name??theme;
 const item={id,moduleId:'clinical',kind:'clinical_single',status:'personal_use',version:'clinical-infecto-exams-v1',topic:'infeccioso',clinicalPath:['Clínica','Medicina Interna','Enfermedades infecciosas',label],clinicalTheme:theme,conceptId:id,skillId:'clinical_question',title:'Pregunta de banco',prompt:q.prompt,options:q.options,answer:q.answer,correctAnswers:[q.answer],level:1,explanation:'',sources:[`${ref.bank} · ${ref.exam} · pregunta ${ref.questionNumber} · página ${ref.page}`],sourceMetadata:{internalId:id,shortCode:`CL-${String(++next).padStart(3,'0')}`,bank:ref.bank,section:ref.section,exam:ref.exam,questionNumber:q.num,page:q.page,specialty:'Medicina Interna',area:'Enfermedades infecciosas',clinicalTheme:theme,allReferences:[ref],answerKeySources:[ref.bank],analysisCategory:categoryName},variantFingerprint:id};
 bank.templates.push(item);items.set(sig,item);out.added.push({exam:q.exam,num:q.num,code:item.sourceMetadata.shortCode,theme,category:categoryName});
}
for(const d of audit.duplicates){if(conflicts.has(d.signature))continue;const q=items.get(d.signature);if(!q)continue;const ref=source(d);q.sourceMetadata.allReferences??=[];if(!q.sourceMetadata.allReferences.some(r=>r.bank===ref.bank&&r.questionNumber===ref.questionNumber))q.sourceMetadata.allReferences.push(ref);out.duplicates.push({exam:d.exam,num:d.num,code:q.sourceMetadata.shortCode});}
fs.writeFileSync(path,JSON.stringify(bank,null,2)+'\n');fs.writeFileSync(`${reportPath}/import_report.json`,JSON.stringify(out,null,2)+'\n');
console.log(JSON.stringify({added:out.added.length,duplicates:out.duplicates.length,existingConflicts:out.conflicts.length,issues:out.excluded.length,unclassified:out.added.filter(x=>x.category==='Sin clasificar').length},null,2));
