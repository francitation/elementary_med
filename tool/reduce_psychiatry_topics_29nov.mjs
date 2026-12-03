import fs from 'node:fs';

const path = 'assets/content/clinical.json';
const bank = JSON.parse(fs.readFileSync(path, 'utf8'));
const mergeIntoOther = 'psiquiatria_psiquiatria_infantojuvenil_y_conducta_alimentaria';
const other = 'psiquiatria_otros_temas_de_psiquiatria';
const psychiatry = bank.folders.find(folder => folder.id === 'psiquiatria');
if (!psychiatry) throw new Error('No se encontró la carpeta Psiquiatría.');

psychiatry.themeIds = [
  'psiquiatria_ansiedad_toc_y_trauma',
  'psiquiatria_personalidad_disociacion_y_somatizacion',
  'psiquiatria_trastornos_del_animo',
  'psiquiatria_consumo_de_sustancias',
  'psiquiatria_psicofarmacologia_y_urgencias_psiquiatricas',
  'psiquiatria_psicosis',
  other,
];

const names = new Map([
  ['psiquiatria_psicosis', 'Psicosis y esquizofrenia'],
  [other, 'Otros de Psiquiatría'],
]);
for (const theme of bank.themes) {
  if (names.has(theme.id)) theme.name = names.get(theme.id);
}

let merged = 0;
for (const question of bank.templates) {
  const metadata = question.sourceMetadata ?? {};
  const oldTheme = question.clinicalTheme ?? metadata.clinicalTheme;
  if (oldTheme === mergeIntoOther) {
    question.clinicalTheme = other;
    metadata.clinicalTheme = other;
    merged++;
  }
  if (Array.isArray(question.clinicalThemes)) {
    question.clinicalThemes = [...new Set(question.clinicalThemes.map(
      id => id === mergeIntoOther ? other : id,
    ))];
  }
  if (Array.isArray(question.clinicalPath)) {
    const last = question.clinicalPath.length - 1;
    if (question.clinicalPath[last] === 'Psiquiatría infantojuvenil y conducta alimentaria') {
      question.clinicalPath[last] = 'Otros de Psiquiatría';
    } else if (question.clinicalPath[last] === 'Otros temas de Psiquiatría') {
      question.clinicalPath[last] = 'Otros de Psiquiatría';
    } else if (
      question.clinicalPath[last] === 'Psicosis' &&
      (question.clinicalTheme ?? metadata.clinicalTheme) === 'psiquiatria_psicosis'
    ) {
      question.clinicalPath[last] = 'Psicosis y esquizofrenia';
    }
  }
  if (Object.keys(metadata).length > 0) question.sourceMetadata = metadata;
}

bank.version = 'clinical-2026-11-29-psychiatry-groups';
fs.writeFileSync(path, JSON.stringify(bank));
console.log(JSON.stringify({
  mergedQuestions: merged,
  visibleThemes: psychiatry.themeIds.length,
  themes: psychiatry.themeIds.map(id => ({
    id,
    name: bank.themes.find(theme => theme.id === id)?.name ?? id,
    count: bank.templates.filter(question =>
      (question.clinicalTheme ?? question.sourceMetadata?.clinicalTheme) === id,
    ).length,
  })),
  totalPsychiatryQuestions: psychiatry.themeIds.reduce((count, id) =>
    count + bank.templates.filter(question =>
      (question.clinicalTheme ?? question.sourceMetadata?.clinicalTheme) === id,
    ).length, 0),
}, null, 2));
