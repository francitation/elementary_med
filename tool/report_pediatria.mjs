import fs from 'node:fs';

const reports = JSON.parse(fs.readFileSync('build_today/drive_banks/import-report.json', 'utf8'));
const lines = [
  '# Importación inicial de Pediatría', '',
  'Las preguntas se copiaron de las recopilaciones de Drive. Las claves corresponden a las indicadas en los documentos. Las categorías de análisis quedan como «Sin clasificar».', '',
  '| Documento | Entradas | Nuevas | Coincidencias | Pendientes |',
  '|---|---:|---:|---:|---:|',
];
for (const report of reports) {
  lines.push(`| ${report.file} | ${report.total} | ${report.added} | ${report.duplicates} | ${report.pending.length} |`);
}
lines.push('', '## Entradas pendientes', '', 'Los números corresponden a la numeración de cada documento recopilatorio.', '');
for (const report of reports.filter(item => item.pending.length)) {
  lines.push(`### ${report.file}`, '');
  for (const item of report.pending) lines.push(`- Pregunta ${item.number}: ${item.reason}.`);
  lines.push('');
}
lines.push('La pregunta existente CL-553 quedó pendiente por claves contradictorias entre fuentes.', '');
fs.writeFileSync('docs/pediatria_importacion.md', lines.join('\n'));
