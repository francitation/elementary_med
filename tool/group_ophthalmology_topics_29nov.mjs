import fs from 'node:fs';

const file = 'assets/content/clinical.json';
const bank = JSON.parse(fs.readFileSync(file, 'utf8'));
const folder = bank.folders.find(item => item.id === 'oftalmologia');
if (!folder) throw new Error('No se encontró Oftalmología.');

const groups = [
  {
    id: 'vision_y_motilidad',
    name: 'Visión y motilidad ocular',
    themeIds: [
      'oftalmologia_agudeza_visual_refraccion_y_estrabismo',
      'oftalmologia_estrabismo_pediatrico',
    ],
  },
  {
    id: 'ojo_rojo_y_superficie',
    name: 'Ojo rojo, conjuntiva y superficie ocular',
    themeIds: [
      'oftalmologia_ojo_rojo_doloroso',
      'oftalmologia_conjuntivitis',
      'oftalmologia_ojo_rojo_y_superficie_ocular',
    ],
  },
  {
    id: 'glaucoma_cristalino_retina',
    name: 'Glaucoma, cristalino y retina',
    themeIds: ['oftalmologia_glaucoma_cristalino_y_retina'],
  },
  {
    id: 'neurooftalmologia',
    name: 'Neurooftalmología',
    themeIds: ['oftalmologia_neurooftalmologia'],
  },
  {
    id: 'orbita_via_lagrimal_urgencias',
    name: 'Órbita, vía lagrimal y urgencias',
    themeIds: [
      'oftalmologia_trauma_ocular',
      'oftalmologia_trauma_y_urgencias_oculares',
      'oftalmologia_via_lagrimal_y_orbita',
      'oftalmologia_otros_temas_de_la_especialidad',
    ],
  },
];

const current = new Set(folder.themeIds ?? []);
const missing = groups.flatMap(group => group.themeIds).filter(id => !current.has(id));
const duplicated = groups.flatMap(group => group.themeIds).filter((id, index, all) => all.indexOf(id) !== index);
if (missing.length) throw new Error(`Temas que no pertenecen a Oftalmología: ${missing.join(', ')}`);
if (duplicated.length) throw new Error(`Temas repetidos entre grupos: ${duplicated.join(', ')}`);

folder.subfolders = groups;
const grouped = new Set(groups.flatMap(group => group.themeIds));
const ungrouped = (folder.themeIds ?? []).filter(id => !grouped.has(id));
const questionCount = group => new Set(bank.templates
  .filter(question => group.themeIds.some(id =>
    question.clinicalTheme === id || question.clinicalThemes?.includes(id),
  ))
  .map(question => question.id)).size;
const summary = {
  applied: process.argv.includes('--apply'),
  groups: groups.map(group => ({ name: group.name, themes: group.themeIds.length, questions: questionCount(group) })),
  totalUniqueQuestionsInGroups: new Set(groups.flatMap(group => bank.templates
    .filter(question => group.themeIds.some(id =>
      question.clinicalTheme === id || question.clinicalThemes?.includes(id),
    ))
    .map(question => question.id))).size,
  ungroupedThemes: ungrouped,
};
if (process.argv.includes('--apply')) {
  bank.version = 'clinical-2026-11-29-ophthalmology-groups';
  fs.writeFileSync(file, JSON.stringify(bank));
}
console.log(JSON.stringify(summary, null, 2));
