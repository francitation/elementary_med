import crypto from 'node:crypto';
import fs from 'node:fs';

const bankPath = 'assets/content/clinical.json';
const outputPath = 'docs/importacion_bancos_28nov.md';
const bank = JSON.parse(fs.readFileSync(bankPath, 'utf8'));
const sources = [
  {
    base: 'urologia',
    file: 'Urologia_del_adulto_Guevara.docx',
    driveId: '1vn4zbU_YkNnwh_LLtdjWlnmMphHYHFee',
    folderId: 'urologia',
    parentFolderId: 'cirugia',
    name: 'Urología',
    specialty: 'Cirugía',
  },
  {
    base: 'salud_publica',
    file: 'Salud_publica_Guevara.docx',
    driveId: '1UaA39nHVRrchXNJ0N3nU5wDqMCswY_n9',
    folderId: 'salud_publica',
    name: 'Salud pública',
    specialty: 'Salud pública',
  },
  {
    base: 'psiquiatria',
    file: 'Psiquiatria_Guevara.docx',
    driveId: '1PU2cXGg41E3_ixWMSzod-WXyncTWE9yd',
    folderId: 'psiquiatria',
    name: 'Psiquiatría',
    specialty: 'Psiquiatría',
  },
  {
    base: 'geriatria',
    file: 'Geriatria_Guevara.docx',
    driveId: '1yEf-56rosULXlAJjeBIxjnV4UUHeIG-u',
    folderId: 'geriatria',
    name: 'Geriatría',
    specialty: 'Geriatría',
  },
  {
    base: 'epidemiologia',
    file: 'Epidemiologia_Guevara.docx',
    driveId: '19SUU98wSsRZOdz-UNazVftCwI1lFR5sg',
    folderId: 'salud_publica',
    name: 'Salud pública',
    specialty: 'Salud pública',
  },
];

const clean = value => value.replace(/\s+/g, ' ').trim();
const normalize = value => clean(value)
  .normalize('NFKD')
  .replace(/[\u0300-\u036f]/g, '')
  .toLowerCase()
  .replace(/[^a-z0-9]+/g, ' ')
  .trim()
  .replace(/\s+/g, ' ');
const slug = value => normalize(value).replace(/ /g, '_');
const signature = question =>
  `${normalize(question.prompt)}|${question.options.map(normalize).sort().join('|')}`;

const themeAliases = new Map([
  ['salud_publica|sistema de salud chileno y aps', 'salud_publica_sistema_de_salud_chileno'],
  ['epidemiologia|bioestadistica', 'salud_publica_bioestadistica'],
  ['epidemiologia|diseno de estudios y sesgos', 'salud_publica_diseno_de_estudios'],
  ['epidemiologia|pruebas diagnosticas y tamizaje', 'salud_publica_pruebas_diagnosticas'],
  ['epidemiologia|medidas de frecuencia y asociacion', 'salud_publica_medidas_de_frecuencia_y_asociacion'],
  ['urologia|hematuria y tumores urinarios', 'urologia_hematuria'],
  ['urologia|litiasis y colico renal', 'urologia_urolitiasis'],
  ['urologia|oncologia prostatica', 'urologia_cancer_de_prostata'],
  ['urologia|prostata y sintomas urinarios bajos', 'urologia_hiperplasia_prostatica_benigna'],
  ['urologia|trauma y obstruccion urinaria', 'cirugia_urologia_quirurgica'],
  ['psiquiatria|psicosis', 'psiquiatria_psicosis'],
  ['psiquiatria|trastorno bipolar', 'psiquiatria_trastorno_bipolar'],
  ['psiquiatria|trastornos por consumo de alcohol', 'psiquiatria_trastornos_por_consumo_de_alcohol'],
  ['geriatria|depresion', 'geriatria_depresion'],
  ['geriatria|lesiones por presion', 'geriatria_lesiones_por_presion'],
]);

