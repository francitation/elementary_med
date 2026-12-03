import crypto from 'node:crypto';
import fs from 'node:fs';

const [extractPath = 'tool/Preguntas_Neumonia_Guevara.extracted.txt'] = process.argv.slice(2);
const input = fs.readFileSync(extractPath, 'utf8').replace(/^\uFEFF/, '');
const paragraphs = input.split(/\r?\n/).map(line => line.trim()).filter(Boolean);
const normalize = value => value.normalize('NFKD').replace(/[\u0300-\u036f]/g, '')
  .toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim().replace(/\s+/g, ' ');
const sha = value => crypto.createHash('sha256').update(value).digest('hex');
const originalDocxSha256 = 'fc803a7e457c009795d6c161a944dc2a4bda56d894aa1ff10ce698fabefaed8f';
const slug = value => normalize(value).replace(/ /g, '_').slice(0, 58);
const themeName = new Map([
  ['neumonia', 'Neumonía'],
]);
const sectionHeadings = new Set([
  'Neumonía adquirida en la comunidad y evaluación', 'Neumonía atípica',
  'Neumonía neonatal y pediátrica', 'Neumonía aspirativa',
  'Neumonías especiales', 'Derrame paraneumónico y empiema',
]);
const questionBlocks = [];
let currentSection = 'Neumonía';
let block = null;
for (const line of paragraphs) {
  if (sectionHeadings.has(line)) currentSection = line;
  const heading = line.match(/^Pregunta\s+(\d+)$/i);
  if (heading) {
    if (block) questionBlocks.push(block);
    block = { number: Number(heading[1]), section: currentSection, lines: [] };
  } else if (block) block.lines.push(line);
}
if (block) questionBlocks.push(block);

function parseReference(raw) {
  const value = raw.trim().replace(/^Procedencia:\s*/i, '');
  const refs = value.split(/;\s*(?=(?:Libro de banco|GUEVARA))/i).map(part => part.trim());
  return refs.map(ref => {
    const docx = ref.match(/^Libro de banco de preguntas MEDICINA INTERNA\(3\)\.docx,\s*(.*?),\s*prueba\s+(\d+),\s*pregunta\s+(\d+)/i);
    if (docx) return {
      bank: 'Libro de banco de preguntas MEDICINA INTERNA(3).docx',
      section: docx[1].trim(), exam: `Prueba ${docx[2]}`,
      questionNumber: Number(docx[3]), page: null,
    };
    const pdf = ref.match(/^GUEVARA 100% REAL FULL NO FAKE\(2\)\.pdf,\s*(.*?),\s*página PDF\s+([\d–-]+)/i);
    if (pdf) return {
      bank: 'GUEVARA 100% REAL FULL NO FAKE(2).pdf',
      section: 'Revisión del intento', exam: pdf[1].trim(),
      questionNumber: null,
      page: pdf[2].split(/[–-]/).map(Number),
    };
    return null;
  }).filter(Boolean);
}

