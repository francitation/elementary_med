import fs from 'node:fs';
import crypto from 'node:crypto';

const directory = 'build_today/drive_banks';
const files = JSON.parse(fs.readFileSync(`${directory}/manifest.json`, 'utf8'));
const visuals = JSON.parse(fs.readFileSync(`${directory}/visuals.json`, 'utf8').replace(/^\uFEFF/, ''));
const bankPath = 'assets/content/clinical.json';
const bank = JSON.parse(fs.readFileSync(bankPath, 'utf8'));
const themeNames = {
  Gastroenterologia_y_hepatologia: 'Gastroenterología y hepatología',
  Resto_pediatria: 'Pediatría general',
  Traumatologia_y_reumatologia: 'Traumatología y reumatología',
  Nefrologia_y_urologia: 'Nefrología y urología',
  Urgencias_pediatricas: 'Urgencias pediátricas',
  Desarrollo: 'Desarrollo', Crecimiento: 'Crecimiento',
  Recien_nacido: 'Recién nacido',
  Infecciones_respiratorias_pediatricas: 'Infecciones respiratorias pediátricas',
  Neurologia: 'Neurología', Nutricion: 'Nutrición',
  Cardiopatias_congenitas: 'Cardiopatías congénitas',
  Inmunizaciones: 'Inmunizaciones', Diarrea: 'Diarrea',
  Deshidratacion: 'Deshidratación', Fiebre_pediatrica: 'Fiebre pediátrica',
  Exantemas: 'Exantemas',
};
const clean = value => value.replace(/\s+/g, ' ').trim();
const norm = value => clean(value).normalize('NFKD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
const fingerprint = (prompt, options) => `${norm(prompt)}|${options.map(norm).sort().join('|')}`;
const existing = new Map(bank.templates.map(item => [fingerprint(item.prompt, item.options), item]));
let nextCode = Math.max(0, ...bank.templates.map(item => Number(item.sourceMetadata?.shortCode?.replace('CL-', '')) || 0));
const folder = bank.folders.find(item => item.id === 'pediatria') ?? {id:'pediatria', name:'Pediatría', themeIds:[]};
if (!bank.folders.includes(folder)) bank.folders.push(folder);
const report = [];
for (const file of files.filter(file => file.title.startsWith('Pediatria_') || file.title.startsWith('Pediatría · Infecciones pediátricas')).sort((a, b) => Number(a.title.startsWith('Pediatría ·')) - Number(b.title.startsWith('Pediatría ·')))) {
  const isReclassified = file.title.startsWith('Pediatría ·');
  const key = isReclassified ? 'Infecciones_pediatricas' : file.title.replace(/^Pediatria_/, '').replace(/_Guevara\.docx$/, '');
  const label = isReclassified ? 'Infecciones pediátricas' : themeNames[key];
  if (!label) throw new Error(`Tema no reconocido: ${file.title}`);
  const theme = `pediatria_${key.toLowerCase()}`;
  const source = fs.readFileSync(`${directory}/${file.id}.txt`, 'utf8').replace(/^\uFEFF/, '').replace(/\r/g, '');
  const pieces = [...source.matchAll(/^Pregunta\s+(\d+)\s*$/gm)];
  const summary = {file: file.title, total: pieces.length, added: 0, duplicates: 0, pending: []};
  for (let i = 0; i < pieces.length; i++) {
    const number = Number(pieces[i][1]);
    const chunk = source.slice(pieces[i].index + pieces[i][0].length, pieces[i+1]?.index ?? source.length);
    const answerLine = chunk.match(/^Respuesta del banco\.\s*([A-E])\.\s*(.*)$/m);
    const optionPart = chunk.split(/^Respuesta del banco\./m)[0];
    const matches = [...optionPart.matchAll(/^([A-E])\.\s*/gm)];
    const options = matches.map((match, index) => clean(optionPart.slice(match.index + match[0].length, matches[index+1]?.index ?? optionPart.length)));
    const prompt = clean(optionPart.slice(0, matches[0]?.index ?? 0));
    const letters = matches.map(match => match[1]).join('');
    const explanationMatch = chunk.match(/Explicación original\.\s*([\s\S]*?)(?=\nProcedencia\.|\nCuestionario |\nÍtems por revisar\.|$)/);
    const referenceMatch = chunk.match(/Procedencia\.\s*([\s\S]*?)(?=\nÍtems por revisar\.|$)/);
    const reference = clean(referenceMatch?.[1] ?? file.title);
    const answer = answerLine ? options[answerLine[1].charCodeAt(0)-65] : null;
    const reason = !answerLine ? 'clave no verificable' :
      (visuals[file.id] ?? []).includes(number) ? 'incluye imagen o tabla' :
      !/^ABCDE$/.test(letters) || options.some(option => !option) || !prompt ? 'enunciado o alternativas incompletas' :
      !norm(answer).startsWith(norm(answerLine[2])) ? 'el texto de la clave difiere de la alternativa' :
      /(?:imagen|figura|tabla|radiograf[ií]a|electrocardiograma)\s+(?:siguiente|adjunta|a continuaci[oó]n)/i.test(prompt) ? 'requiere recurso visual' :
      null;
    if (reason) { summary.pending.push({number, reason}); continue; }
    const entryKey = fingerprint(prompt, options);
    const found = existing.get(entryKey);
    const ref = {bank:file.title, section:label, exam:null, questionNumber:null, compilationQuestionNumber:number, rawReference:reference, sourceUrl:file.url};
    if (found) {
      found.sourceMetadata.allReferences ??= [];
      if (!found.sourceMetadata.allReferences.some(item => item.bank === file.title && item.compilationQuestionNumber === number)) found.sourceMetadata.allReferences.push(ref);
      if (norm(found.answer) !== norm(answer)) {
        found.status = 'pending';
        found.pendingReason = 'Las fuentes presentan claves distintas para esta pregunta.';
        summary.pending.push({number, reason:'clave discrepante en duplicado'});
        continue;
      }
      found.clinicalThemes = [...new Set([...(found.clinicalThemes ?? [found.clinicalTheme]), theme])];
      summary.duplicates++;
      continue;
    }
    if (isReclassified) { summary.pending.push({number, reason:'recopilación reorganizada sin coincidencia exacta para cotejar'}); continue; }
    const id = `clinic_pediatria_${crypto.createHash('sha256').update(entryKey).digest('hex').slice(0,16)}`;
    const item = {id, moduleId:'clinical', kind:'clinical_single', status:'personal_use', version:'clinical-pediatria-v1', topic:'pediatria', clinicalPath:['Clínica','Pediatría',label,label], clinicalTheme:theme, conceptId:id, skillId:'clinical_question', title:'Pregunta de banco', prompt, options, answer, correctAnswers:[answer], level:1, explanation:clean(explanationMatch?.[1] ?? ''), sources:[reference], sourceMetadata:{internalId:id, shortCode:`CL-${String(++nextCode).padStart(3,'0')}`, bank:file.title, section:label, exam:null, questionNumber:null, specialty:'Pediatría', area:label, clinicalTheme:theme, compilationQuestionNumber:number, allReferences:[ref], answerKeySources:[file.title], analysisCategory:'Sin clasificar'}, variantFingerprint:id};
    bank.templates.push(item);
    existing.set(entryKey, item);
    summary.added++;
  }
  if (!bank.themes.some(item => item.id === theme)) bank.themes.push({id:theme,name:label});
  if (!folder.themeIds.includes(theme)) folder.themeIds.push(theme);
  report.push(summary);
}
fs.writeFileSync(bankPath, `${JSON.stringify(bank, null, 2)}\n`);
fs.writeFileSync(`${directory}/import-report.json`, `${JSON.stringify(report, null, 2)}\n`);
console.log(JSON.stringify(report, null, 2));