const classify = (prompt, answer) => {
  const text = normalize(`${prompt} ${answer}`);
  if (/complicacion|efecto adverso|secuela|toxicidad/.test(text)) return 'Complicaciones';
  if (/seguimiento|control posterior|repetir el examen|control en \d|reevaluar/.test(text)) return 'Seguimiento';
  if (/prevencion|prevenir|profilaxis|vacun|tamizaje poblacional|promocion de salud/.test(text)) return 'Prevención y salud pública';
  if (/tratamiento|manejo|conducta|terapia|tratar|indicar|iniciar|administrar|farmaco de eleccion|antibioticoterapia/.test(text)) return 'Tratamiento';
  if (/diagnostico|confirmar|criterio|examen mas adecuado|prueba diagnostica|sensibilidad|especificidad|gold standard|tamizaje|test de/.test(text)) return 'Criterios y confirmación diagnóstica';
  if (/mecanismo|etiologia|definicion|se define|se caracteriza|factor de riesgo|causa mas frecuente|que es|corresponde a/.test(text)) return 'Definiciones y mecanismos básicos';
  return 'Sin clasificar';
};

function optionMarkersBeforeAnswer(block) {
  const answerStart = block.search(/^(?:Respuesta del banco\.|Respuesta correcta\.|Respuesta explícita en la fuente\.|Respuesta explicita en la fuente\.|Respuesta no verificable en la fuente\.|Explicación original\.|Explicacion original\.|Tema:|Subtema:|Procedencia\.)/m);
  const beforeAnswer = block.slice(0, answerStart < 0 ? undefined : answerStart);
  const markerRegex = /(?:^|\s)([A-Ea-e])[.)]\s+/g;
  const candidates = [...beforeAnswer.matchAll(markerRegex)].map(match => ({
    letter: match[1].toUpperCase(),
    start: match.index + match[0].lastIndexOf(match[1]),
    end: match.index + match[0].length,
  }));
  for (let i = 0; i < candidates.length; i++) {
    if (candidates[i].letter !== 'A') continue;
    const sequence = [candidates[i]];
    let cursor = candidates[i].end;
    for (const letter of ['B', 'C', 'D', 'E']) {
      const next = candidates.find((candidate, index) =>
        index > i && candidate.start >= cursor && candidate.letter === letter,
      );
      if (!next) break;
      sequence.push(next);
      cursor = next.end;
    }
    if (sequence.length === 5) {
      return {
        beforeAnswer,
        markers: sequence,
        prompt: clean(beforeAnswer.slice(0, sequence[0].start)),
        options: sequence.map((marker, index) => clean(
          beforeAnswer.slice(marker.end, sequence[index + 1]?.start ?? beforeAnswer.length),
        )),
      };
    }
  }
  return { beforeAnswer, markers: [], prompt: clean(beforeAnswer), options: [] };
}

function parseAnswer(block, options) {
  const answerLine = block.match(/^Respuesta del banco\.\s*(.*)$/m);
  if (answerLine) {
    const marked = answerLine[1].match(/^([A-E])(?:\.\s*(.*))?$/);
    if (!marked) return { answer: null, reason: 'clave no verificable en el documento' };
    const answer = options[marked[1].charCodeAt(0) - 65];
    if (!answer) return { answer: null, reason: 'la letra de la clave apunta a una alternativa ausente' };
    return { answer, reason: null };
  }
  const explicit = block.match(/^Respuesta explícita en la fuente\.\s*(.*)$/m) ??
    block.match(/^Respuesta explicita en la fuente\.\s*(.*)$/m);
  if (explicit) {
    const text = normalize(explicit[1]);
    const exact = options.filter(option => normalize(option) === text);
    if (exact.length === 1) return { answer: exact[0], reason: null };
    const prefixes = options.filter(option => normalize(option).startsWith(text) && text.length >= 20);
    if (prefixes.length === 1) return { answer: prefixes[0], reason: null };
    return { answer: null, reason: 'la respuesta explícita quedó incompleta o coincide con más de una alternativa' };
  }
  if (/^Respuesta no verificable en la fuente\./m.test(block)) {
    return { answer: null, reason: 'el documento declara la clave no verificable' };
  }
  return { answer: null, reason: 'no se encontró clave' };
}

