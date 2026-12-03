import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/domain/bank.dart';
import 'package:medicina_elemental/domain/reference_catalog.dart';
import 'package:medicina_elemental/domain/reference_tasks.dart';
import 'package:medicina_elemental/domain/selector.dart';
import 'package:medicina_elemental/domain/models.dart';
import 'package:medicina_elemental/domain/clinical_priority.dart';
import 'package:medicina_elemental/domain/reference_evaluator.dart';

void main() {
  late ReferenceCatalog catalog;

  setUp(() {
    catalog = ReferenceCatalog.fromJson(
      jsonDecode(
        File('assets/content/laboratory_pagana.json').readAsStringSync(),
      ),
    );
  });

  test('personal catalog exposes verified tasks but not pending records', () {
    final factory = ReferenceTaskFactory(catalog, random: Random(1));
    final tasks = factory
        .eligible(kind: ReferenceTaskKind.criticality)
        .toList();
    expect(tasks, isNotEmpty);
    expect(tasks.any((item) => item.id == 'critical_sodium'), isTrue);
    expect(tasks.any((item) => item.id == 'lipid_non_hdl_pending'), isFalse);
  });

  test('preview mode exposes every structurally usable reference task', () {
    final factory = ReferenceTaskFactory(
      catalog,
      random: Random(8),
      includeUnapproved: true,
    );
    final templates = factory.templates();
    expect(templates, isNotEmpty);
    expect(
      templates.any((item) => item['referenceId'] == 'critical_sodium'),
      isTrue,
    );
    expect(
      templates.any((item) => item['referenceId'] == 'urine_glucose_fresh'),
      isTrue,
    );
    expect(templates.every((item) => item['status'] == 'draft'), isTrue);
  });

  test('new laboratory blocks expose N0 familiarization tasks', () {
    final factory = ReferenceTaskFactory(
      catalog,
      random: Random(9),
      includeUnapproved: true,
    );
    final templates = factory
        .templates()
        .where((item) => item['referenceTaskKind'] == 'familiarization')
        .toList();
    expect(templates, isNotEmpty);
    expect(templates.every((item) => item['level'] == 0), isTrue);
    for (final id in [
      'lipid_vldl_adult',
      'coagulation_aptt_adult',
      'gas_ph_arterial_adult',
      'hepatic_bilirubin_total_adult',
      'differential_neutrophils_percent_adult',
      'urine_glucose_fresh',
      'critical_sodium',
    ]) {
      expect(
        templates.any((item) => item['referenceId'] == id),
        isTrue,
        reason: 'Falta familiarización N0 para $id',
      );
    }

    final vldl = catalog.analyte('lipid_vldl')!.references.single;
    final question = factory.instantiate(
      vldl,
      kind: ReferenceTaskKind.familiarization,
      level: 0,
    );
    expect(question.level, 0);
    expect(question.reference, contains('7–32'));
    expect(question.options, ['Alto', 'Dentro del intervalo', 'Bajo']);
  });

  test(
    'N0 selector and preparation lines work for every new catalog block',
    () {
      final bankJson =
          jsonDecode(File('assets/content/laboratory.json').readAsStringSync())
              as Map<String, dynamic>;
      final bank = ContentBank(
        jsonEncode(bankJson),
        includeDrafts: true,
        includeReferenceDrafts: true,
        referenceCatalog: catalog,
      );
      final selector = AdaptiveSelector(bank, random: Random(12));
      for (final topic in [
        'lipids',
        'coagulation',
        'blood_gas',
        'hepatic',
        'differential',
        'urinalysis',
        'critical_values',
      ]) {
        final candidates = selector.candidates(
          const [],
          topics: {topic},
          level: 0,
        );
        expect(candidates, isNotEmpty, reason: 'Sin tareas N0 para $topic');
        final question = selector.next(const [], topics: {topic}, level: 0);
        expect(question.level, 0);
      }
      expect(
        bank.normalReferenceLines(topics: {'lipids'}),
        contains(startsWith('VLDL:')),
      );
    },
  );

  test('critical task preserves source identity and exact criterion', () {
    final record = catalog.criticalRecords.firstWhere(
      (item) => item.id == 'critical_potassium',
    );
    final question = ReferenceTaskFactory(
      catalog,
      random: Random(2),
    ).instantiate(record);
    expect(question.referenceId, record.id);
    expect(question.referenceVersion, catalog.catalogVersion);
    expect(question.skillId, 'criticality');
    expect(question.answer, 'Crítico');
    expect(question.reference, contains('< 3'));
    expect(question.reference, contains('> 6,1'));
    expect(question.level, 1);
  });

  test('lactate uses acid-base topic and intermediate clinical priority', () {
    final lactate = catalog.analyte('metabolic_lactate')!.references.single;
    expect(lactate.normalLow, isNull);
    expect(lactate.normalHigh, 2);
    expect(lactate.normalHighOperator, '<');
    expect(lactate.unit, 'mmol/L');
    expect(
      ClinicalPriorities.forAnalyte('metabolic_lactate'),
      ClinicalPriority.intermediate,
    );

    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      referenceCatalog: catalog,
    );
    final selector = AdaptiveSelector(bank, random: Random(19));
    final basicCandidates = selector.candidates(
      const [],
      topics: {'blood_gas'},
      clinicalPriorityLevel: ClinicalPriority.basic.value,
    );
    final intermediateCandidates = selector.candidates(
      const [],
      topics: {'blood_gas'},
      clinicalPriorityLevel: ClinicalPriority.intermediate.value,
    );
    expect(
      basicCandidates.any((item) => item['referenceId'] == lactate.id),
      isFalse,
    );
    expect(
      intermediateCandidates.any((item) => item['referenceId'] == lactate.id),
      isTrue,
    );

    final factory = ReferenceTaskFactory(catalog, random: Random(42));
    final classification = factory.instantiate(
      lactate,
      kind: ReferenceTaskKind.classification,
    );
    expect(classification.topic, 'blood_gas');
    expect(classification.options, ['Alto', 'Dentro del intervalo']);

    final recall = factory.instantiate(
      lactate,
      kind: ReferenceTaskKind.rangeRecall,
      level: 3,
    );
    expect(recall.answer, '|<2');
    expect(recall.presentationKind, 'range');

    final critical = catalog.criticalRecords.firstWhere(
      (item) => item.id == 'critical_lactate',
    );
    expect(critical.criticalHigh, 4);
    expect(critical.criticalHighOperator, '>');
    expect(evaluateNumericReference(critical, 4).isCritical, isFalse);
    expect(evaluateNumericReference(critical, 4.01).isCritical, isTrue);
    final criticalQuestion = factory.instantiate(critical);
    expect(criticalQuestion.topic, 'blood_gas');
    expect(criticalQuestion.reference, contains('> 4'));
    expect(
      ClinicalPriorities.forCriticalRecord('critical_lactate'),
      ClinicalPriority.intermediate,
    );
  });

  test(
    'classification and range-recall tasks use the same reference record',
    () {
      final vldl = catalog.analyte('lipid_vldl')!.references.single;
      final factory = ReferenceTaskFactory(catalog, random: Random(3));
      final classification = factory.instantiate(
        vldl,
        kind: ReferenceTaskKind.classification,
      );
      expect(
        classification.answer,
        anyOf('Bajo', 'Dentro del intervalo', 'Alto'),
      );
      expect(classification.options, ['Alto', 'Dentro del intervalo', 'Bajo']);
      expect(classification.referenceId, vldl.id);

      final ph = catalog.analyte('gas_ph')!.references.first;
      final recall = factory.instantiate(
        ph,
        kind: ReferenceTaskKind.rangeRecall,
        level: 3,
      );
      expect(recall.presentationKind, 'range');
      expect(recall.answer, '>=7,35|<=7,45');
      expect(recall.options, isEmpty);
    },
  );

  test('verified added analytes expose N0-N3 tasks and fixed categories', () {
    final factory = ReferenceTaskFactory(catalog, random: Random(2));
    final lipase = catalog.analyte('pancreatic_lipase')!.references.single;
    final templates = factory.templates().where(
      (template) => template['referenceId'] == lipase.id,
    );
    expect(
      templates.map((template) => template['level']).toSet(),
      containsAll([0, 1, 2, 3]),
    );
    final n2 = factory.instantiate(
      lipase,
      kind: ReferenceTaskKind.boundaryDiscrimination,
      level: 2,
    );
    expect(n2.options, ['Alto', 'Dentro del intervalo', 'Bajo']);
    expect(n2.skillId, 'boundary_discrimination');
    expect(
      ClinicalPriorities.forAnalyte('urine_leukocyte_esterase'),
      ClinicalPriority.intermediate,
    );
    expect(
      ClinicalPriorities.forAnalyte('hematology_haptoglobin'),
      ClinicalPriority.advanced,
    );
    expect(
      ClinicalPriorities.forAnalyte('hepatic_bilirubin_indirect'),
      ClinicalPriority.basic,
    );
  });

  test('qualitative analyte supports recall without a numeric field', () {
    final factory = ReferenceTaskFactory(catalog, random: Random(4));
    final nitrites = catalog.analyte('urine_nitrites')!.references.single;
    final question = factory.instantiate(
      nitrites,
      kind: ReferenceTaskKind.rangeRecall,
      level: 3,
    );
    expect(question.presentationKind, 'number');
    expect(question.options, isNotEmpty);
    expect(question.options, contains(question.answer));
  });

  test(
    'priority filtering is cumulative and contextual beta-hCG spans N2-N6',
    () {
      final bankJson =
          jsonDecode(File('assets/content/laboratory.json').readAsStringSync())
              as Map<String, dynamic>;
      final bank = ContentBank(jsonEncode(bankJson), referenceCatalog: catalog);
      final selector = AdaptiveSelector(bank, random: Random(12));
      final basicN1 = selector.candidates(
        const [],
        level: 1,
        clinicalPriorityLevel: ClinicalPriority.basic.value,
      );
      expect(
        basicN1.every(
          (template) =>
              selector.priorityLevelForTemplateId(template['id'] as String) ==
              ClinicalPriority.basic.value,
        ),
        isTrue,
      );
      expect(
        basicN1.any(
          (template) => template['referenceId'] == 'haptoglobin_adult_serum',
        ),
        isFalse,
      );
      final hcgPatterns = bank.clinicalPatterns
          .where((template) => (template['id'] as String).startsWith('hcg_'))
          .toList();
      expect(
        hcgPatterns.map((template) => template['level']).toSet(),
        containsAll([2, 4, 5, 6]),
      );
      expect(
        hcgPatterns.every(
          (template) =>
              selector.priorityLevelForTemplateId(template['id'] as String) ==
              ClinicalPriority.basic.value,
        ),
        isTrue,
      );
    },
  );

  test('generated numeric variants use readable, stable precision', () {
    final factory = ReferenceTaskFactory(catalog, random: Random(7));
    final vldl = catalog.analyte('lipid_vldl')!.references.single;
    final bilirubin = catalog
        .analyte('hepatic_bilirubin_total')!
        .references
        .single;

    final vldlQuestion = factory.instantiate(
      vldl,
      kind: ReferenceTaskKind.classification,
    );
    final bilirubinQuestion = factory.instantiate(
      bilirubin,
      kind: ReferenceTaskKind.classification,
    );

    expect(vldlQuestion.prompt, matches(RegExp(r'^VLDL \d+(,\d)? mg/dL$')));
    expect(
      bilirubinQuestion.prompt,
      matches(RegExp(r'^Bilirrubina total \d,\d{1,2} mg/dL$')),
    );
    expect(number(12345.678, maxDecimals: 1), '12.345,7');
  });

  test(
    'approved references enter the shared selector without a second engine',
    () {
      final bankJson =
          jsonDecode(File('assets/content/laboratory.json').readAsStringSync())
              as Map<String, dynamic>;
      final catalogJson =
          jsonDecode(
                File(
                  'assets/content/laboratory_pagana.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      catalogJson['catalog_status'] = 'approved';
      final record = (catalogJson['critical_records'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((item) => item['id'] == 'critical_ph');
      record['verification_status'] = 'approved';
      record['editorial_status'] = 'approved';
      record['reviewer'] = 'test';
      record['reviewed_at'] = '2026-09-21T00:00:00Z';

      final approvedCatalog = ReferenceCatalog.fromJson(catalogJson);
      final bank = ContentBank(
        jsonEncode(bankJson),
        referenceCatalog: approvedCatalog,
      );
      final selector = AdaptiveSelector(bank, random: Random(4));
      final candidates = selector.candidates(
        const [],
        topics: {'critical_values'},
        level: 1,
      );
      expect(
        candidates.any((item) => item['referenceTaskKind'] == 'criticality'),
        isTrue,
      );
      final question = selector.next(
        const [],
        topics: {'critical_values'},
        level: 1,
      );
      expect(question.referenceId, 'critical_ph');
      expect({'classification', 'criticality'}, contains(question.skillId));
    },
  );

  test('personal-use verified references enter the normal shared selector', () {
    final bankJson =
        jsonDecode(File('assets/content/laboratory.json').readAsStringSync())
            as Map<String, dynamic>;
    final bank = ContentBank(jsonEncode(bankJson), referenceCatalog: catalog);
    final selector = AdaptiveSelector(bank, random: Random(14));
    final candidates = selector.candidates(
      const [],
      topics: {'lipids'},
      level: 0,
    );
    expect(candidates, isNotEmpty);
    expect(
      candidates.any(
        (question) => question['referenceId'] == 'lipid_vldl_adult',
      ),
      isTrue,
    );
  });
}
