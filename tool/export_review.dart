import 'dart:io';
import 'dart:math';
import 'package:medicina_elemental/domain/bank.dart';
import 'package:medicina_elemental/domain/models.dart';

void main() {
  final bank = ContentBank(
    File('assets/content/laboratory.json').readAsStringSync(),
    includeDrafts: true,
  );
  final out = StringBuffer(
    '# Banco para revisión médica\n\nVersión: ${bank.version}. El estado de cada plantilla se toma del catálogo.\n\nLos ejemplos son una variante por plantilla. Revisar también todas las variantes del JSON y sus límites. La aprobación se registra en el JSON; este informe es una copia legible para auditoría.\n\n',
  );
  for (final t in bank.allTemplates) {
    _writeTemplate(out, bank, t, Random(42));
  }
  // Los patrones viven como catálogo local para compartir el mismo motor,
  // pero también deben aparecer en el informe editorial antes de distribuirse.
  for (final t in bank.clinicalPatterns) {
    _writeTemplate(out, bank, t, Random(42));
  }
  Directory('docs').createSync(recursive: true);
  File('docs/BANCO_REVISION.md').writeAsStringSync(out.toString());
  stdout.writeln('${bank.allTemplates.length} plantillas exportadas.');
}

void _writeTemplate(
  StringBuffer out,
  ContentBank bank,
  Map<String, dynamic> template,
  Random random,
) {
  final q = bank.instantiate(template, random);
  final status = template['status'] == 'approved'
      ? 'aprobado en catálogo local; requiere confirmación editorial'
      : template['status'];
  out.writeln(
    '## ${template['id']}\n\nTema: ${topicNames[q.topic] ?? q.topic} · Nivel ${q.level} · Estado: $status\n\n${q.context}\n\n${q.prompt}\n\n${q.reference}\n\n${q.title}\n\n${q.options.map((o) => '- $o').join('\n')}\n\nRespuesta: **${q.answer}**\n\n${q.explanation}\n\nFuente: ${q.sources.join('\n')}\n\nRevisor: pendiente. Fecha: pendiente.\n',
  );
}