const questions = questionBlocks.map(item => {
  const promptLines = [];
  const optionMap = new Map();
  let activeOption = null;
  let answer = null;
  let answerLetter = null;
  let explanation = '';
  let references = [];
  let section = item.section;
  let readingPrompt = true;
  for (const line of item.lines) {
    const option = line.match(/^([A-E])[.)]\s*(.*)$/i);
    const answerLine = line.match(/^Respuesta del banco:\s*([A-E])[.)]\s*(.*)$/i);
    if (answerLine) {
      answerLetter = answerLine[1].toLowerCase();
      answer = answerLine[2].trim();
      activeOption = null;
      readingPrompt = false;
    } else if (/^Explicación original:/i.test(line)) {
      explanation = line.replace(/^Explicación original:\s*/i, '').trim();
      activeOption = null;
      readingPrompt = false;
    } else if (/^Procedencia:/i.test(line)) {
      references = parseReference(line);
      activeOption = null;
      readingPrompt = false;
    } else if (option) {
      readingPrompt = false;
      activeOption = option[1].toLowerCase();
      optionMap.set(activeOption, option[2].trim());
    } else if (activeOption) {
      optionMap.set(activeOption, `${optionMap.get(activeOption)} ${line}`.trim());
    } else if (readingPrompt) {
      promptLines.push(line);
    }
  }
  const prompt = promptLines.join(' ').replace(/\s+/g, ' ').trim();
  const options = ['a', 'b', 'c', 'd', 'e'].map(key => optionMap.get(key)).filter(Boolean);
  const correct = answerLetter ? optionMap.get(answerLetter) : null;
  const keyFromSource = correct && answer && normalize(correct) === normalize(answer);
  const sourceRefs = references.length ? references : [{
    bank: 'Preguntas_Neumonia_Guevara.docx', section: item.section,
    exam: `Recopilación · pregunta ${item.number}`, questionNumber: item.number, page: null,
  }];
  const identity = `${normalize(prompt)}::${options.map(normalize).sort().join('|')}`;
  const imageAsset = item.number === 10
    ? 'assets/content/clinical_images/pneumonia_q10.png'
    : item.number === 11
      ? 'assets/content/clinical_images/pneumonia_q11.png'
      : null;
  const id = `clinic_respiratorio_neumonia_${slug(sourceRefs[0].exam)}_q${sourceRefs[0].questionNumber ?? item.number}_${crypto.createHash('sha1').update(identity).digest('hex').slice(0, 7)}`;
  const missing = options.length !== 5 || options.some(option => !option.trim());
  const pendingReason = missing ? `Extracción incompleta: se recuperaron ${options.length} de 5 alternativas.`
    : !keyFromSource ? 'La respuesta transcrita no coincide inequívocamente con la alternativa marcada.' : null;
  const sources = [...new Set(sourceRefs.map(ref => `${ref.bank} · ${ref.section} · ${ref.exam}${ref.questionNumber ? ` · pregunta ${ref.questionNumber}` : ''}${ref.page ? ` · p. ${Array.isArray(ref.page) ? ref.page.join('–') : ref.page}` : ''}`))];
  return {
    identity, template: {
      id, moduleId: 'clinical', kind: 'clinical_single',
      status: pendingReason ? 'pending' : 'personal_use', pendingReason,
      version: 'clinical-respiratory-v1', topic: 'respiratorio',
      clinicalPath: ['Clínica', 'Medicina Interna', 'Respiratorio', 'Neumonía'],
      clinicalTheme: 'neumonia', conceptId: id, skillId: 'clinical_question',
      title: 'Pregunta de banco', prompt, options,
      answer: pendingReason ? '' : correct,
      correctAnswers: pendingReason ? [] : [correct],
      level: 1, explanation, sources,
      sourceMetadata: {
        clinicalTheme: 'neumonia', bank: sourceRefs[0].bank,
        section: sourceRefs[0].section, exam: sourceRefs[0].exam,
        questionNumber: sourceRefs[0].questionNumber,
        page: sourceRefs[0].page, internalId: id, allReferences: sourceRefs,
        answerKeySources: keyFromSource ? ['Preguntas_Neumonia_Guevara.docx: respuesta del banco'] : [],
        extractionCorrections: [], subsection: item.section,
        compilationQuestionNumber: item.number,
        ...(imageAsset ? { imageAsset } : {}),
      },
      variantFingerprint: id,
    },
  };
});

const existingPath = 'assets/content/clinical.json';
const reportPath = 'docs/clinica_importacion.md';
const data = JSON.parse(fs.readFileSync(existingPath, 'utf8'));
const oldTemplates = data.templates;
const byIdentity = new Map();
const identityOf = template => `${normalize(template.prompt)}::${(template.options ?? []).map(normalize).sort().join('|')}`;
for (const template of oldTemplates) byIdentity.set(identityOf(template), template);
const importedUnique = [];
const duplicates = [];
for (const row of questions) {
  const found = byIdentity.get(row.identity);
  if (found) {
    const importedPreviously = found.clinicalTheme === 'neumonia';
    const refs = found.sourceMetadata.allReferences ?? [];
    const incoming = row.template.sourceMetadata.allReferences;
    const newRefs = incoming.filter(ref => !refs.some(old => JSON.stringify(old) === JSON.stringify(ref)));
    found.sourceMetadata.allReferences = [...refs, ...newRefs];
    const imageAsset = row.template.sourceMetadata.imageAsset;
    if (imageAsset) found.sourceMetadata.imageAsset = imageAsset;
    found.sourceMetadata.compilationQuestionNumber ??= row.template.sourceMetadata.compilationQuestionNumber;
    found.sources = [...new Set([...(found.sources ?? []), ...row.template.sources])];
    if (found.answer && row.template.answer && normalize(found.answer) !== normalize(row.template.answer)) {
      found.status = 'pending';
      found.pendingReason = 'Claves de respuesta contradictorias entre bancos; requiere revisión.';
      found.answer = '';
      found.correctAnswers = [];
    }
    if (!importedPreviously) duplicates.push({ id: found.id, importedQuestion: row.template.sourceMetadata.questionNumber, refs: newRefs.length });
    continue;
  }
  byIdentity.set(row.identity, row.template);
  importedUnique.push(row.template);
}
data.templates = [...oldTemplates, ...importedUnique];
if (!data.themes.some(theme => theme.id === 'neumonia')) data.themes.push({ id: 'neumonia', name: themeName.get('neumonia') });
fs.writeFileSync(existingPath, `${JSON.stringify(data, null, 2)}\n`, 'utf8');