function referenceFor(source, n, section, rawReference) {
  return {
    bank: source.file,
    section,
    exam: null,
    questionNumber: null,
    compilationQuestionNumber: n,
    rawReference,
    sourceUrl: `https://docs.google.com/document/d/${source.driveId}/edit`,
  };
}

function ensureTheme(source, subtheme) {
  const folderId = source.parentFolderId ?? source.folderId;
  const folder = bank.folders.find(item => item.id === folderId);
  if (!folder) throw new Error(`No existe la carpeta ${folderId}`);
  let targetThemeId = themeAliases.get(`${source.base}|${normalize(subtheme)}`);
  if (!targetThemeId) {
    targetThemeId = `${source.folderId}_${slug(subtheme)}`;
  }
  const collision = bank.themes.find(theme => theme.id === targetThemeId);
  if (collision && normalize(collision.name) !== normalize(subtheme) &&
      !themeAliases.has(`${source.base}|${normalize(subtheme)}`)) {
    targetThemeId = `${source.folderId}_${slug(subtheme)}`;
  }
  if (!bank.themes.some(theme => theme.id === targetThemeId)) {
    bank.themes.push({ id: targetThemeId, name: subtheme });
  }
  if (!folder.themeIds.includes(targetThemeId)) folder.themeIds.push(targetThemeId);

  if (source.parentFolderId) {
    const parent = bank.folders.find(item => item.id === source.parentFolderId);
    const subfolder = parent?.subfolders?.find(item => item.id === source.folderId);
    if (!parent || !subfolder) throw new Error('No está configurada la subcarpeta Urología de Cirugía.');
    if (!parent.themeIds.includes(targetThemeId)) parent.themeIds.push(targetThemeId);
    if (!subfolder.themeIds.includes(targetThemeId)) subfolder.themeIds.push(targetThemeId);
  }
  return targetThemeId;
}

const bySignature = new Map();
for (const item of bank.templates) {
  const key = signature(item);
  if (!bySignature.has(key)) bySignature.set(key, []);
  bySignature.get(key).push(item);
}
let nextCode = Math.max(...bank.templates.map(item =>
  Number(item.sourceMetadata?.shortCode?.replace('CL-', '')) || 0,
));
const report = { banks: [], added: [], duplicates: [], conflicts: [], excluded: [] };

