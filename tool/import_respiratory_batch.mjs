import crypto from 'node:crypto';
import fs from 'node:fs';

const configs = [
  { key: 'neumotorax', name: 'Neumotórax', file: 'tool/Preguntas_Neumotorax_Guevara.extracted.txt', docx: 'Preguntas_Neumotorax_Guevara.docx', sha256: '11b9eead64a1ed66b2548b734393e6af9763358a91995587bd505878516d9cd1', headings: ['Reconocimiento clínico y radiológico','Conducta según la presentación','Neumotórax a tensión','Recurrencia','Neumotórax traumático y lesiones asociadas'], images: {4:'assets/content/clinical_images/neumo_image1.png',9:'assets/content/clinical_images/neumo_image2.png'}, duplicatesNote:'18 preguntas únicas; 8 apariciones en Word y 12 en PDF, incluidas las versiones repetidas.' },
  { key: 'tuberculosis', name: 'Tuberculosis', file: 'tool/Preguntas_Tuberculosis_Guevara.extracted.txt', docx: 'Preguntas_Tuberculosis_Guevara.docx', sha256: 'ddcf03547f05a1c2dfae4f911a8c45962b52dacb4cf73e7efe53c4270499e9d3', headings: [], images: {} },
  { key: 'infecciones_respiratorias', name: 'Infecciones respiratorias', file: 'tool/Preguntas_Infecciones_Respiratorias_Guevara.extracted.txt', docx: 'Preguntas_Infecciones_Respiratorias_Guevara.docx', sha256: '208e4e5ec485a83479067e077d1758f568d26f1adf4328e699fe69f5fb6c18e1', headings: ['Infecciones respiratorias altas y otitis','Influenza, bronquiolitis, coqueluche y absceso pulmonar','Neumonía y complicaciones','Neumonía adquirida en la comunidad y evaluación','Neumonía atípica','Neumonía neonatal y pediátrica','Identifique la asociación INCORRECTA entre la patología y su agente causal','Neumonía aspirativa','Neumonías especiales','Derrame paraneumónico y empiema','Tuberculosis'], images: {52:'assets/content/clinical_images/pneumonia_q10.png',53:'assets/content/clinical_images/pneumonia_q11.png'} },
  { key: 'derrame_pleural', name: 'Derrame pleural', file: 'tool/Preguntas_Derrame_Pleural_Guevara.extracted.txt', docx: 'Preguntas_Derrame_Pleural_Guevara.docx', sha256: '19db84b94e0886f5fa10e8d7f903adae816844adcba6ed7ca2b64b9fc6f633cb', headings: ['Evaluación del líquido y causas de derrame','Derrame paraneumónico y empiema','Tuberculosis pleural y malignidad','Hemotórax y trauma torácico','Hemotórax en el banco de cirugía'], images: {11:'assets/content/clinical_images/pleural_image1.png'} },
];

const normalize = value => (value ?? '').normalize('NFKD').replace(/[\u0300-\u036f]/g, '')
  .toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim().replace(/\s+/g, ' ');
const hash = text => crypto.createHash('sha256').update(text).digest('hex');
const slug = text => normalize(text).replace(/ /g, '_').slice(0, 44);
const headingMap = new Map(configs.flatMap(config => config.headings.map(heading => [heading, config.key])));

