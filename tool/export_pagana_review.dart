import 'dart:convert';
import 'dart:io';

import 'package:medicina_elemental/domain/reference_catalog.dart';
import 'package:medicina_elemental/domain/models.dart' show number;

String _value(double? value) => value == null ? '—' : number(value);
String _cell(String? value) => (value ?? '—').replaceAll('|', '\\|');

void main() {
  final catalog = ReferenceCatalog.fromJson(
    jsonDecode(
      File('assets/content/laboratory_pagana.json').readAsStringSync(),
    ),
  );
  final records = catalog.analytes.expand((analyte) => analyte.references);
  final output = StringBuffer()
    ..writeln('# Revisión de ampliación Pagana')
    ..writeln()
    ..writeln(
      'Catálogo `${catalog.catalogVersion}` · estado `${catalog.catalogStatus}`',
    )
    ..writeln()
    ..writeln(
      'Este documento es una vista editorial. En uso personal, las filas verificadas se pueden estudiar; las pendientes siguen sin generar tareas.',
    )
    ..writeln()
    ..writeln(
      'Resumen: ${catalog.analytes.length} analitos · ${records.length} referencias · '
      '${records.where((record) => record.verificationStatus == 'verified_source').length} verificadas · '
      '${records.where((record) => record.verificationStatus == 'pending_source').length} pendientes · '
      '${catalog.criticalRecords.length} criterios críticos.',
    )
    ..writeln();

  for (final analyte in catalog.analytes) {
    output
      ..writeln('## ${analyte.category} · ${analyte.displayName}')
      ..writeln()
      ..writeln(
        '| ID | Normal | Ejemplo fuera de referencia | Crítico | Unidad | Población | Muestra | Fuente | Estado |',
      )
      ..writeln('|---|---|---|---|---|---|---|---|---|');
    for (final record in analyte.references) {
      final normal = [
        if (record.normalLow != null)
          '${record.normalLowOperator ?? '≥'} ${_value(record.normalLow)}',
        if (record.normalHigh != null)
          '${record.normalHighOperator ?? '≤'} ${_value(record.normalHigh)}',
        if (record.qualitativeNormal != null) record.qualitativeNormal!,
      ].join(' / ');
      final critical = [
        if (record.criticalLow != null)
          '${record.criticalLowOperator ?? '<'} ${_value(record.criticalLow)}',
        if (record.criticalHigh != null)
          '${record.criticalHighOperator ?? '>'} ${_value(record.criticalHigh)}',
        if (record.qualitativeCritical != null) record.qualitativeCritical!,
      ].join(' / ');
      output.writeln(
        '| `${record.id}` | ${_cell(normal)} | ${_cell(record.qualitativeAbnormalExample)} | ${_cell(critical)} | '
        '${_cell(record.unit)} | ${_cell(record.population)} | '
        '${_cell(record.specimen)} | ${_cell('${record.source}, p. ${record.sourcePage ?? 'pendiente'}')} | '
        '${record.verificationStatus} |',
      );
    }
    output.writeln();
  }

  output
    ..writeln('## Valores críticos · Recuadro 1-3')
    ..writeln()
    ..writeln('| ID | Criterio | Unidad | Muestra | Fuente | Estado |')
    ..writeln('|---|---|---|---|---|---|');
  for (final record in catalog.criticalRecords) {
    final criterion = [
      if (record.criticalLow != null)
        '${record.criticalLowOperator} ${_value(record.criticalLow)}',
      if (record.criticalHigh != null)
        '${record.criticalHighOperator} ${_value(record.criticalHigh)}',
      if (record.qualitativeCritical != null) record.qualitativeCritical!,
    ].join(' o ');
    output.writeln(
      '| `${record.id}` | ${_cell(criterion)} | ${_cell(record.unit)} | '
      '${_cell(record.specimen)} | ${record.source}, p. ${record.sourcePage ?? 'pendiente'} | '
      '${record.verificationStatus} |',
    );
  }
  output
    ..writeln()
    ..writeln('## Decisión editorial')
    ..writeln()
    ..writeln('- [ ] Aprobado para generar tareas')
    ..writeln('- [ ] Requiere corrección de fuente o unidad')
    ..writeln('- [ ] Mantener pendiente');

  File('docs/PAGANA_REVISION.md').writeAsStringSync(output.toString());
  stdout.writeln('Generado docs/PAGANA_REVISION.md');
}
