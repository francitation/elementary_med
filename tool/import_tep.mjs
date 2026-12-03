import crypto from 'node:crypto';
import fs from 'node:fs';

const inputPath = 'tool/Preguntas_TEP_Guevara.extracted.txt';
const source = fs.readFileSync(inputPath, 'utf8').replace(/^\uFEFF/, '');
const lines = source.split(/\r?\n/).map(line => line.trim()).filter(Boolean);
const normalize = value => value.normalize('NFKD').replace(/[\u0300-\u036f]/g, '')
  .toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim().replace(/\s+/g, ' ');
const sha = value => crypto.createHash('sha256').update(value).digest('hex');
const slug = value => normalize(value).replace(/ /g, '_').slice(0, 48);
const sourceSha = sha(source);
const originalDocxSha = 'f8a55936efa8a81e9a46186303d96646a47ed2ef41bbae067d8fcc968b8536ce';

const blocks = [];
let section = 'Tromboembolismo pulmonar';
let block;
for (const line of lines) {
  const heading = line.match(/^Pregunta\s+(\d+)$/i);
  if (heading) {
    if (block) blocks.push(block);
    block = { number: Number(heading[1]), section, lines: [] };
  } else if (block && !/^Recuento$/i.test(line)) {
    if (/^\d+ preguntas únicas/i.test(line)) break;
    if (!/^(Sospecha clínica y diagnóstico por imágenes|Probabilidad clínica y dímero D|TEP con inestabilidad hemodinámica|Tratamiento y seguimiento|Trombosis venosa profunda y prevención de TEP)$/i.test(line)) block.lines.push(line);
    else section = line;
  }
}
if (block) blocks.push(block);

function parseReferences(raw) {
  return raw.replace(/^Procedencia:\s*/i, '').split(/;\s*(?=(?:Libro de banco|GUEVARA))/i)
    .map(value => value.trim()).map(ref => {
      const docx = ref.match(/^Libro de banco de preguntas MEDICINA INTERNA\(3\)\.docx,\s*(.*?),\s*prueba\s+(\d+),\s*pregunta\s+(\d+)/i);
      if (docx) return { bank: 'Libro de banco de preguntas MEDICINA INTERNA(3).docx', section: docx[1].trim(), exam: `Prueba ${docx[2]}`, questionNumber: Number(docx[3]), page: null };
      const pdf = ref.match(/^GUEVARA 100% REAL FULL NO FAKE\(2\)\.pdf,\s*(.*?),\s*página PDF\s+([\d–-]+)/i);
      if (pdf) return { bank: 'GUEVARA 100% REAL FULL NO FAKE(2).pdf', section: 'Revisión del intento', exam: pdf[1].trim(), questionNumber: null, page: pdf[2].split(/[–-]/).map(Number) };
      return null;
    }).filter(Boolean);
}