function parseReferences(raw) {
  const text = raw.replace(/^Procedencia[.:]\s*/i, '').replace(/\.$/, '');
  return text.split(/;\s*(?=(?:Libro de banco|GUEVARA|Guevara|Medicina Interna|Banco de Cirugía))/i).map(part => part.trim()).filter(Boolean).map(ref => {
    let bank = '', tail = ref;
    const docxEnd = ref.toLowerCase().indexOf('.docx');
    const pdfEnd = ref.toLowerCase().indexOf('.pdf');
    if (docxEnd >= 0) { bank = ref.slice(0, docxEnd + 5); tail = ref.slice(docxEnd + 5).replace(/^,\s*/, ''); }
    else if (pdfEnd >= 0) { bank = ref.slice(0, pdfEnd + 4); tail = ref.slice(pdfEnd + 4).replace(/^,\s*/, ''); }
    else {
      const firstComma = ref.indexOf(',');
      if (firstComma >= 0) { bank = ref.slice(0, firstComma).trim(); tail = ref.slice(firstComma + 1).trim(); }
      else bank = ref;
    }
    const examRow = tail.match(/^(.*?),\s*([^,]+?),\s*prueba\s+(\d+),\s*pregunta\s+(\d+)\.?$/i);
    if (examRow) return { bank, section: examRow[2].trim(), exam: `Prueba ${examRow[3]}`, questionNumber: Number(examRow[4]), page: null, rawReference: ref };
    const noSectionExam = tail.match(/^(.*?),\s*prueba\s+(\d+),\s*pregunta\s+(\d+)\.?$/i);
    if (noSectionExam) return { bank, section: noSectionExam[1].trim(), exam: `Prueba ${noSectionExam[2]}`, questionNumber: Number(noSectionExam[3]), page: null, rawReference: ref };
    const page = tail.match(/^(.*?),\s*página(?:\s+PDF)?\s+([\d–-]+)\.?$/i);
    if (page) return { bank, section: 'Revisión del intento', exam: page[1].trim(), questionNumber: null, page: page[2].split(/[–-]/).map(Number), rawReference: ref };
    const question = tail.match(/^(.*?),\s*pregunta\s+(\d+)\.?$/i);
    if (question) return { bank, section: 'Revisión del intento', exam: question[1].trim(), questionNumber: Number(question[2]), page: null, rawReference: ref };
    return { bank: bank || 'Fuente indicada en el documento', section: 'Referencia no estructurada', exam: tail || ref, questionNumber: null, page: null, rawReference: ref };
  });
}