for (const source of sources) {
  const filePath = `build_today/new_drive_banks/${source.base}.txt`;
  const text = fs.readFileSync(filePath, 'utf8').replace(/\r/g, '');
  const markers = [...text.matchAll(/^Pregunta\s+(\d+)\s*$/gm)];
  const bankReport = {
    file: source.file,
    total: markers.length,
    added: 0,
    duplicates: 0,
    conflicts: 0,
    excluded: 0,
    categories: {},
  };
  report.banks.push(bankReport);

  for (let i = 0; i < markers.length; i++) {
    const n = Number(markers[i][1]);
    const block = text.slice(markers[i].index + markers[i][0].length, markers[i + 1]?.index ?? text.length).trim();
    const parsed = optionMarkersBeforeAnswer(block);
    const { prompt, options, markers: choices } = parsed;
    const section = block.match(/^Subtema:\s*(.+)$/m)?.[1]?.trim() ?? '';
    const rawReference = block.match(/^Procedencia\.\s*(.+)$/m)?.[1]?.trim() ?? '';
    const explanationRaw = (block.match(/^Explicación original\.\s*([\s\S]*?)(?=^Tema:|^Subtema:|^Procedencia\.|$)/m) ??
      block.match(/^Explicacion original\.\s*([\s\S]*?)(?=^Tema:|^Subtema:|^Procedencia\.|$)/m))?.[1] ?? '';
    const explanation = normalize(clean(explanationRaw)) === 'sin explicacion original identificada' ? '' : clean(explanationRaw);
    const answerResult = parseAnswer(block, options);
    const reasons = [];
    if (!prompt) reasons.push('enunciado ausente');
    if (choices.length !== 5 || options.some(option => !option)) reasons.push('alternativas incompletas o no separables con certeza');
    if (!section) reasons.push('subtema ausente');
    if (!rawReference) reasons.push('procedencia ausente');
    if (/\bno conteste\b/i.test(prompt)) reasons.push('el propio documento indica no contestar');
    if (answerResult.reason) reasons.push(answerResult.reason);
    if (reasons.length) {
      bankReport.excluded++;
      report.excluded.push({ file: source.file, number: n, reasons, prompt });
      continue;
    }

    const answer = answerResult.answer;
    const question = { prompt, options, answer };
    const key = signature(question);
    const hits = bySignature.get(key) ?? [];
    const themeId = ensureTheme(source, section);
    const reference = referenceFor(source, n, section, rawReference);
    const category = classify(prompt, answer);
    bankReport.categories[category] = (bankReport.categories[category] ?? 0) + 1;

    if (hits.length) {
      const existingAnswers = new Set(hits.map(item => normalize(item.answer ?? '')));
      const conflict = existingAnswers.size !== 1 || !existingAnswers.has(normalize(answer));
      for (const item of hits) {
        const metadata = item.sourceMetadata ??= {};
        metadata.allReferences ??= [];
        if (!metadata.allReferences.some(ref =>
          ref.bank === reference.bank && ref.compilationQuestionNumber === n,
        )) metadata.allReferences.push(reference);
        metadata.answerKeySources ??= [];
        if (!metadata.answerKeySources.includes(source.file)) metadata.answerKeySources.push(source.file);
        item.sources = [...new Set([...(item.sources ?? []), rawReference])];
        item.clinicalThemes = [...new Set([...(item.clinicalThemes ?? [item.clinicalTheme]), themeId])];
        if (conflict) {
          item.status = 'pending';
          item.pendingReason = 'La clave de este banco nuevo contradice una copia ya incorporada; requiere cotejo.';
          metadata.conflictingAnswerSources ??= [];
          metadata.conflictingAnswerSources.push({
            ...reference,
            answer,
            answerKeySource: source.file,
          });
        }
      }
      if (conflict) {
        bankReport.conflicts++;
        report.conflicts.push({
          file: source.file,
          number: n,
          codes: hits.map(item => item.sourceMetadata?.shortCode).filter(Boolean),
          existingAnswers: [...existingAnswers],
          newAnswer: answer,
          prompt,
          reference,
        });
      } else {
        bankReport.duplicates++;
        report.duplicates.push({
          file: source.file,
          number: n,
          codes: hits.map(item => item.sourceMetadata?.shortCode).filter(Boolean),
          theme: section,
        });
      }
      continue;
    }

    const id = `clinic_${source.folderId}_${crypto.createHash('sha256').update(`${source.folderId}|${key}`).digest('hex').slice(0, 16)}`;
    if (bank.templates.some(item => item.id === id)) throw new Error(`ID duplicado: ${id}`);
    const path = source.parentFolderId
      ? ['Clínica', 'Cirugía', 'Urología', section]
      : source.folderId === 'salud_publica'
        ? ['Clínica', 'Especialidades', 'Salud pública', section]
        : ['Clínica', 'Especialidades', source.name, section];
    const item = {
      id,
      moduleId: 'clinical',
      kind: 'clinical_single',
      status: 'personal_use',
      version: `clinical-${source.folderId}-28nov`,
      topic: source.folderId,
      clinicalPath: path,
      clinicalTheme: themeId,
      conceptId: id,
      skillId: 'clinical_question',
      title: 'Pregunta de banco',
      prompt,
      options,
      answer,
      correctAnswers: [answer],
      level: 1,
      explanation,
      sources: [rawReference],
      sourceMetadata: {
        internalId: id,
        shortCode: `CL-${String(++nextCode).padStart(3, '0')}`,
        bank: source.file,
        section,
        exam: null,
        questionNumber: null,
        specialty: source.specialty,
        area: source.parentFolderId ? 'Cirugía' : source.name,
        clinicalTheme: themeId,
        compilationQuestionNumber: n,
        allReferences: [reference],
        answerKeySources: [source.file],
        analysisCategory: category,
      },
      variantFingerprint: id,
    };
    bank.templates.push(item);
    bySignature.set(key, [item]);
    bankReport.added++;
    report.added.push({ file: source.file, number: n, code: item.sourceMetadata.shortCode, theme: section, category });
  }
}