const questions = blocks.map(item => {
  const promptLines = [], optionsByLetter = new Map();
  let active = null, answerLetter = null, answerText = '', explanation = '', references = [], readingPrompt = true;
  for (const line of item.lines) {
    const answer = line.match(/^Respuesta del banco:\s*([A-E])[.)]\s*(.*)$/i);
    const option = line.match(/^([A-E])[.)]\s*(.*)$/i);
    if (answer) { answerLetter = answer[1].toLowerCase(); answerText = answer[2].trim(); active = null; readingPrompt = false; }
    else if (/^Explicación original:/i.test(line)) { explanation = line.replace(/^Explicación original:\s*/i, '').trim(); active = 'explanation'; readingPrompt = false; }
    else if (/^Procedencia:/i.test(line)) { references = parseReferences(line); active = null; readingPrompt = false; }
    else if (option) { active = option[1].toLowerCase(); optionsByLetter.set(active, option[2].trim()); readingPrompt = false; }
    else if (active === 'explanation') explanation += ` ${line}`;
    else if (active) optionsByLetter.set(active, `${optionsByLetter.get(active)} ${line}`.trim());
    else if (readingPrompt) promptLines.push(line);
  }
  let prompt = promptLines.join(' ').replace(/\s+/g, ' ').trim();
  const corrections = [];
  for (const [pattern, replacement] of [[/díasdespués/gi, 'días después'], [/másadecuada/gi, 'más adecuada'], [/quese/gi, 'que se'], [/taquipneade/gi, 'taquipnea de'], [/examenmás/gi, 'examen más'], [/estudio(?:de|del)este/gi, 'estudio de este']]) {
    if (pattern.test(prompt)) { prompt = prompt.replace(pattern, replacement); corrections.push(`unión de palabras por extracción: ${pattern.source}`); }
  }
  const options = ['a','b','c','d','e'].map(letter => optionsByLetter.get(letter) ?? '');
  const correct = answerLetter ? optionsByLetter.get(answerLetter) : null;
  const keyVerified = Boolean(correct && answerText && normalize(correct) === normalize(answerText));
  const pendingReason = options.some(option => !option) ? `Extracción incompleta: se recuperaron ${options.filter(Boolean).length} de 5 alternativas.`
    : !keyVerified ? 'La respuesta transcrita no coincide inequívocamente con la alternativa marcada.' : null;
  const refs = references;
  const identity = `${normalize(prompt)}::${options.map(normalize).sort().join('|')}`;
  const first = refs[0] ?? { bank: 'Preguntas_Tromboembolismo_Pulmonar_Guevara.docx', section: item.section, exam: `Recopilación · pregunta ${item.number}`, questionNumber: item.number, page: null };
  const id = `clinic_respiratorio_tep_${slug(first.exam)}_q${first.questionNumber ?? item.number}_${crypto.createHash('sha1').update(identity).digest('hex').slice(0,7)}`;
  const sources = [...new Set(refs.map(ref => `${ref.bank} · ${ref.section} · ${ref.exam}${ref.questionNumber ? ` · pregunta ${ref.questionNumber}` : ''}${ref.page ? ` · p. ${ref.page.join('–')}` : ''}`))];
  return { item, identity, template: {
    id, moduleId: 'clinical', kind: 'clinical_single', status: pendingReason ? 'pending' : 'personal_use', pendingReason,
    version: 'clinical-respiratory-v1', topic: 'respiratorio', clinicalPath: ['Clínica','Medicina Interna','Respiratorio','TEP'], clinicalTheme: 'tep', conceptId: id, skillId: 'clinical_question', title: 'Pregunta de banco', prompt, options,
    answer: pendingReason ? '' : correct, correctAnswers: pendingReason ? [] : [correct], level: 1, explanation, sources,
    sourceMetadata: { clinicalTheme: 'tep', bank: first.bank, section: first.section, exam: first.exam, questionNumber: first.questionNumber, page: first.page, internalId: id, allReferences: refs,
      answerKeySources: keyVerified ? ['Preguntas_Tromboembolismo_Pulmonar_Guevara.docx: respuesta del banco'] : [], extractionCorrections: corrections, subsection: item.section, compilationQuestionNumber: item.number }, variantFingerprint: id,
  }};
});

const dataPath = 'assets/content/clinical.json';
const reportPath = 'docs/clinica_importacion.md';
const data = JSON.parse(fs.readFileSync(dataPath, 'utf8'));
const priorTemplates = data.templates;
const identityOf = template => `${normalize(template.prompt)}::${(template.options ?? []).map(normalize).sort().join('|')}`;
const identities = new Map(priorTemplates.map(template => [identityOf(template), template]));
const added = [], duplicateRecords = [];
const seenInSource = new Set();
for (const row of questions) {
  const existing = identities.get(row.identity);
  if (existing) {
    if (seenInSource.has(row.identity)) duplicateRecords.push({ id: existing.id, number: row.item.number });
    const refs = existing.sourceMetadata.allReferences ?? [];
    existing.sourceMetadata.allReferences = [...refs, ...row.template.sourceMetadata.allReferences.filter(ref => !refs.some(old => JSON.stringify(old) === JSON.stringify(ref)))];
    existing.sources = [...new Set([...(existing.sources ?? []), ...row.template.sources])];
    const oldAnswer = normalize(existing.answer ?? ''), newAnswer = normalize(row.template.answer ?? '');
    if (oldAnswer && newAnswer && oldAnswer !== newAnswer) { existing.status = 'pending'; existing.pendingReason = 'Claves contradictorias entre copias; requiere revisión.'; existing.answer = ''; existing.correctAnswers = []; }
    seenInSource.add(row.identity);
    continue;
  }
  identities.set(row.identity, row.template); added.push(row.template); seenInSource.add(row.identity);
}
data.templates = [...priorTemplates, ...added];
if (!data.themes.some(theme => theme.id === 'tep')) data.themes.push({ id: 'tep', name: 'TEP y TVP' });
fs.writeFileSync(dataPath, `${JSON.stringify(data, null, 2)}\n`, 'utf8');