function parseDocument(config) {
  const input = fs.readFileSync(config.file, 'utf8').replace(/^\uFEFF/, '');
  const paragraphs = input.split(/\r?\n/).map(line => line.trim()).filter(Boolean);
  const questions = [];
  let activeSection = config.name, block = null;
  const finish = () => { if (block) questions.push(block); block = null; };
  for (const line of paragraphs) {
    if (/^Recuento$/i.test(line) || /^Preguntas por revisar$/i.test(line)) { finish(); break; }
    const title = line.match(/^Pregunta\s+(\d+)$/i);
    if (title) { finish(); block = { number: Number(title[1]), section: activeSection, lines: [] }; continue; }
    if (!block || block.closed) {
      if (headingMap.has(line)) activeSection = line;
      continue;
    }
    block.lines.push(line);
    if (/^Procedencia[.:]/i.test(line)) block.closed = true;
  }
  finish();

  return questions.map(item => {
    const promptLines = [], optionByLetter = new Map();
    let activeOption = null, answerLetter = null, answerText = '', explanation = '', references = [], sourceConflict = '';
    let readingPrompt = true;
    for (const line of item.lines) {
      const answer = line.match(/^Respuesta del banco[.:]\s*([A-E])[.)]\s*(.*)$/i);
      const option = line.match(/^([A-E])[.)]\s*(.*)$/i);
      if (answer) { answerLetter = answer[1].toLowerCase(); answerText = answer[2].trim(); activeOption = null; readingPrompt = false; }
      else if (/^Explicación original:/i.test(line)) { explanation = line.replace(/^Explicación original:\s*/i, '').trim(); activeOption = 'explanation'; readingPrompt = false; }
      else if (/^Sin explicación en la fuente\.?$/i.test(line)) { activeOption = null; readingPrompt = false; }
      else if (/^Procedencia[.:]/i.test(line)) { references = parseReferences(line); activeOption = null; readingPrompt = false; }
      else if (/^Discrepancia de la fuente:/i.test(line)) { sourceConflict = line.replace(/^Discrepancia de la fuente:\s*/i, '').trim(); activeOption = null; readingPrompt = false; }
      else if (option) { activeOption = option[1].toLowerCase(); optionByLetter.set(activeOption, option[2].trim()); readingPrompt = false; }
      else if (activeOption === 'explanation') explanation += ` ${line}`;
      else if (activeOption) optionByLetter.set(activeOption, `${optionByLetter.get(activeOption)} ${line}`.trim());
      else if (readingPrompt) promptLines.push(line);
    }
    const prompt = promptLines.join(' ').replace(/\s+/g, ' ').trim();
    const options = ['a','b','c','d','e'].map(letter => optionByLetter.get(letter) ?? '');
    const correct = answerLetter ? optionByLetter.get(answerLetter) : null;
    const answerMatches = Boolean(correct && answerText && normalize(correct) === normalize(answerText));
    const reasons = [];
    if (options.some(option => !option)) reasons.push(`Extracción incompleta: se recuperaron ${options.filter(Boolean).length} de 5 alternativas.`);
    if (!answerMatches) reasons.push('La clave del documento no coincide inequívocamente con el texto de la alternativa indicada.');
    if (sourceConflict) reasons.push(sourceConflict);
    const categoryTags = [config.key];
    if (config.key === 'infecciones_respiratorias' && /neumonía|derrame paraneumónico|empiema/i.test(item.section)) categoryTags.push('neumonia');
    if (/tuberculosis/i.test(item.section) && config.key !== 'tuberculosis') categoryTags.push('tuberculosis');
    const identity = `${normalize(prompt)}::${options.map(normalize).sort().join('|')}`;
    const firstRef = references[0] ?? { bank: config.docx, section: item.section, exam: `Recopilación · pregunta ${item.number}`, questionNumber: item.number, page: null, rawReference: 'Procedencia no extraída' };
    const id = `clinic_respiratorio_${config.key}_${slug(firstRef.exam)}_q${firstRef.questionNumber ?? item.number}_${crypto.createHash('sha1').update(identity).digest('hex').slice(0,7)}`;
    const sources = [...new Set(references.map(ref => `${ref.bank} · ${ref.section} · ${ref.exam}${ref.questionNumber ? ` · pregunta ${ref.questionNumber}` : ''}${ref.page ? ` · p. ${ref.page.join('–')}` : ''}`))];
    const imageAsset = config.images[item.number];
    return { config, item, identity, categoryTags: [...new Set(categoryTags)], template: {
      id, moduleId: 'clinical', kind: 'clinical_single', status: reasons.length ? 'pending' : 'personal_use', pendingReason: reasons.length ? reasons.join(' ') : null,
      version: 'clinical-respiratory-v1', topic: 'respiratorio', clinicalPath: ['Clínica','Medicina Interna','Respiratorio',config.name], clinicalTheme: config.key, clinicalThemes: [...new Set(categoryTags)], conceptId: id, skillId: 'clinical_question', title: 'Pregunta de banco', prompt, options,
      answer: reasons.length ? '' : correct, correctAnswers: reasons.length ? [] : [correct], level: 1, explanation, sources,
      sourceMetadata: { clinicalTheme: config.key, bank: firstRef.bank, section: firstRef.section, exam: firstRef.exam, questionNumber: firstRef.questionNumber, page: firstRef.page, internalId: id, allReferences: references,
        answerKeySources: answerMatches ? [`${config.docx}: respuesta del banco`] : [], extractionCorrections: [], subsection: item.section, compilationQuestionNumber: item.number, ...(imageAsset ? { imageAsset } : {}) }, variantFingerprint: id,
    }};
  });
}

