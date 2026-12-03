import fs from 'node:fs';

const file = 'assets/content/clinical.json';
const bank = JSON.parse(fs.readFileSync(file, 'utf8'));
const oldTheme = 'respiratorio_respiratorio_general';
const mapping = new Map();
const add = (theme, codes) => {
  for (const code of codes) {
    if (mapping.has(code)) throw new Error(`Código duplicado: ${code}`);
    mapping.set(code, theme);
  }
};

add('infecciones_respiratorias', ['CL-5521', 'CL-5596', 'CL-5609', 'CL-5611', 'CL-5625', 'CL-5626', 'CL-5629', 'CL-5690', 'CL-5704']);
add('hepatopatias', ['CL-5589']);
add('infecciones_frecuentes', ['CL-5590']);
add('neumonia', ['CL-5591', 'CL-5597', 'CL-5617', 'CL-5619', 'CL-5621', 'CL-5711']);
add('respiratorio_cancer_pulmonar', ['CL-5592', 'CL-5604', 'CL-5687']);
add('respiratorio_enfermedad_pulmonar_intersticial', ['CL-5593', 'CL-5599', 'CL-5608', 'CL-5612', 'CL-5618', 'CL-5623', 'CL-5630', 'CL-5684', 'CL-5695', 'CL-5707']);
add('cirugia_trauma_y_reanimacion', ['CL-5594', 'CL-5616', 'CL-5694', 'CL-5709']);
add('respiratorio_distres_respiratorio_agudo', ['CL-5595', 'CL-5620', 'CL-5624', 'CL-5631']);
add('diagnostico_funcional', ['CL-5598', 'CL-5613', 'CL-5692']);
add('neurologia_enfermedad_de_motoneurona', ['CL-5601']);
add('epoc', ['CL-5602', 'CL-5614', 'CL-5689', 'CL-5691', 'CL-5693', 'CL-5696', 'CL-5698', 'CL-5700', 'CL-5702', 'CL-5705']);
add('asma', ['CL-5603', 'CL-5606', 'CL-5610', 'CL-5622', 'CL-5627', 'CL-5688', 'CL-5703', 'CL-5708', 'CL-5714']);
add('respiratorio_trastornos_del_sueno', ['CL-5605']);
add('respiratorio_bronquiectasias', ['CL-5607', 'CL-5628', 'CL-5699']);
add('tep', ['CL-5615', 'CL-5713']);
add('cirugia_quemaduras', ['CL-5686']);
add('pediatria_recien_nacido', ['CL-5706']);
add('otorrinolaringologia_faringe_y_laringe', ['CL-5710']);
add('derrame_pleural', ['CL-5712']);
add('tuberculosis', ['CL-5701']);

const newThemes = [
  { id: 'respiratorio_bronquiectasias', name: 'Bronquiectasias' },
  { id: 'respiratorio_trastornos_del_sueno', name: 'Trastornos respiratorios del sueño' },
];
for (const theme of newThemes) {
  if (!bank.themes.some(item => item.id === theme.id)) bank.themes.push(theme);
}

const folderByTheme = new Map();
for (const folder of bank.folders) {
  for (const id of folder.themeIds ?? []) folderByTheme.set(id, folder);
  for (const subfolder of folder.subfolders ?? []) {
    for (const id of subfolder.themeIds ?? []) folderByTheme.set(id, folder);
  }
}
const respiratory = bank.folders.find(folder => folder.id === 'respiratorio');
if (!respiratory) throw new Error('No se encontró Respiratorio.');
for (const theme of newThemes) {
  if (!respiratory.themeIds.includes(theme.id)) respiratory.themeIds.push(theme.id);
  folderByTheme.set(theme.id, respiratory);
}
const otherGroup = respiratory.subfolders?.find(group => group.id === 'intersticio_tumores_y_otros');
if (!otherGroup) throw new Error('No se encontró el grupo de otros temas respiratorios.');
for (const theme of newThemes) {
  if (!otherGroup.themeIds.includes(theme.id)) otherGroup.themeIds.push(theme.id);
}
otherGroup.name = 'Parénquima, tumores, vía aérea y otros temas';

const themesById = new Map(bank.themes.map(theme => [theme.id, theme]));
const questionsByCode = new Map(bank.templates.map(question => [
  question.sourceMetadata?.shortCode,
  question,
]));
const missing = [...mapping.keys()].filter(code => !questionsByCode.has(code));
if (missing.length) throw new Error(`Preguntas no encontradas: ${missing.join(', ')}`);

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
const projected = [];
for (const [code, target] of mapping) {
  const question = questionsByCode.get(code);
  const owner = folderByTheme.get(target);
  const theme = themesById.get(target);
  if (!owner || !theme) throw new Error(`Destino sin carpeta o tema activo: ${target} (${code})`);
  const previous = question.clinicalTheme;
  if (previous !== oldTheme) throw new Error(`${code} no pertenece al tema general: ${previous}`);
  projected.push({ code, target, folder: owner.id });
  if (process.argv.includes('--apply')) {
    question.topic = owner.id;
    question.clinicalTheme = target;
    const tags = Array.isArray(question.clinicalThemes) ? question.clinicalThemes : [];
    question.clinicalThemes = [...new Set([...tags.filter(id => id !== oldTheme), target])];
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
}

const remainingGeneral = bank.templates
  .filter(question => question.clinicalTheme === oldTheme && !mapping.has(question.sourceMetadata?.shortCode))
  .map(question => ({ code: question.sourceMetadata?.shortCode, prompt: question.prompt.slice(0, 120) }));
const movedCounts = Object.groupBy ? Object.groupBy(projected, item => item.target) : projected.reduce((acc, item) => {
  acc[item.target] ??= [];
  acc[item.target].push(item);
  return acc;
}, {});
const summary = {
  applied: process.argv.includes('--apply'),
  mappedQuestions: mapping.size,
  movedCounts: Object.fromEntries(Object.entries(movedCounts).map(([target, items]) => [target, items.length])),
  remainingGeneral,
};
if (process.argv.includes('--apply')) {
  bank.version = 'clinical-2026-11-29-respiratory-classified';
  fs.writeFileSync(file, JSON.stringify(bank));
}
console.log(JSON.stringify(summary, null, 2));
