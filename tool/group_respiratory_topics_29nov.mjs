import fs from 'node:fs';

const file = 'assets/content/clinical.json';
const bank = JSON.parse(fs.readFileSync(file, 'utf8'));
const folder = bank.folders.find(item => item.id === 'respiratorio');
if (!folder) throw new Error('No se encontró la carpeta Respiratorio.');

const groups = [
  {
    id: 'obstructivas_y_funcion_pulmonar',
    name: 'Asma, EPOC y función pulmonar',
    themeIds: ['asma', 'epoc', 'diagnostico_funcional'],
  },
  {
    id: 'neumonia_e_infecciones_respiratorias',
    name: 'Neumonía e infecciones respiratorias',
    themeIds: ['neumonia', 'infecciones_respiratorias'],
  },
  {
    id: 'tuberculosis',
    name: 'Tuberculosis',
    themeIds: ['tuberculosis'],
  },
  {
    id: 'pleura_y_circulacion_pulmonar',
    name: 'Pleura y circulación pulmonar',
    themeIds: ['tep', 'neumotorax', 'derrame_pleural'],
  },
  {
    id: 'intersticio_tumores_y_otros',
    name: 'Parénquima, tumores, vía aérea y otros temas',
    themeIds: [
      'respiratorio_cancer_pulmonar',
      'respiratorio_distres_respiratorio_agudo',
      'respiratorio_enfermedad_pulmonar_intersticial',
      'respiratorio_respiratorio_general',
      'respiratorio_bronquiectasias',
      'respiratorio_trastornos_del_sueno',
    ],
  },
];

const newThemes = [
  { id: 'respiratorio_bronquiectasias', name: 'Bronquiectasias' },
  { id: 'respiratorio_trastornos_del_sueno', name: 'Trastornos respiratorios del sueño' },
];
for (const theme of newThemes) {
  if (!bank.themes.some(item => item.id === theme.id)) bank.themes.push(theme);
  if (!folder.themeIds.includes(theme.id)) folder.themeIds.push(theme.id);
}

const generalTheme = 'respiratorio_respiratorio_general';
let redundantGeneralTagsRemoved = 0;
for (const question of bank.templates) {
  if (question.clinicalTheme === generalTheme && Array.isArray(question.clinicalThemes)) {
    const before = question.clinicalThemes.length;
    question.clinicalThemes = [...new Set(question.clinicalThemes)];
    if (question.clinicalThemes.length !== before) redundantGeneralTagsRemoved++;
    continue;
  }
  if (question.clinicalTheme !== generalTheme && Array.isArray(question.clinicalThemes) &&
      question.clinicalThemes.includes(generalTheme)) {
    question.clinicalThemes = [...new Set(question.clinicalThemes)].filter(id => id !== generalTheme);
    redundantGeneralTagsRemoved++;
  }
}

const existing = new Set(folder.themeIds ?? []);
const assigned = groups.flatMap(group => group.themeIds);
const missing = assigned.filter(id => !existing.has(id));
const duplicates = assigned.filter((id, index) => assigned.indexOf(id) !== index);
if (missing.length) throw new Error(`Temas que no pertenecen a Respiratorio: ${missing.join(', ')}`);
if (duplicates.length) throw new Error(`Temas repetidos entre grupos: ${duplicates.join(', ')}`);

folder.subfolders = groups;
const questionIdsFor = group => new Set(bank.templates
  .filter(question => group.themeIds.some(id =>
    question.clinicalTheme === id || question.clinicalThemes?.includes(id),
  ))
  .map(question => question.id));
const groupQuestionSets = groups.map(group => ({ group, ids: questionIdsFor(group) }));
const summary = {
  applied: process.argv.includes('--apply'),
  groups: groupQuestionSets.map(({ group, ids }) => ({ name: group.name, questions: ids.size })),
  uniqueQuestionsAcrossGroups: new Set(groupQuestionSets.flatMap(({ ids }) => [...ids])).size,
  redundantGeneralTagsRemoved,
  groupedThemes: assigned.length,
  ungroupedThemes: (folder.themeIds ?? []).filter(id => !assigned.includes(id)),
};
if (process.argv.includes('--apply')) {
  bank.version = 'clinical-2026-11-29-respiratory-classified';
  fs.writeFileSync(file, JSON.stringify(bank));
}
console.log(JSON.stringify(summary, null, 2));
