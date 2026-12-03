import fs from 'node:fs';
import crypto from 'node:crypto';

const bankPath = 'assets/content/clinical.json';
const bank = JSON.parse(fs.readFileSync(bankPath, 'utf8'));
const text = fs.readFileSync('build_today/prueba_1_etiquetadas.txt', 'utf8').replace(/^\uFEFF/, '').replace(/\r/g, '');
const markers = [...text.matchAll(/^Pregunta (\d+)\s*$/gm)];
const clean = s => s.replace(/\s+/g, ' ').trim();
const norm = s => clean(s).normalize('NFKD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
const slug = s => norm(s).replace(/ /g, '_');
const signature = (p, o) => `${norm(p)}|${o.map(norm).sort().join('|')}`;
const signatures = new Map(bank.templates.map(q => [signature(q.prompt, q.options), q]));
let nextCode = Math.max(0, ...bank.templates.map(q => Number(q.sourceMetadata?.shortCode?.replace('CL-', '')) || 0));
const aliases = {'Gastroenterología y hepatología':'Digestivo', 'Infectología':'Enfermedades infecciosas'};
const folderIds = {'Enfermedades infecciosas':'infeccioso', 'Endocrinología':'endocrinologia', 'Salud pública':'salud_publica', 'Pediatría':'pediatria', 'Digestivo':'digestivo', 'Respiratorio':'respiratorio', 'Nefrología':'nefrologia'};
const themeAliases = {'Respiratorio|Tromboembolismo pulmonar':'tep', 'Respiratorio|Espirometría':'diagnostico_funcional', 'Cardiología|Trombosis venosa profunda':'tep', 'Endocrinología|Diabetes mellitus: diagnóstico':'diabetes_diagnostico', 'Salud pública|Medidas de frecuencia':'epidemiologia'};
const sets = {
  'Prevención y salud pública': [1,6,21,22,43,49,51,55,68,76,80,100,117,119,136,137,160,171,176],
  'Complicaciones': [11,39,55,67,73,112,122,133,148,156,167],
  'Pronóstico': [9,96],
  'Seguimiento': [44,88,106,123,175],
  'Tratamiento': [7,8,10,12,13,14,17,25,27,28,29,31,34,37,40,41,42,45,48,53,56,58,62,63,64,70,72,75,79,81,83,84,85,86,87,92,94,98,101,102,109,114,116,118,120,124,125,127,130,132,140,145,146,148,153,155,157,159,165,166,169,173],
  'Criterios y confirmación diagnóstica': [2,3,4,5,16,18,19,23,24,30,32,33,35,36,47,50,52,54,57,59,60,61,65,66,69,71,74,77,78,82,89,90,91,93,95,103,105,107,108,111,113,115,126,128,129,131,134,135,138,141,144,147,149,150,151,152,154,158,161,162,163,164,168,172,174,177,179],
};
const category = n => Object.entries(sets).find(([, ids]) => ids.includes(n))?.[0] ?? 'Definiciones y mecanismos básicos';
const result = {added:[], duplicates:[], excluded:[], categories:{}};
for (let i=0; i<markers.length; i++) {
  const number=Number(markers[i][1]);
  const part=text.slice(markers[i].index+markers[i][0].length, markers[i+1]?.index??text.length).trim();
  const get = r => part.match(r)?.[1]?.trim();
  const source = get(/^Procedencia\.\s*(.+)$/m);
  const origin = source?.match(/(primera|segunda) parte, pregunta (\d+)/i);
  if (!origin) throw Error(`Sin procedencia: ${number}`);
  const originalNumber=Number(origin[2]), section=origin[1].toLowerCase();
  if (section==='primera' && [16,39].includes(originalNumber)) { result.excluded.push({number:originalNumber,section,reason:originalNumber===16?'omitida por indicación del usuario; enunciado incompleto':'omitida por indicación del usuario'}); continue; }
  const choices=[...part.matchAll(/^([A-E])\.\s*/gm)];
  const end=part.search(/^Tema:/m);
  const prompt=clean(part.slice(0, choices[0]?.index));
  const options=choices.map((v,j)=>clean(part.slice(v.index+v[0].length,choices[j+1]?.index??end)));
  const answerLine=get(/^Respuesta del banco\.\s*(.+)$/m)?.match(/^([A-E])\.\s*(.*)$/);
  if (choices.map(c=>c[1]).join('')!=='ABCDE'||!answerLine||norm(options[answerLine[1].charCodeAt(0)-65])!==norm(answerLine[2])) throw Error(`Alternativas o clave inválidas: ${number}`);
  const answer=options[answerLine[1].charCodeAt(0)-65];
  const originalTheme=get(/^Tema:\s*(.+)$/m), subtheme=get(/^Subtema:\s*(.+)$/m);
  const folderName=aliases[originalTheme]??originalTheme;
  const folderId=folderIds[folderName]??slug(folderName);
  const parentFolder=bank.folders.find(f=>(f.subfolders??[]).some(child=>child.id===folderId));
  let folder=bank.folders.find(f=>f.id===folderId)??parentFolder?.subfolders.find(f=>f.id===folderId);
  if (!folder) {folder={id:folderId,name:folderName,themeIds:[]};bank.folders.push(folder);}
  let themeId=themeAliases[`${originalTheme}|${subtheme}`];
  if (!themeId) themeId=folder.themeIds.find(id=>norm(bank.themes.find(t=>t.id===id)?.name??'')===norm(subtheme));
  if (!themeId) {themeId=`${folderId}_${slug(subtheme)}`;if (!bank.themes.some(t=>t.id===themeId)) bank.themes.push({id:themeId,name:subtheme});}
  const themeFolder=bank.folders.find(f=>f.themeIds.includes(themeId))??parentFolder??folder;
  if (!themeFolder.themeIds.includes(themeId)) themeFolder.themeIds.push(themeId);
  if (parentFolder && !folder.themeIds.includes(themeId)) folder.themeIds.push(themeId);
  const key=signature(prompt,options), existing=signatures.get(key);
  const ref={bank:'PRUEBA 1.docx',section,exam:'Prueba 1',questionNumber:originalNumber,compilationQuestionNumber:number,rawReference:source};
  if (existing) {if(norm(existing.answer)!==norm(answer)) throw Error(`Claves discrepantes en ${number}`);existing.sourceMetadata.allReferences??=[];if(!existing.sourceMetadata.allReferences.some(r=>r.bank===ref.bank&&r.section===ref.section&&r.questionNumber===ref.questionNumber))existing.sourceMetadata.allReferences.push(ref);result.duplicates.push(number);continue;}
  const id=`clinic_prueba1_${section}_${originalNumber}`;
  if(bank.templates.some(q=>q.id===id)) throw Error(`ID existente ${id}`);
  const note=get(/^Nota de la pauta\.\s*(.+)$/m);
  const cat=category(number);
  const item={id,moduleId:'clinical',kind:'clinical_single',status:'personal_use',version:'clinical-prueba1-v1',topic:themeFolder.id,clinicalPath:['Clínica','Clínica médica',themeFolder.name,subtheme],clinicalTheme:themeId,conceptId:id,skillId:'clinical_question',title:'Pregunta de banco',prompt,options,answer,correctAnswers:[answer],level:1,explanation:'',sources:[source],sourceMetadata:{internalId:id,shortCode:`CL-${String(++nextCode).padStart(3,'0')}`,bank:'PRUEBA 1.docx',section,exam:'Prueba 1',questionNumber:originalNumber,specialty:originalTheme,area:themeFolder.name,clinicalTheme:themeId,compilationQuestionNumber:number,allReferences:[ref],answerKeySources:['Pauta incluida en PRUEBA_1_Preguntas_etiquetadas.docx'],analysisCategory:cat,...(note?{answerKeyNote:note}:{})},variantFingerprint:id};
  bank.templates.push(item);signatures.set(key,item);result.added.push({number,id,code:item.sourceMetadata.shortCode,folder:themeFolder.name,theme:subtheme,category:cat});result.categories[cat]=(result.categories[cat]??0)+1;
}
result.excluded.push({number:4,section:'primera',reason:'omitida en el documento por duplicado e indicación del usuario'});
fs.writeFileSync(bankPath,`${JSON.stringify(bank,null,2)}\n`);
fs.writeFileSync('build_today/prueba_1_import_report.json',`${JSON.stringify(result,null,2)}\n`);
console.log(JSON.stringify({added:result.added.length,duplicates:result.duplicates,excluded:result.excluded,categories:result.categories},null,2));
