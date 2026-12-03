import fs from 'node:fs';

const bankPath = 'assets/content/clinical.json';
const bank = JSON.parse(fs.readFileSync(bankPath, 'utf8'));
const mappings = new Map();
const add = (theme, codes) => {
  for (const code of codes) {
    if (mappings.has(code)) throw new Error(`Código duplicado en el plan: ${code}`);
    mappings.set(code, theme);
  }
};

add('diabetes_tratamiento', [
  'CL-4910', 'CL-4911', 'CL-4912', 'CL-4971',
]);
add('diabetes_diagnostico', ['CL-4918']);
add('diabetes_tratamiento', [
  'CL-4937', 'CL-4938', 'CL-4942', 'CL-4943', 'CL-4953', 'CL-4966',
]);
add('tiroides', [
  'CL-4922', 'CL-4924', 'CL-4939', 'CL-4941', 'CL-4972', 'CL-4973',
  'CL-4980', 'CL-4986', 'CL-4988', 'CL-4990', 'CL-4993', 'CL-4997',
  'CL-4998', 'CL-4999', 'CL-5005', 'CL-5006', 'CL-5008', 'CL-5014',
  'CL-5526', 'CL-4949', 'CL-5011',
]);
add('suprarrenales', [
  'CL-4919', 'CL-4944', 'CL-4982', 'CL-4989', 'CL-5000', 'CL-5009',
  'CL-5013', 'CL-5018',
]);
add('endocrinologia_patologia_hipofisaria', [
  'CL-4914', 'CL-4920', 'CL-4923', 'CL-4925', 'CL-4927', 'CL-4940',
  'CL-4947', 'CL-4948', 'CL-4979', 'CL-4984', 'CL-4991', 'CL-4994',
  'CL-4996', 'CL-5003', 'CL-5010', 'CL-5012', 'CL-5017', 'CL-5523',
]);
add('endocrinologia_eje_gonadal_y_reproductivo', [
  'CL-4913', 'CL-4915', 'CL-4921', 'CL-4928', 'CL-4945', 'CL-4985',
  'CL-4992', 'CL-5007', 'CL-5015', 'CL-5522', 'CL-4976',
]);
add('endocrinologia_nutricion', [
  'CL-4917', 'CL-4931', 'CL-4935', 'CL-4961',
]);
add('endocrinologia_trastornos_del_calcio_y_la_paratiroides', [
  'CL-4946', 'CL-4955', 'CL-4974', 'CL-4975', 'CL-4977', 'CL-4978',
  'CL-4981', 'CL-5001', 'CL-5004',
]);
add('ginecologia_climaterio_y_menopausia', [
  'CL-4926', 'CL-4995', 'CL-5016',
]);
add('ginecologia_ginecologia_general', ['CL-4936', 'CL-5002']);
add('oftalmologia_neurooftalmologia', ['CL-4916']);
add('respiratorio_cancer_pulmonar', ['CL-4929']);
add('neurologia_enfermedades_de_la_union_neuromuscular', ['CL-4930']);
add('salud_publica_diseno_de_estudios', ['CL-4932']);
add('salud_publica_gestion_programas_e_indicadores_sanitarios', ['CL-4933']);
add('otorrinolaringologia_vertigo', ['CL-4934']);
add('reumatologia_reumatologia_general', [
  'CL-4950', 'CL-4951', 'CL-4952', 'CL-4957', 'CL-4963',
]);
add('psiquiatria_trastornos_del_animo', ['CL-4954']);
add('geriatria_deterioro_cognitivo_y_demencia', ['CL-4956']);
add('geriatria_caidas_y_movilidad', ['CL-4958']);
add('hematologia_neoplasias_hematologicas', ['CL-4959']);
add('neurologia_neuropatias_perifericas', ['CL-4960']);
add('pediatria_traumatologia_y_reumatologia', ['CL-4962']);
add('traumatologia_fractura_de_cadera', ['CL-4964']);
add('traumatologia_lesiones_de_partes_blandas', ['CL-4965']);
add('traumatologia_fracturas_y_luxaciones', ['CL-4967', 'CL-4970']);
add('cirugia_quemaduras', ['CL-4968']);
add('traumatologia_traumatismos_del_hombro', ['CL-4969']);
add('trastornos_electroliticos', ['CL-4983', 'CL-5520']);
add('psiquiatria_otros_temas_de_psiquiatria', ['CL-4987']);

const nameOverrides = new Map([
  ['endocrinologia_endocrinologia_general', 'Endocrinología general'],
  ['endocrinologia_trastornos_del_calcio_y_la_paratiroides', 'Calcio y paratiroides'],
  ['endocrinologia_nutricion', 'Nutrición y salud ósea'],
  ['endocrinologia_eje_gonadal_y_reproductivo', 'Eje gonadal y reproductivo'],
]);
const newTheme = {
  id: 'endocrinologia_eje_gonadal_y_reproductivo',
  name: 'Eje gonadal y reproductivo',
};
if (!bank.themes.some(theme => theme.id === newTheme.id)) {
  bank.themes.push(newTheme);
}
for (const theme of bank.themes) {
  if (nameOverrides.has(theme.id)) theme.name = nameOverrides.get(theme.id);
}