const report = fs.readFileSync(reportPath, 'utf8');
const priorReport = report.replace(/^# Informe de integración de Clínica:.*$/m, '# Informe de integración de Clínica: Asma, EPOC, diagnóstico funcional y Neumonía');
const pneumoniaRows = data.templates.filter(q => q.clinicalTheme === 'neumonia');
const pending = pneumoniaRows.filter(q => q.status === 'pending');
const eligible = pneumoniaRows.filter(q => q.status === 'personal_use');
const oldLines = priorReport.split(/\r?\n/);
const tableStart = oldLines.findIndex(line => line.startsWith('| Tema |'));
const tableEnd = oldLines.findIndex((line, index) => index > tableStart && line.startsWith('| **Total** |'));
const active = data.templates;
const byTheme = new Map();
for (const q of active) {
  const item = byTheme.get(q.clinicalTheme) ?? { all: 0, eligible: 0, pending: 0 };
  item.all++; item[q.status === 'personal_use' ? 'eligible' : 'pending']++;
  byTheme.set(q.clinicalTheme, item);
}
const themeLines = [...byTheme].map(([id, count]) => `| ${id} | ${count.all} | ${count.eligible} | ${count.pending} |`);
const newTable = [
  '| Tema | Fichas únicas | Evaluables | Pendientes |',
  '|---|---:|---:|---:|',
  ...themeLines,
  `| **Total** | **${active.length}** | **${active.filter(q => q.status === 'personal_use').length}** | **${active.filter(q => q.status === 'pending').length}** |`,
];
if (tableStart >= 0 && tableEnd >= 0) oldLines.splice(tableStart, tableEnd - tableStart + 1, ...newTable);
const updated = oldLines.join('\n').replace(/\n*$/, '\n')
  .replace('Entradas fuente detectadas: 74;', 'En la importación original de Asma/EPOC se detectaron 74 entradas fuente;')
  .replace('## Procedencias\n', '## Procedencias de la importación original de Asma/EPOC\n');
const reportWithoutPreviousPneumoniaSection = updated.split('\n## Incorporación de Neumonía\n')[0];
const section = [
  '', '## Incorporación de Neumonía', '',
  'Fuente: Preguntas_Neumonia_Guevara.docx; SHA-256 del DOCX: ' + originalDocxSha256 + '; SHA-256 de la extracción de texto: ' + sha(input) + '.',
  `Se analizaron ${questions.length} preguntas; hay ${pneumoniaRows.length} fichas de Neumonía en el catálogo (${eligible.length} evaluables y ${pending.length} pendientes). ${duplicates.length} coincidían con preguntas previas de otros temas.`,
  `El documento atribuye ${questions.reduce((n,q) => n + (q.template.sourceMetadata.allReferences.filter(r => r.bank.startsWith('Libro')).length),0)} referencias al banco DOCX y ${questions.reduce((n,q) => n + (q.template.sourceMetadata.allReferences.filter(r => r.bank.startsWith('GUEVARA')).length),0)} al PDF. Las copias exactas se consolidan manteniendo todas sus referencias.`,
  'Se detectó 1 pregunta repetida entre dos pruebas del PDF y se consolidó en una ficha con ambas páginas de procedencia.',
  'Se extrajeron y vincularon las dos radiografías incluidas en el documento con sus preguntas correspondientes.',
  '', '### Fichas pendientes', '',
  ...(pending.length ? pending.map(q => `- ${q.sourceMetadata.exam}, pregunta ${q.sourceMetadata.questionNumber}: ${q.pendingReason}`) : ['- Ninguna.']),
  '', '### Duplicados con preguntas del banco existente', '',
  ...(duplicates.length ? duplicates.map(q => `- ${q.id}: se incorporaron ${q.refs} referencia(s) nuevas.`) : ['- Ninguno.']), '',
];
fs.writeFileSync(reportPath, reportWithoutPreviousPneumoniaSection + section.join('\n'), 'utf8');
console.log(JSON.stringify({sourceSha256: sha(input), documentQuestions: questions.length, added: importedUnique.length, evaluable: eligible.length, pending: pending.length, matchedDuplicates: duplicates.length, total: data.templates.length, totalEligible: data.templates.filter(q => q.status === 'personal_use').length}, null, 2));
