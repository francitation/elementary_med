import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/application/content_loader.dart';

void main() {
  test('prepara el banco completo en segundo plano y conserva sus filtros', () async {
    final bank = await loadContentBankInBackground(
      laboratoryJson: File('assets/content/laboratory.json').readAsStringSync(),
      referenceJson: File('assets/content/laboratory_pagana.json').readAsStringSync(),
      pharmacologyJson: File('assets/content/pharmacology.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    expect(bank.clinicalTemplates, isNotEmpty);
    expect(bank.clinicalFolders, isNotEmpty);
    expect(
      bank.templates.any((q) => q['sourceMetadata']?['shortCode'] == 'CL-2251'),
      isFalse,
    );
    expect(
      bank.templates.any((q) => q['sourceMetadata']?['shortCode'] == 'CL-5057'),
      isTrue,
    );
  });

  test('los contenidos dañados siguen provocando un error recuperable', () async {
    await expectLater(
      loadContentBankInBackground(
        laboratoryJson: '{}',
        referenceJson: 'no es json',
        pharmacologyJson: '{}',
        clinicalJson: '{}',
      ),
      throwsFormatException,
    );
  });
}