const endocrinology = bank.folders.find(folder => folder.id === 'endocrinologia');
if (!endocrinology) throw new Error('No se encontró la carpeta Endocrinología.');
endocrinology.subfolders = [
  { id: 'diabetes_glucosa', name: 'Diabetes y control glucémico', themeIds: [
    'diabetes_diagnostico', 'diabetes_tratamiento', 'cetoacidosis_diabetica',
    'estado_hiperosmolar', 'hipoglicemia', 'endocrinologia_diabetes_mellitus_complicaciones',
  ] },
  { id: 'tiroides', name: 'Tiroides', themeIds: ['tiroides'] },
  { id: 'suprarrenales', name: 'Suprarrenales', themeIds: ['suprarrenales'] },
  { id: 'metabolismo_salud_osea', name: 'Metabolismo, nutrición y salud ósea', themeIds: [
    'trastornos_metabolicos', 'obesidad', 'endocrinologia_nutricion',
    'endocrinologia_trastornos_del_calcio_y_la_paratiroides',
  ] },
  { id: 'ejes_hormonales', name: 'Hipófisis, gónadas y otros ejes', themeIds: [
    'endocrinologia_patologia_hipofisaria', 'endocrinologia_eje_gonadal_y_reproductivo',
    'endocrinologia_endocrinologia_general',
  ] },
];
endocrinology.themeIds = [...new Set(endocrinology.subfolders.flatMap(group => group.themeIds))];

const themeById = new Map(bank.themes.map(theme => [theme.id, theme]));
const areaNames = new Map([
  ['pediatria', 'Pediatría'],
  ['ginecologia', 'Ginecología y Obstetricia'],
  ['obstetricia', 'Ginecología y Obstetricia'],
  ['cirugia', 'Cirugía'],
  ['respiratorio', 'Medicina Interna'],
  ['endocrinologia', 'Medicina Interna'],
  ['infeccioso', 'Medicina Interna'],
  ['salud_publica', 'Especialidades'],
  ['neurologia', 'Especialidades'],
  ['psiquiatria', 'Especialidades'],
  ['geriatria', 'Especialidades'],
  ['hematologia', 'Medicina Interna'],
  ['oftalmologia', 'Especialidades'],
  ['otorrinolaringologia', 'Especialidades'],
  ['reumatologia', 'Especialidades'],
  ['traumatologia', 'Especialidades'],
  ['dermatologia', 'Especialidades'],
  ['cardiologia', 'Medicina Interna'],
  ['nefrologia', 'Medicina Interna'],
  ['digestivo', 'Medicina Interna'],
]);
const ownerByTheme = new Map();
for (const folder of bank.folders) {
  for (const themeId of folder.themeIds ?? []) ownerByTheme.set(themeId, folder);
  for (const subfolder of folder.subfolders ?? []) {
    for (const themeId of subfolder.themeIds ?? []) ownerByTheme.set(themeId, folder);
  }
}

const questionByCode = new Map(bank.templates.map(question => [
  question.sourceMetadata?.shortCode,
  question,
]));
const missingCodes = [...mappings.keys()].filter(code => !questionByCode.has(code));
const unclassified = bank.templates.filter(question =>
  question.sourceMetadata?.bank === 'Medicina_Interna_Resto_Guevara.docx' &&
  question.sourceMetadata?.section === 'Endocrinología general' &&
  !mappings.has(question.sourceMetadata?.shortCode),
);
if (missingCodes.length) throw new Error(`No encontrados: ${missingCodes.join(', ')}`);

const counts = new Map();
for (const [code, target] of mappings) {
  const question = questionByCode.get(code);
  counts.set(target, (counts.get(target) ?? 0) + 1);
  if (process.argv.includes('--apply')) {
    const owner = ownerByTheme.get(target);
    if (!owner) throw new Error(`El destino ${target} no está en una carpeta activa.`);
    const targetTheme = themeById.get(target);
    if (!targetTheme) throw new Error(`Falta definir el tema ${target}.`);
    const sample = bank.templates.find(item => item.clinicalTheme === target);
    const metadata = question.sourceMetadata ?? {};
    const area = areaNames.get(owner.id) ?? owner.name;
    question.topic = owner.id;
    question.clinicalTheme = target;
    if (Array.isArray(question.clinicalThemes)) {
      question.clinicalThemes = [...new Set(question.clinicalThemes.map(id =>
        id === metadata.clinicalTheme ? target : id,
      ))];
    }
    question.clinicalPath = sample?.clinicalPath?.length
      ? [...sample.clinicalPath.slice(0, -1), targetTheme.name]
      : ['Clínica', area, owner.name, targetTheme.name];
    question.sourceMetadata = {
      ...metadata,
      specialty: sample?.sourceMetadata?.specialty ?? owner.name,
      area: sample?.sourceMetadata?.area ?? owner.name,
      clinicalTheme: target,
      clinicalPath: question.clinicalPath,
    };
  }
}

const groupCounts = endocrinology.subfolders.map(group => ({
  name: group.name,
  questions: bank.templates.filter(question => group.themeIds.includes(
    mappings.get(question.sourceMetadata?.shortCode) ??
      question.clinicalTheme ?? question.sourceMetadata?.clinicalTheme,
  )).length,
}));

const summary = {
  applied: process.argv.includes('--apply'),
  mappedQuestionCount: mappings.size,
  unmatchedEndocrinologyGeneral: unclassified.map(question => ({
    code: question.sourceMetadata.shortCode,
    prompt: question.prompt.slice(0, 140),
  })),
  targetCounts: Object.fromEntries(counts),
  groups: groupCounts,
};
if (process.argv.includes('--apply')) {
  bank.version = 'clinical-2026-11-29-endocrinology-groups';
  fs.writeFileSync(bankPath, JSON.stringify(bank));
}
console.log(JSON.stringify(summary, null, 2));
