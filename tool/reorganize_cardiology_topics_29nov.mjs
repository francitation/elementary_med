import fs from 'node:fs';

const file = 'assets/content/clinical.json';
const bank = JSON.parse(fs.readFileSync(file, 'utf8'));
const folder = bank.folders.find(item => item.id === 'cardiologia');
if (!folder) throw new Error('No se encontró la carpeta Cardiología.');
const general = 'cardiologia_cardiologia_general';
const ecg = 'cardiologia_ecg';
const explicit = new Map();
const map = (theme, codes) => {
  for (const code of codes) {
    if (explicit.has(code)) throw new Error(`Código duplicado en la clasificación manual: ${code}`);
    explicit.set(code, theme);
  }
};

map('cardiologia_arritmias', [
  'CL-4830', 'CL-4841', 'CL-4842', 'CL-4847', 'CL-4855', 'CL-4864',
  'CL-4874', 'CL-4875', 'CL-4890', 'CL-4897', 'CL-4903', 'CL-4905',
  'CL-4891', 'CL-4894', 'CL-4885',
]);
map('cardiologia_dolor_toracico', ['CL-4831']);
map('cardiologia_insuficiencia_cardiaca', ['CL-4834', 'CL-4835', 'CL-4854', 'CL-4867', 'CL-4889']);
map('cardiologia_enfermedades_de_la_aorta', ['CL-4836', 'CL-4869', 'CL-4900']);
map('cardiologia_enfermedad_pericardica', ['CL-4853', 'CL-4893', 'CL-4866', 'CL-5793']);
map('cardiologia_sincope', ['CL-4859', 'CL-5791']);
map('cardiologia_miocardiopatias', ['CL-4873']);
map('cardiologia_trombosis_venosa_y_patologia_vascular', ['CL-4877', 'CL-5796']);
map('cardiologia_reanimacion_y_shock', ['CL-4879', 'CL-4887', 'CL-4888']);
map('cardiologia_sindrome_coronario_agudo', ['CL-4880', 'CL-4895', 'CL-4904']);
map('cardiologia_cardiopatia_isquemica', ['CL-4868', 'CL-4878', 'CL-4884', 'CL-4899']);
map('cardiologia_valvulopatias', ['CL-4840']);

// Preguntas sin una clasificación cardíaca apropiada dentro del tema general.
map('neumonia', ['CL-4858']);
map('respiratorio_cancer_pulmonar', ['CL-4861']);
map('epoc', ['CL-4862']);
map('respiratorio_bronquiectasias', ['CL-4863']);
map('cardiologia_reanimacion_y_shock', ['CL-4848']);
map('cardiologia_hipertension_arterial', ['CL-4892', 'CL-4906']);
map('cardiologia_ecg', ['CL-4901', 'CL-5509']);

const ecgPrimary = new Map([
  ['CL-5791', 'cardiologia_sincope'],
  ['CL-5792', 'cardiologia_arritmias'],
  ['CL-5793', 'cardiologia_enfermedad_pericardica'],
  ['CL-5794', 'trastornos_electroliticos'],
  ['CL-5795', 'cardiologia_arritmias'],
  ['CL-5796', 'cardiologia_trombosis_venosa_y_patologia_vascular'],
]);

const groups = [
  {
    id: 'ritmo_conduccion_ecg', name: 'Arritmias, conducción y síncope',
    themeIds: ['cardiologia_arritmias', 'cardiologia_fibrilacion_auricular', 'cardiologia_sincope'],
  },
  {
    id: 'interpretacion_ecg', name: 'Lectura e interpretación del ECG',
    themeIds: [ecg],
  },
  {
    id: 'isquemia_y_dolor', name: 'Isquemia y dolor torácico',
    themeIds: ['cardiologia_cardiopatia_isquemica', 'cardiologia_sindrome_coronario_agudo', 'cardiologia_dolor_toracico'],
  },
  {
    id: 'insuficiencia_y_bomba', name: 'Insuficiencia cardíaca y hemodinámica',
    themeIds: ['cardiologia_insuficiencia_cardiaca', 'cardiologia_edema_pulmonar', 'cardiologia_hipertension_pulmonar'],
  },
  {
    id: 'presion_y_prevencion', name: 'Presión arterial y prevención cardiovascular',
    themeIds: ['cardiologia_hipertension_arterial', 'cardiologia_evaluacion_cardiovascular', 'cardiologia_riesgo_cardiovascular', 'cardiologia_dislipidemia'],
  },
  {
    id: 'estructura_y_vascular', name: 'Estructura cardíaca y circulación vascular',
    themeIds: [
      'cardiologia_valvulopatias', 'cardiologia_cardiopatias_congenitas',
      'cardiologia_enfermedad_pericardica', 'cardiologia_endocarditis_infecciosa',
      'cardiologia_enfermedades_de_la_aorta', 'cardiologia_miocardiopatias',
      'cardiologia_enfermedad_arterial_periferica', 'cardiologia_trombosis_venosa_y_patologia_vascular',
      'cardiologia_anticoagulacion', 'cardiologia_otros_temas_cardiovasculares',
      'cardiologia_reanimacion_y_shock',
    ],
  },
];

