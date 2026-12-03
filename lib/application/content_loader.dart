import 'dart:convert';
import 'dart:isolate';

import '../domain/bank.dart';
import '../domain/reference_catalog.dart';

/// Prepara y valida los catálogos fuera del hilo que dibuja la interfaz.
Future<ContentBank> loadContentBankInBackground({
  required String laboratoryJson,
  required String referenceJson,
  required String pharmacologyJson,
  String? clinicalJson,
  String? clinicalIndexJson,
  bool includeDrafts = false,
}) => Isolate.run(() {
  final referenceCatalog = ReferenceCatalog.fromJsonString(referenceJson);
  referenceCatalog.validateOrThrow();
  return ContentBank(
    laboratoryJson,
    includeDrafts: includeDrafts,
    includeReferenceDrafts: includeDrafts,
    referenceCatalog: referenceCatalog,
    pharmacologyJson: pharmacologyJson,
    clinicalJson: clinicalJson,
    clinicalIndexJson: clinicalIndexJson,
  );
});

/// Decodifica un fragmento de Clínica sin ocupar el hilo de la interfaz.
Future<Map<String, dynamic>> decodeClinicalChunkInBackground(String source) =>
    Isolate.run(() => Map<String, dynamic>.from(jsonDecode(source) as Map));
