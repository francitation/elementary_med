import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/domain/reference_catalog.dart';
import 'package:medicina_elemental/domain/reference_evaluator.dart';
import 'package:medicina_elemental/domain/models.dart';

void main() {
  late ReferenceCatalog catalog;

  setUp(() {
    final raw = File(
      'assets/content/laboratory_pagana.json',
    ).readAsStringSync();
    catalog = ReferenceCatalog.fromJson(jsonDecode(raw));
  });

  test('Pagana catalog loads with traceability and no structural errors', () {
    expect(catalog.catalogStatus, 'personal_use');
    expect(catalog.catalogVersion, '2026.10.04-pagana-lactate-acid-base.1');
    expect(
      catalog.sourceManifest['sha256'],
      '09F36C58E81C297D49C94ACE1CA18DAFCCA501006540CDF652881B048AEF857E',
    );
    expect(catalog.validate(), isEmpty);
    expect(
      catalog.analytes.map((a) => a.category).toSet(),
      containsAll({
        'lipids',
        'coagulation',
        'blood_gas',
        'renal',
        'hepatic',
        'differential',
        'urinalysis',
      }),
    );
  });

  test('critical records preserve Pagana operators exactly', () {
    ReferenceRecord record(String id) =>
        catalog.criticalRecords.firstWhere((item) => item.id == id);

    final potassium = record('critical_potassium');
    expect(potassium.criticalLow, 3);
    expect(potassium.criticalLowOperator, '<');
    expect(potassium.criticalHigh, 6.1);
    expect(potassium.criticalHighOperator, '>');

    final pocGlucose = record('critical_poc_glucose');
    expect(pocGlucose.criticalLowOperator, '<=');
    expect(pocGlucose.criticalHighOperator, '>=');

    final qualitative = record('critical_direct_coombs');
    expect(qualitative.qualitativeCritical, 'Positivo');
    expect(qualitative.resultType, ReferenceResultType.qualitative);
    expect(qualitative.unit, isNull);
  });

  test('gas references keep arterial and venous specimens distinct', () {
    final gas = catalog.analyte('gas_pco2')!;
    expect(gas.references, hasLength(2));
    expect(gas.references.map((r) => r.specimen).toSet(), {
      'sangre arterial',
      'sangre venosa',
    });
    expect(gas.references.map((r) => r.normalLow).toSet(), {35, 40});
  });

  test('differential stores percentage and absolute counts separately', () {
    final neutrophils = catalog.analyte('differential_neutrophils')!;
    final ids = neutrophils.references.map((r) => r.id).toSet();
    expect(ids, contains('differential_neutrophils_percent_adult'));
    expect(ids, contains('differential_neutrophils_absolute_adult'));
    expect(
      neutrophils.references.map((r) => r.unit).toSet(),
      containsAll({'%', '/mm³'}),
    );
  });

  test('pending source records cannot silently become active', () {
    final pending = catalog.references
        .where((r) => r.verificationStatus == 'pending_source')
        .toList();
    expect(pending, isNotEmpty);
    expect(catalog.analytes.where((a) => a.enabled), isNotEmpty);
    expect(catalog.analyte('lipid_non_hdl')!.enabled, isFalse);
    expect(catalog.analyte('coagulation_pt')!.enabled, isFalse);
  });

  test('catalog survives a JSON round trip without losing operators', () {
    final restored = ReferenceCatalog.fromJson(catalog.toJson());
    restored.validateOrThrow();
    expect(
      restored.criticalRecords
          .firstWhere((r) => r.id == 'critical_sodium')
          .criticalLowOperator,
      '<',
    );
  });

  test(
    'evaluator respects inclusive and exclusive normal and critical bounds',
    () {
      final sodium = catalog.criticalRecords.firstWhere(
        (r) => r.id == 'critical_sodium',
      );
      expect(evaluateNumericReference(sodium, 120).isCritical, false);
      expect(evaluateNumericReference(sodium, 119.9).isCritical, true);
      expect(evaluateNumericReference(sodium, 160).isCritical, false);
      expect(evaluateNumericReference(sodium, 160.1).isCritical, true);

      final vldl = catalog.analyte('lipid_vldl')!.references.single;
      expect(
        evaluateNumericReference(vldl, 7).classification,
        ReferenceClassification.within,
      );
      expect(
        evaluateNumericReference(vldl, 32).classification,
        ReferenceClassification.within,
      );
    },
  );

  test(
    'question snapshots may carry a reference identity without breaking old fields',
    () {
      const question = Question(
        id: 'q',
        templateId: 'template',
        conceptId: 'concept',
        topic: 'gasometria',
        version: 'v1',
        title: 'pH',
        prompt: '7,20',
        context: 'sangre arterial',
        reference: '7,35-7,45',
        explanation: 'pH bajo',
        level: 1,
        options: ['Bajo', 'Normal', 'Alto'],
        sources: ['Pagana 2015, p. 576'],
        answer: 'Bajo',
        referenceId: 'gas_ph_arterial_adult',
        referenceVersion: '2026.09.21-pagana.1',
        referenceContext: 'adulto · sangre arterial',
      );
      final restored = Question.fromJson(question.toJson());
      expect(restored.referenceId, 'gas_ph_arterial_adult');
      expect(restored.referenceVersion, '2026.09.21-pagana.1');
      expect(restored.referenceContext, contains('arterial'));
    },
  );
}
