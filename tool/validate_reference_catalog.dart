import 'dart:convert';
import 'dart:io';

import 'package:medicina_elemental/domain/reference_catalog.dart';

void main() {
  final file = File('assets/content/laboratory_pagana.json');
  final catalog = ReferenceCatalog.fromJson(
    jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
  );
  final errors = catalog.validate();
  stdout.writeln(
    'Catálogo ${catalog.catalogVersion}: '
    '${catalog.analytes.length} analitos, '
    '${catalog.references.length} referencias, '
    '${catalog.criticalRecords.length} críticos',
  );
  if (errors.isNotEmpty) {
    stderr.writeln(errors.join('\n'));
    exitCode = 1;
    return;
  }
  stdout.writeln(
    'OK: sin errores estructurales. Estado: ${catalog.catalogStatus}.',
  );
}