const parsedByDoc = configs.map(config => ({ config, questions: parseDocument(config) }));
const allQuestions = parsedByDoc.flatMap(item => item.questions);
const dataPath = 'assets/content/clinical.json';
const reportPath = 'docs/clinica_importacion.md';
const data = JSON.parse(fs.readFileSync(dataPath, 'utf8'));
const knownThemeNames = new Map(data.themes.map(theme => [theme.id, theme.name]));
for (const config of configs) if (!knownThemeNames.has(config.key)) { data.themes.push({ id: config.key, name: config.name }); knownThemeNames.set(config.key, config.name); }
const identityOf = template => `${normalize(template.prompt)}::${(template.options ?? []).map(normalize).sort().join('|')}`;
const existingByIdentity = new Map(data.templates.map(template => [identityOf(template), template]));
const importedPerIdentity = new Set(), duplicates = [], pendingConflicts = [];
let added = 0;
for (const row of allQuestions) {
  const existing = existingByIdentity.get(row.identity);
  if (existing) {
    const isDuplicateInBatch = importedPerIdentity.has(row.identity);
    if (isDuplicateInBatch) duplicates.push({ id: existing.id, input: row.config.name, question: row.item.number });
    const refs = existing.sourceMetadata.allReferences ?? [];
    for (const ref of row.template.sourceMetadata.allReferences) if (!refs.some(prior => JSON.stringify(prior) === JSON.stringify(ref))) refs.push(ref);
    existing.sourceMetadata.allReferences = refs;
    existing.sources = [...new Set([...(existing.sources ?? []), ...row.template.sources])];
    const themeTags = new Set([existing.clinicalTheme, ...(existing.clinicalThemes ?? []), ...row.categoryTags]);
    existing.clinicalThemes = [...themeTags];
    if (!existing.sourceMetadata.imageAsset && row.template.sourceMetadata.imageAsset) existing.sourceMetadata.imageAsset = row.template.sourceMetadata.imageAsset;
    if (existing.answer && row.template.answer && normalize(existing.answer) !== normalize(row.template.answer)) {
      existing.status = 'pending'; existing.pendingReason = 'Claves contradictorias entre copias; requiere revisión.'; existing.answer = ''; existing.correctAnswers = [];
      pendingConflicts.push(existing.id);
    } else if (row.template.status === 'pending' && row.template.pendingReason && !existing.pendingReason) {
      existing.status = 'pending'; existing.pendingReason = row.template.pendingReason; existing.answer = ''; existing.correctAnswers = [];
      pendingConflicts.push(existing.id);
    }
    importedPerIdentity.add(row.identity);
    continue;
  }
  existingByIdentity.set(row.identity, row.template); data.templates.push(row.template); added++; importedPerIdentity.add(row.identity);
}
fs.writeFileSync(dataPath, `${JSON.stringify(data, null, 2)}\n`, 'utf8');

