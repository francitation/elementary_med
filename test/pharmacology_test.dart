import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/application/controller.dart';
import 'package:medicina_elemental/domain/bank.dart';
import 'package:medicina_elemental/domain/pharmacology_rationales.dart';
import 'package:medicina_elemental/domain/selector.dart';
import 'core_test.dart' show FakeClock, MemoryRepository;

ContentBank pharmacologyBank() => ContentBank(
  File('assets/content/laboratory.json').readAsStringSync(),
  pharmacologyJson: File('assets/content/pharmacology.json').readAsStringSync(),
);

void main() {
  test('Fármacos muestra mecanismos simples también en sesiones guardadas', () {
    expect(
      pharmacologyRationaleFor('atropina-intoxicacion-colinergica'),
      contains('exceso de acetilcolina'),
    );
    expect(
      pharmacologyRationaleFor('bicarbonato-toxicidad-canales-sodio'),
      contains('bloqueo de canales de sodio'),
    );
    expect(
      pharmacologyRationaleFor('dosis-escrita-adrenalina-anafilaxia'),
      contains('abrir bronquios'),
    );
    expect(
      pharmacologyRationaleFor('dosis-escrita-naloxona-toxicidad'),
      contains('recuperar la respiración'),
    );
    expect(
      pharmacologyRationaleFor('pharm:procainamida-fa-preexcitada-estable'),
      contains('vía accesoria'),
    );
    expect(
      pharmacologyRationaleFor('pharm:dosis-procainamida-fa-preexcitada'),
      contains('monitorización continua'),
    );
    expect(
      pharmacologyRationaleFor('pharm:bradicardia-sintomatica-rescate'),
      contains('marcapaso transcutáneo'),
    );
    expect(
      pharmacologyRationaleFor('pharm:furosemida-edema-pulmonar-congestion'),
      contains('sobrecarga de volumen'),
    );
    final paragraph = pharmacologyRationaleFor(
      'pharm:bicarbonato-toxicidad-canales-sodio',
      questionExplanation:
          'La tabla aportada amplía el bicarbonato a toxicidad por bloqueadores de canales de sodio; tratar con apoyo toxicológico y monitorización.',
    );
    expect(paragraph, contains('alcaliniza la sangre'));
    expect(paragraph, contains('apoyo toxicológico'));
    expect(paragraph, isNot(contains('tabla aportada')));
  });

  test('Urgencias usa nomenclatura hiperkalemia/hipokalemia en pantalla', () {
    final bank = pharmacologyBank();
    final visibleText = bank.templates
        .where((item) => item['moduleId'] == 'pharmacology')
        .map((item) {
          final references = item['references'] is List
              ? (item['references'] as List).join(' ')
              : '';
          return [
            item['prompt'],
            item['context'],
            item['explanation'],
            references,
          ].join(' ');
        })
        .join(' ')
        .toLowerCase();

    expect(visibleText, contains('hiperkalemia'));
    expect(visibleText, contains('hipokalemia'));
    expect(visibleText, isNot(contains('potasemia')));
  });

  test(
    'sedation and induction distractors stay in the same medication group',
    () {
      final bank = pharmacologyBank();
      const expectedOptions = {
        'Ketamina',
        'Midazolam',
        'Propofol',
        'Etomidato',
      };
      const ids = {
        'ph_rsi_ketamine',
        'ph_midazolam_rsi',
        'ph_midazolam_procedural_sedation',
        'ph_midazolam_agitation',
        'ph_ketamine_procedural_sedation',
        'ph_ketamine_agitation',
      };
      for (final id in ids) {
        final template = bank.templates.firstWhere(
          (item) => item['id'] == id,
        );
        final options = List<String>.from(template['options'] as List);
        expect(options, unorderedEquals(expectedOptions));
        expect(options, contains(template['answer']));
      }
    },
  );

  test('Taquiarritmias inestables usan energía y sincronización correctas', () {
    final bank = pharmacologyBank();
    final expectedAnswers = {
      'ph_unstable_af_cardioversion':
          'Cardioversión eléctrica sincronizada a 200 J',
      'ph_unstable_flutter_cardioversion':
          'Cardioversión eléctrica sincronizada a 200 J',
      'ph_unstable_svt_cardioversion':
          'Cardioversión eléctrica sincronizada a 100 J',
      'ph_unstable_monomorphic_vt_cardioversion':
          'Cardioversión eléctrica sincronizada a 100 J',
      'ph_unstable_polymorphic_vt_defibrillation':
          'Descarga no sincronizada de alta energía (desfibrilación)',
    };

    for (final entry in expectedAnswers.entries) {
      final template = bank.template(entry.key);
      expect(template['answer'], entry.value, reason: entry.key);
      expect(template['references'], isNotEmpty, reason: entry.key);
      final question = bank.instantiate(template, Random(11));
      expect(question.options, contains(entry.value), reason: entry.key);
    }
  });

  test('TSV estable prioriza maniobras vagales y escalona adenosina', () {
    final bank = pharmacologyBank();
    final vagalFirst = bank.template('ph_svt_adenosine');
    expect(vagalFirst['context'], contains('maniobras vagales'));
    expect(vagalFirst['explanation'], contains('Si no funciona'));

    final firstDose = bank.template('dose_adenosine_svt');
    final secondDose = bank.template('dose_adenosine_svt_second');
    expect(firstDose['answer'], contains('6 mg IV'));
    expect(firstDose['answer'], contains('bolo rápido'));
    expect(secondDose['answer'], contains('12 mg IV'));
    expect(secondDose['answer'], contains('bolo rápido'));
    for (final dose in [firstDose, secondDose]) {
      expect(dose['references'], isNotEmpty);
      expect((dose['references'] as List).join(' '), contains('cpr.heart.org'));
    }
  });

  test('FA y TV estable reconocen bloqueadores e infusiones con límites', () {
    final bank = pharmacologyBank();
    final verapamil = bank.template('dose_verapamil_af_rate_control');
    final metoprolol = bank.template('dose_metoprolol_af_rate_control');
    expect(verapamil['answer'], contains('5 mg'));
    expect(metoprolol['answer'], contains('5 mg'));
    expect(
      bank.template('ph_rate_control_verapamil_af')['context'],
      contains('sin preexcitación'),
    );

    final wideQrs = bank.template('ph_stable_regular_wide_qrs_options');
    expect(
      wideQrs['context'],
      contains('TV monomorfa hasta aclarar'),
    );
    expect(
      wideQrs['correctAnswers'],
      containsAll(['Procainamida', 'Amiodarona']),
    );
    final procainamide = bank.template('dose_procainamide_stable_wide_qrs');
    expect(procainamide['answer'], contains('17 mg/kg'));
    expect(procainamide['answer'], contains('hipotensión'));
    final amiodarone = bank.template('dose_amiodarone_stable_wide_qrs');
    expect(amiodarone['answer'], contains('150 mg IV en 10 min'));
    expect(amiodarone['answer'], contains('1 mg/min'));
  });

  test('Urgencias has a separate adaptive inventory of adult questions', () {
    final bank = pharmacologyBank();
    final selector = AdaptiveSelector(bank);
    final medicine = selector.candidates(
      const [],
      topic: 'urgencias',
      level: 1,
      moduleId: 'pharmacology',
    );
    final laboratory = selector.candidates(const [], level: 1);
    expect(medicine, hasLength(32 + 56 + 58 + 20));
    expect(
      medicine.every((item) => item['moduleId'] == 'pharmacology'),
      isTrue,
    );
    expect(
      laboratory.every((item) => item['moduleId'] != 'pharmacology'),
      isTrue,
    );
    final doseTemplates = List<Map<String, dynamic>>.from(
      bank.pharmacologyData!['doseTemplates'],
    );
    final doseConcepts = doseTemplates
        .map((item) => 'pharm:${item['conceptId']}')
        .toSet();
    final doseCandidates = selector.candidates(
      const [],
      topic: 'urgencias',
      level: 1,
      concepts: doseConcepts,
      moduleId: 'pharmacology',
    );
    expect(doseCandidates, hasLength(58));
    expect(
      doseCandidates.every((item) => item['taskType'] == 'dose_recognition'),
      isTrue,
    );
    final entryTemplates = List<Map<String, dynamic>>.from(
      bank.pharmacologyData!['doseEntryTemplates'],
    );
    final entryConcepts = entryTemplates
        .map((item) => 'pharm:${item['conceptId']}')
        .toSet();
    final entryCandidates = selector.candidates(
      const [],
      topic: 'urgencias',
      level: 1,
      concepts: entryConcepts,
      moduleId: 'pharmacology',
    );
    expect(entryCandidates, hasLength(20));
    expect(
      entryCandidates.every((item) => item['taskType'] == 'dose_entry'),
      isTrue,
    );
    expect(
      bank.templates.where((item) => item['moduleId'] == 'pharmacology'),
      hasLength(32 + 56 + 58 + 20),
    );
    expect(bank.pharmacologyData?['drugData'], hasLength(45));
    expect(bank.pharmacologyData?['indicationTemplates'], hasLength(56));
    expect(bank.pharmacologyData?['doseTemplates'], hasLength(58));
    expect(bank.pharmacologyData?['doseEntryTemplates'], hasLength(20));
    expect(
      bank.pharmacologyData!['indicationTemplates'].any(
        (item) => item['id'] == 'ph_magnesium_symptomatic_hypomagnesemia',
      ),
      isFalse,
    );
    final magnesiumDoseCards = (bank.pharmacologyData!['doseTemplates'] as List)
        .where((item) =>
            (item['id'] as String).startsWith('dose_magnesium_hypomagnesemia_'));
    expect(magnesiumDoseCards, hasLength(2));
    final magnesiumAmpoule = bank.template('dose_magnesium_ampoule_presentation');
    expect(magnesiumAmpoule['prompt'], contains('25% (5 mL)'));
    expect(magnesiumAmpoule['answer'], '1,25 g');
    expect(magnesiumAmpoule['explanation'], contains('250 mg/mL'));
    expect(
      medicine.map((item) => item['conceptId']).toSet(),
      hasLength(medicine.length),
    );
    for (final template in [
      ...bank.pharmacologyData!['indicationTemplates'],
      ...bank.pharmacologyData!['doseTemplates'],
      ...bank.pharmacologyData!['doseEntryTemplates'],
    ]) {
      final question = bank.instantiate(template, Random(11));
      expect(question.moduleId, 'pharmacology');
      expect(
        question.skillId,
        template['taskType'] == 'dose_entry'
            ? 'dose_entry'
            : template['taskType'] == 'dose_recognition'
            ? 'dose_recognition'
            : 'treatment_selection',
      );
      if (question.presentationKind == 'dose_input') {
        expect(question.numericAnswer.length, inInclusiveRange(1, 2));
        expect(question.inputUnit, isNotEmpty);
      } else {
        expect(question.options, containsAll(question.correctAnswers));
      }
      expect(question.sources, isNotEmpty);
    }
    final adrenaline = bank.instantiate(
      bank.template('ph_anaphylaxis_adrenaline'),
      Random(7),
    );
    expect(
      adrenaline.sources.any(
        (source) =>
            source.contains('Material docente aportado') &&
            source.contains('0.3–0.5 mg IM'),
      ),
      isTrue,
    );
    expect(
      adrenaline.sources.any(
        (source) =>
            source.contains('Papeo Urgencias') &&
            source.contains('dejar 7 mL/min'),
      ),
      isTrue,
    );
  });

  test('fármacos con dosis terapéutica tienen tarjeta y paracetamol queda solo en intoxicación', () {
    final bank = pharmacologyBank();
    final drugs = (bank.pharmacologyData!['drugData'] as List)
        .cast<Map<String, dynamic>>();
    final doseNames = (bank.pharmacologyData!['doseAliases'] as Map)
        .values
        .cast<String>()
        .toSet();
    expect(drugs, hasLength(45));
    for (final drug in drugs.where((drug) => drug['name'] != 'Paracetamol')) {
      final aliases = (drug['aliases'] as List).cast<String>();
      expect(
        doseNames.intersection(aliases.toSet()),
        isNotEmpty,
        reason: drug['name'] as String,
      );
    }
    expect(
      bank.pharmacologyData!['templates'].any(
        (item) => item['id'] == 'ph_paracetamol_nac',
      ),
      isTrue,
    );
    expect(
      (bank.pharmacologyData!['doseTemplates'] as List).any(
        (item) => (item['id'] as String).contains('paracetamol') &&
            (item['prompt'] as String).toLowerCase().contains('analges'),
      ),
      isFalse,
    );

    final doseCards = (bank.pharmacologyData!['doseTemplates'] as List)
        .cast<Map<String, dynamic>>();
    for (final card in doseCards) {
      expect(card['options'], hasLength(greaterThanOrEqualTo(3)),
          reason: card['id'] as String);
      expect(card['options'], contains(card['answer']),
          reason: card['id'] as String);
      expect(card['references'], isNotEmpty, reason: card['id'] as String);
      expect(card['explanation'], isNotEmpty, reason: card['id'] as String);
    }
  });

  test('La primera bolsa identifica explícitamente N-acetilcisteína', () {
    final template = pharmacologyBank()
        .pharmacologyData!['doseTemplates']
        .firstWhere((item) => item['id'] == 'dose_nac_acetaminophen_loading');

    expect(template['prompt'], contains('N-acetilcisteína (NAC)'));
    expect(template['context'], contains('tres bolsas de NAC'));
  });

  test('Urgencias excludes obstetric eclampsia content', () {
    final bank = pharmacologyBank();
    final templates = [
      ...bank.pharmacologyData!['templates'],
      ...bank.pharmacologyData!['indicationTemplates'],
      ...bank.pharmacologyData!['doseTemplates'],
      ...bank.pharmacologyData!['doseEntryTemplates'],
    ];
    final visibleContent = templates
        .map((item) => [
          item['prompt'],
          item['context'],
          item['answer'],
          item['explanation'],
        ].join(' '))
        .join(' ')
        .toLowerCase();

    expect(visibleContent, isNot(contains('eclampsia')));
    expect(visibleContent, isNot(contains('puerperio')));
  });

  test('FA preexcitada distingue procainamida de los fármacos que se evitan', () {
    final bank = pharmacologyBank();
    final stable = bank.instantiate(
      bank.template('ph_preexcited_af_procainamide'),
      Random(5),
    );
    expect(stable.answer, 'Procainamida');

    final avoid = bank.instantiate(
      bank.template('ph_preexcited_af_avoid_av_blockers'),
      Random(5),
    );
    expect(
      avoid.correctAnswers,
      containsAll([
        'Metoprolol',
        'Diltiazem',
        'Adenosina',
        'Digoxina',
        'Amiodarona IV',
      ]),
    );
    expect(avoid.correctAnswers, isNot(contains('Sulfato de magnesio')));

    final procainamideDose = bank.instantiate(
      bank.pharmacologyData!['doseTemplates'].firstWhere(
        (item) => item['id'] == 'dose_procainamide_preexcited_af',
      ),
      Random(5),
    );
    expect(procainamideDose.answer, contains('20–50 mg/min'));
    final writtenDose = bank.instantiate(
      bank.pharmacologyData!['doseEntryTemplates'].firstWhere(
        (item) => item['id'] == 'write_procainamide_preexcited_af',
      ),
      Random(5),
    );
    expect(writtenDose.numericAnswer, [20, 50]);
    expect(writtenDose.inputUnit, 'mg/min');
  });

  test('respiratory cards distinguish asthma, COPD, edema and anaphylaxis', () {
    final bank = pharmacologyBank();
    final content = List<Map<String, dynamic>>.from(
      bank.pharmacologyData!['indicationTemplates'],
    );
    final ids = content.map((item) => item['id']).toSet();
    expect(ids, containsAll([
      'ph_prednisone_asthma_exacerbation',
      'ph_prednisone_copd_exacerbation',
      'ph_methylprednisolone_no_oral_route',
      'ph_furosemide_pulmonary_edema',
      'ph_chlorphenamine_anaphylaxis_skin_adjunct',
    ]));
    final anaphylaxis = content.singleWhere(
      (item) => item['id'] == 'ph_chlorphenamine_anaphylaxis_skin_adjunct',
    );
    expect(anaphylaxis['answer'], 'Clorfenamina');
    expect(anaphylaxis['explanation'], contains('nunca reemplaza'));
    expect(anaphylaxis['references'], isNotEmpty);
  });

  test(
    'numeric dose entry accepts decimal commas and stores the distinct skill',
    () async {
      final repository = MemoryRepository();
      final controller = StudyController(
        repository,
        pharmacologyBank(),
        clock: FakeClock(),
      );
      await controller.load();
      await controller.start(
        moduleId: 'pharmacology',
        topic: 'urgencias',
        level: 1,
        concepts: {'pharm:dosis-escrita-adrenalina-anafilaxia'},
      );
      final question = controller.session!.question;
      expect(question.presentationKind, 'dose_input');
      expect(question.skillId, 'dose_entry');
      expect(question.answer, '0.3|0.5');
      controller.questionVisible();
      await controller.answer('0,3|0,5');
      expect(repository.attempts.single.correct, isTrue);
      expect(repository.attempts.single.question.numericAnswer, [0.3, 0.5]);
    },
  );

  test(
    'multi-select options persist and a correct subset earns partial credit',
    () async {
      final repository = MemoryRepository();
      final controller = StudyController(
        repository,
        pharmacologyBank(),
        clock: FakeClock(),
      );
      await controller.load();
      expect(
        await controller.start(
          moduleId: 'pharmacology',
          topic: 'urgencias',
          level: 1,
          concepts: {'pharm:asma-grave-adjuntos'},
        ),
        isTrue,
      );
      final q = controller.session!.question;
      expect(q.presentationKind, 'multi_select');
      controller.questionVisible();
      final oneExpected = {q.correctAnswers.first};
      expect(await controller.saveSelectedOptions(oneExpected), isTrue);

      final restored = StudyController(
        repository,
        pharmacologyBank(),
        clock: FakeClock(),
      );
      await restored.load();
      expect(restored.session!.moduleId, 'pharmacology');
      expect(restored.session!.question.options, q.options);
      expect(restored.session!.selectedOptions.toSet(), oneExpected);
      restored.resume();
      restored.questionVisible();
      await restored.answerMultiple(oneExpected);

      final attempt = repository.attempts.single;
      expect(attempt.correct, isFalse);
      expect(attempt.partialCredit, 0.5);
      expect(attempt.reason, 'partial');
      expect(attempt.selectedOptions, oneExpected.toList()..sort());
      expect(restored.session!.partial, 1);
      expect(restored.session!.errors, 0);
      expect(
        jsonDecode(jsonEncode(restored.session!.toJson()))['moduleId'],
        'pharmacology',
      );
    },
  );

  test('selecting any wrong option gives zero partial credit', () async {
    final repository = MemoryRepository();
    final controller = StudyController(
      repository,
      pharmacologyBank(),
      clock: FakeClock(),
    );
    await controller.start(
      moduleId: 'pharmacology',
      topic: 'urgencias',
      level: 1,
      concepts: {'pharm:asma-grave-adjuntos'},
    );
    final q = controller.session!.question;
    controller.questionVisible();
    final wrongSet = {
      q.correctAnswers.first,
      q.options.firstWhere((item) => !q.correctAnswers.contains(item)),
    };
    await controller.answerMultiple(wrongSet);
    expect(repository.attempts.single.correct, isFalse);
    expect(repository.attempts.single.partialCredit, 0);
    expect(repository.attempts.single.reason, 'answer');
  });
}