let report = fs.readFileSync(reportPath, 'utf8');
report = report.replace(/^# Informe de integración de Clínica:.*$/m, '# Informe de integración de Clínica: Asma, EPOC, diagnóstico funcional, Neumonía y TEP');
const rows = data.templates.filter(q => q.clinicalTheme === 'tep');
const pending = rows.filter(q => q.status === 'pending');
const reportSection = [
  '', '## Incorporación de TEP', '',
  `Fuente: Preguntas_Tromboembolismo_Pulmonar_Guevara.docx; SHA-256 del DOCX: ${originalDocxSha}; SHA-256 de la extracción: ${sourceSha}.`,
  `Se procesaron ${blocks.length} entradas del documento y se incorporaron ${rows.length} fichas únicas de TEP/TVP: ${rows.length - pending.length} evaluables y ${pending.length} pendientes.`,
  `${duplicateRecords.length ? `Se consolidaron ${duplicateRecords.length} copias exactas conservando sus referencias.` : 'No se detectaron copias exactas con el mismo enunciado y conjunto de alternativas.'} El documento declara 8 apariciones en Word y 16 en PDF, incluidas repeticiones.`,
  `Distribución de las referencias importadas: ${questions.reduce((n,q)=>n+q.template.sourceMetadata.allReferences.filter(ref=>ref.bank.startsWith('Libro')).length,0)} del banco DOCX y ${questions.reduce((n,q)=>n+q.template.sourceMetadata.allReferences.filter(ref=>ref.bank.startsWith('GUEVARA')).length,0)} del PDF.`,
  '', '### Fichas pendientes', '', ...(pending.length ? pending.map(q => `- Pregunta de recopilación ${q.sourceMetadata.compilationQuestionNumber}: ${q.pendingReason}`) : ['- Ninguna.']),
  '', '### Copias consolidadas', '', ...(duplicateRecords.length ? duplicateRecords.map(q => `- Pregunta de recopilación ${q.number}: agregada como referencia a ${q.id}.`) : ['- Ninguna.']), '',
];
report = report.replace(/\n## Incorporación de TEP\n[\s\S]*$/, '');
const reportLines = report.split(/\r?\n/);
const start = reportLines.findIndex(line => line.startsWith('| Tema |'));
let end = reportLines.findIndex((line,index) => index > start && line.includes('| **Total** |'));
if (start >= 0 && end < 0 && reportLines[start].includes('| **Total** |')) end = start;
if (start >= 0 && end >= 0) {
  const byTheme = new Map();
  for (const q of data.templates) for (const theme of new Set([q.clinicalTheme, ...(q.clinicalThemes ?? [])])) { const c = byTheme.get(theme) ?? {all:0,eligible:0,pending:0}; c.all++; c[q.status==='personal_use'?'eligible':'pending']++; byTheme.set(theme,c); }
  reportLines.splice(start,end-start+1,'| Tema | Fichas únicas | Evaluables | Pendientes |','|---|---:|---:|---:|',...[...byTheme].map(([theme,c])=>`| ${theme} | ${c.all} | ${c.eligible} | ${c.pending} |`),`| **Total** | **${data.templates.length}** | **${data.templates.filter(q=>q.status==='personal_use').length}** | **${data.templates.filter(q=>q.status==='pending').length}** |`);
}
report = reportLines.join('\n').replace(/\n*$/,'\n') + reportSection.join('\n');
fs.writeFileSync(reportPath, report, 'utf8');
console.log(JSON.stringify({sourceSha256:sourceSha,parsed:blocks.length,rows:rows.length,added:added.length,evaluable:rows.length-pending.length,pending:pending.length,duplicates:duplicateRecords,total:data.templates.length,totalEligible:data.templates.filter(q=>q.status==='personal_use').length},null,2));