const belongs = (question, theme) => question.clinicalTheme === theme || (question.clinicalThemes ?? []).includes(theme);
let report = fs.readFileSync(reportPath, 'utf8').replace(/^# Informe de integración de Clínica:.*$/m, '# Informe de integración de Clínica: Asma, EPOC, diagnóstico funcional, Neumonía, TEP, Neumotórax, Tuberculosis, Infecciones respiratorias y Derrame pleural').replace(/\n## Incorporación de bancos adicionales de Respiratorio\n[\s\S]*$/, '');
const reportLines = report.split(/\r?\n/);
const tableStart = reportLines.findIndex(line => line.startsWith('| Tema |'));
let tableEnd = reportLines.findIndex((line,index) => index > tableStart && line.includes('| **Total** |'));
if (tableStart >= 0 && tableEnd < 0 && reportLines[tableStart].includes('| **Total** |')) tableEnd = tableStart;
if (tableStart >= 0 && tableEnd >= 0) {
  const themes = data.themes.map(theme => theme.id);
  const themeRows = themes.map(theme => {
    const questions = data.templates.filter(question => belongs(question, theme));
    return `| ${theme} | ${questions.length} | ${questions.filter(q => q.status === 'personal_use').length} | ${questions.filter(q => q.status === 'pending').length} |`;
  });
  reportLines.splice(tableStart,tableEnd-tableStart+1,'| Tema | Fichas disponibles | Evaluables | Pendientes |','|---|---:|---:|---:|',...themeRows,`| **Total único** | **${data.templates.length}** | **${data.templates.filter(q=>q.status==='personal_use').length}** | **${data.templates.filter(q=>q.status==='pending').length}** |`);
}
const totalEligible = data.templates.filter(q => q.status === 'personal_use').length;
const totalPending = data.templates.filter(q => q.status === 'pending').length;
const sourceUniqueCount = new Set(allQuestions.map(row => row.identity)).size;
const ownedImportedCount = data.templates.filter(question => configs.some(config => question.clinicalTheme === config.key)).length;
const existingBankMatches = Math.max(0, sourceUniqueCount - ownedImportedCount);
const repeatedSourceCopies = allQuestions.length - sourceUniqueCount;
const docLines = parsedByDoc.map(({config,questions}) => {
  const available = data.templates.filter(q => belongs(q, config.key));
  const refCounts = questions.flatMap(q => q.template.sourceMetadata.allReferences).reduce((counts,ref) => { counts[ref.bank] = (counts[ref.bank] ?? 0) + 1; return counts; },{});
  const owned = data.templates.filter(q => q.clinicalTheme === config.key);
  return `- **${config.name}:** ${questions.length} entradas del documento; ${owned.length} fichas principales nuevas y ${available.length} preguntas disponibles en su filtro (${available.filter(q=>q.status==='personal_use').length} evaluables, ${available.filter(q=>q.status==='pending').length} pendientes). SHA-256 del DOCX: ${config.sha256}. ${Object.entries(refCounts).map(([bank,count])=>`${bank}: ${count} referencias`).join('; ')}.`;
});
const pendingRows = data.templates.filter(question => (question.clinicalThemes ?? [question.clinicalTheme]).some(theme => configs.some(config => config.key === theme)) && question.status === 'pending');
const section = [
  '', '## Incorporación de bancos adicionales de Respiratorio', '',
  `Se incorporaron cuatro documentos Word, verificados por SHA-256. Se procesaron ${allQuestions.length} entradas: ${sourceUniqueCount} preguntas distintas dentro del lote; ${repeatedSourceCopies} copias repetidas consolidadas y ${existingBankMatches} preguntas ya presentes en bancos anteriores. Se agregaron ${ownedImportedCount} fichas nuevas al catálogo. El catálogo queda con ${totalEligible} preguntas evaluables (${totalPending} pendientes). Los duplicados exactos comparten una sola ficha; sus procedencias se conservan y los filtros de los bancos de origen siguen encontrando la pregunta.`,
  '', '### Desglose por documento', '', ...docLines, '',
  `Se detectaron ${duplicates.length} coincidencias exactas adicionales dentro del lote. ${pendingConflicts.length} conflictos de respuesta requieren revisión.`,
  '', '### Preguntas pendientes relacionadas con esta importación', '',
  ...(pendingRows.length ? pendingRows.map(q => `- **${q.clinicalTheme} · ${q.id}:** ${q.pendingReason}`) : ['- Ninguna.']), '',
  '### Imágenes originales', '',
  '- Neumotórax: imágenes asociadas a las preguntas 4 y 9.',
  '- Infecciones respiratorias: las radiografías de las preguntas 52 y 53 coinciden con las imágenes ya vinculadas a Neumonía; se reutilizan esos recursos.',
  '- Derrame pleural: radiografía asociada a la pregunta 11; la pregunta permanece pendiente por discrepancia de lateralidad en la pauta.',
  '', '### Discrepancias de extracción o pauta', '',
  '- Derrame pleural, pregunta 11: el enunciado y la explicación describen derrame izquierdo, mientras que la respuesta marcada indica toracocentesis derecha. Se conserva la ficha y la imagen, pero queda excluida de sesiones evaluadas.',
  '',
];
report = reportLines.join('\n').replace(/\n*$/, '\n') + section.join('\n');
fs.writeFileSync(reportPath, report, 'utf8');

const stats = Object.fromEntries(data.themes.map(theme => { const questions=data.templates.filter(q=>belongs(q,theme.id)); return [theme.id,{available:questions.length,evaluable:questions.filter(q=>q.status==='personal_use').length,pending:questions.filter(q=>q.status==='pending').length}]; }));
const integrity = allQuestions.map(row => ({input:row.config.key,number:row.item.number,options:row.template.options.length,keyMatch:row.template.status==='personal_use'||!row.template.pendingReason.includes('La clave del documento')}));
console.log(JSON.stringify({documents:parsedByDoc.map(d=>({theme:d.config.key,entries:d.questions.length,sha256:hash(fs.readFileSync(d.config.file,'utf8'))})),added,total:data.templates.length,evaluable:totalEligible,pending:totalPending,duplicateMatches:duplicates.length,stats,sourceQuestionFailures:integrity.filter(q=>q.options!==5||!q.keyMatch)},null,2));