const byCode = new Map(bank.templates.map(question => [question.sourceMetadata?.shortCode, question]));
const missingCodes = [...explicit.keys(), ...ecgPrimary.keys()].filter(code => !byCode.has(code));
if (missingCodes.length) throw new Error(`Preguntas no encontradas: ${missingCodes.join(', ')}`);

const folderByTheme = new Map();
for (const candidate of bank.folders) {
  for (const theme of candidate.themeIds ?? []) folderByTheme.set(theme, candidate);
  for (const sub of candidate.subfolders ?? []) for (const theme of sub.themeIds ?? []) folderByTheme.set(theme, candidate);
}
const themeById = new Map(bank.themes.map(theme => [theme.id, theme]));
const areaNames = new Map([
  ['pediatria', 'Pediatría'], ['ginecologia', 'Ginecología y Obstetricia'],
  ['obstetricia', 'Ginecología y Obstetricia'], ['cirugia', 'Cirugía'],
  ['respiratorio', 'Medicina Interna'], ['endocrinologia', 'Medicina Interna'],
  ['infeccioso', 'Medicina Interna'], ['salud_publica', 'Especialidades'],
  ['neurologia', 'Especialidades'], ['psiquiatria', 'Especialidades'],
  ['geriatria', 'Especialidades'], ['hematologia', 'Medicina Interna'],
  ['oftalmologia', 'Especialidades'], ['otorrinolaringologia', 'Especialidades'],
  ['reumatologia', 'Especialidades'], ['traumatologia', 'Especialidades'],
  ['dermatologia', 'Especialidades'], ['cardiologia', 'Medicina Interna'],
  ['nefrologia', 'Medicina Interna'], ['digestivo', 'Medicina Interna'],
]);
const otherCardiac = new Set(folder.themeIds.filter(id => id !== general));

const selectedTargets = new Map();
const unresolved = [];
for (const question of bank.templates) {
  const code = question.sourceMetadata?.shortCode;
  let target = explicit.get(code) ?? ecgPrimary.get(code);
  if (!target && question.clinicalTheme === general) {
    const candidates = [...new Set((question.clinicalThemes ?? [])
      .filter(id => otherCardiac.has(id) && id !== general))];
    if (candidates.length === 1) target = candidates[0];
    else unresolved.push({ code, candidates, prompt: question.prompt.slice(0, 140) });
  }
  if (!target && question.clinicalTheme === ecg && !ecgPrimary.has(code)) {
    const candidates = [...new Set((question.clinicalThemes ?? [])
      .filter(id => otherCardiac.has(id) && id !== ecg && id !== general))];
    if (candidates.length === 1) target = candidates[0];
  }
  if (!target) continue;
  const owner = folderByTheme.get(target);
  const theme = themeById.get(target);
  if (!owner || !theme) throw new Error(`Destino sin tema o carpeta activa: ${target} (${code})`);
  if (!selectedTargets.has(question.id)) selectedTargets.set(question.id, target);

  question.topic = owner.id;
  question.clinicalTheme = target;
  question.clinicalThemes = [...new Set([
    ...(question.clinicalThemes ?? []).filter(id => id !== general),
    target,
  ])];
  const sample = bank.templates.find(item => item.id !== question.id && item.clinicalTheme === target);
  question.clinicalPath = sample?.clinicalPath?.length
    ? [...sample.clinicalPath.slice(0, -1), theme.name]
    : ['Clínica', areaNames.get(owner.id) ?? owner.name, owner.name, theme.name];
  question.sourceMetadata = {
    ...(question.sourceMetadata ?? {}),
    specialty: sample?.sourceMetadata?.specialty ?? owner.name,
    area: sample?.sourceMetadata?.area ?? owner.name,
    clinicalTheme: target,
    clinicalPath: question.clinicalPath,
  };
}

folder.themeIds = folder.themeIds.filter(id => id !== general);
folder.subfolders = groups;
const questionIdsFor = group => new Set(bank.templates
  .filter(question => group.themeIds.some(id =>
    question.clinicalTheme === id || question.clinicalThemes?.includes(id),
  ))
  .map(question => question.id));
const groupSets = groups.map(group => ({ group, ids: questionIdsFor(group) }));
const changedCounts = {};
for (const [questionId, target] of selectedTargets) {
  const source = bank.templates.find(question => question.id === questionId)?.sourceMetadata?.shortCode;
  changedCounts[target] = (changedCounts[target] ?? 0) + 1;
}
const remainingGeneral = bank.templates
  .filter(question => question.clinicalTheme === general)
  .map(question => ({ code: question.sourceMetadata?.shortCode, prompt: question.prompt.slice(0, 140) }));
const summary = {
  applied: process.argv.includes('--apply'),
  recategorizedQuestions: selectedTargets.size,
  targetCounts: changedCounts,
  groups: groupSets.map(({ group, ids }) => ({ name: group.name, uniqueQuestions: ids.size })),
  uniqueQuestionsAcrossGroups: new Set(groupSets.flatMap(({ ids }) => [...ids])).size,
  remainingGeneral,
  unresolvedGeneral: unresolved,
};
if (process.argv.includes('--apply')) {
  bank.version = 'clinical-2026-11-29-cardiology-groups';
  fs.writeFileSync(file, JSON.stringify(bank));
}
console.log(JSON.stringify(summary, null, 2));