const summary = report.banks.map(item =>
  `| ${item.file} | ${item.total} | ${item.added} | ${item.duplicates} | ${item.conflicts} | ${item.excluded} |`,
).join('\n');
const conflictsMarkdown = report.conflicts.length
  ? report.conflicts.map(item =>
      `- **${item.file}, pregunta ${item.number} (${item.codes.join(', ') || 'sin código'}):** existente: ${item.existingAnswers.join(' / ')}; fuente nueva: ${item.newAnswer}. ${item.prompt}`,
    ).join('\n')
  : '- Ninguna.';
const excludedMarkdown = report.excluded.length
  ? report.excluded.map(item =>
      `- **${item.file}, pregunta ${item.number}:** ${item.reasons.join('; ')}. ${item.prompt}`,
    ).join('\n')
  : '- Ninguna.';
const reportText = `# Importación de bancos nuevos desde Drive · 28 de noviembre de 2026

## Resultado

Se revisaron cinco documentos recopilatorios. Las entradas coincidentes se unificaron por enunciado y conjunto de alternativas, tolerando alternativas reordenadas; se comparó el texto de la respuesta correcta. Las referencias originales se añadieron a la ficha única y a su(s) subtema(s).

| Banco | Entradas | Fichas nuevas | Copias consolidadas | Claves en conflicto | Excluidas por extracción o falta de clave |
|---|---:|---:|---:|---:|---:|
${summary}

- Fichas nuevas incorporadas: **${report.added.length}**.
- Referencias duplicadas consolidadas: **${report.duplicates.length}**.
- Conflictos de clave: **${report.conflicts.length}**; esas fichas se ocultan del selector hasta cotejarlas.
- Entradas no agregadas por extracción, falta de clave o indicación de no responder: **${report.excluded.length}**.
- Total actual de fichas en el catálogo: **${bank.templates.length}**.

## Conflictos de respuesta

${conflictsMarkdown}

## Entradas excluidas

${excludedMarkdown}

Las categorías de análisis se asignaron cuando el enunciado permitía una clasificación clara; los casos restantes quedan como «Sin clasificar» para evitar asignaciones dudosas. Los documentos originales permanecen en Drive y las referencias de origen quedan guardadas en cada ficha.
`;
fs.writeFileSync(outputPath, reportText);
if (process.argv.includes('--apply')) {
  bank.version = 'clinical-2026-11-28';
  fs.writeFileSync(bankPath, `${JSON.stringify(bank)}\n`);
}
console.log(JSON.stringify({
  applied: process.argv.includes('--apply'),
  templates: bank.templates.length,
  themes: bank.themes.length,
  added: report.added.length,
  duplicates: report.duplicates.length,
  conflicts: report.conflicts.length,
  excluded: report.excluded.length,
  newCategories: report.added.reduce((counts, item) => {
    counts[item.category] = (counts[item.category] ?? 0) + 1;
    return counts;
  }, {}),
  banks: report.banks,
}, null, 2));
