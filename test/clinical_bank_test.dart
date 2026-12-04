import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/domain/bank.dart';
import 'package:medicina_elemental/domain/models.dart';
import 'package:medicina_elemental/domain/selector.dart';

ContentBank _clinicalBank() => ContentBank(
  File('assets/content/laboratory.json').readAsStringSync(),
  pharmacologyJson: File('assets/content/pharmacology.json').readAsStringSync(),
  clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
);

void main() {
  test('conserva correcciones contrastadas de Gastroenterología', () {
    final bank = _clinicalBank();
    Map<String, dynamic> question(String code) => bank.clinicalTemplates
        .firstWhere((item) => item['sourceMetadata']['shortCode'] == code);
    expect(question('CL-5057')['answer'], 'Cirrosis biliar primaria');
    expect(question('CL-5026')['answer'], 'Vancomicina');
    expect(question('CL-5026')['options'], contains('Vancomicina'));
    expect(question('CL-5055')['prompt'], contains('VHC IgG(+)'));
    expect(question('CL-4565')['options'][4], contains('la LDH'));
    expect(question('CL-4567')['prompt'], contains('la VSG'));
    expect(question('CL-775')['prompt'], contains('Bilirrubina 7 mg/dl'));
    expect(question('CL-743')['prompt'], contains('39ºC'));
    expect(question('CL-974')['prompt'], contains('5 cm'));
    expect(question('CL-976')['prompt'], contains('35 x 30 mm'));
    expect(question('CL-737')['prompt'], startsWith('Un paciente de 40 años'));
    expect(question('CL-844')['prompt'], startsWith('Un paciente de 54 años'));
    expect(question('CL-5063')['prompt'], isNot(contains('ó it Al fí i')));
    expect(question('CL-808')['answer'], endsWith('líquido ascítico'));
    expect(question('CL-801')['answer'], 'Hepatitis C');
    expect(question('CL-894')['answer'], 'Iniciar hidratación oral y ciprofloxacino');
    expect(question('CL-805')['status'], 'pending');
  });
  test('recupera datos y alternativas del banco Resto de Medicina Interna', () {
    final bank = _clinicalBank();
    Map<String, dynamic> q(String code) => bank.clinicalTemplates
        .firstWhere((item) => item['sourceMetadata']['shortCode'] == code);
    expect(q('CL-1318')['prompt'], contains('20 kg'));
    expect(q('CL-3011')['answer'], contains('20 mm Hg'));
    expect(q('CL-3608')['answer'], contains('TSH'));
    expect(q('CL-5623')['answer'], contains('Postbroncodilatador'));
    expect(q('CL-4971')['answer'], 'Aumentar la insulina NPH matinal');
    expect(q('CL-5136')['answer'], 'Tos y edema facial y de extremidades superiores');
    expect(q('CL-5143')['answer'], 'Linfoma');
    expect(q('CL-5183')['answer'], 'Se contrae por consumir carne de cerdo mal cocida');
    expect(q('CL-4536')['answer'], 'Nefropatía membranosa');
    expect(q('CL-4941')['prompt'], contains('34ºC'));
    expect(q('CL-4951')['prompt'], contains('la TA de 120/70'));
    expect(q('CL-5493')['prompt'], startsWith('Un paciente de 56 años'));
    expect(q('CL-2756')['answer'], 'Debilidad de predominio proximal');
    expect(q('CL-5684')['answer'], 'Disminución de la relación VEF1/CVF');
    expect(q('CL-5693')['answer'], 'Abandonar el hábito tabáquico');
    expect(q('CL-5347')['prompt'], contains('PaCO2: 22 mmHg'));
    expect(q('CL-5428')['prompt'], contains('VEF1/CVF: 62%'));
    expect(q('CL-5436')['prompt'], contains('Post-almuerzo: 220 mg/dl'));
    expect(q('CL-5598')['prompt'], contains('CFV: 44%'));
    expect(q('CL-3549')['prompt'], contains('10 Kg de peso'));
    expect(q('CL-5634')['prompt'], contains('Sensibilidad: 0,8'));
  });
  test('los bancos recientes no muestran marcadores de pruebas antiguas', () {
    final items = _clinicalBank().templates.where(
      (item) => (item['version']?.toString() ?? '').contains('bancos-pendientes'),
    );
    expect(items, isNotEmpty);
    for (final item in items) {
      final prompt = item['prompt'] as String;
      expect(prompt, isNot(matches(RegExp(r'^Pregunta \d+ |^\d+ segundos |Puntúa \d+ sobre \d+', caseSensitive: false))));
      expect(item['options'], contains(item['answer']));
    }
  });
  test('las preguntas nuevas tienen categoría y se excluyen las incompletas', () {
    final bank = _clinicalBank();
    final versions = {
      'clinical-neurologia-v1', 'clinical-cardiologia-v1',
      'clinical-ginecologia-v1', 'clinical-obstetricia-v1',
      'clinical-cirugia-v1',
    };
    final items = bank.clinicalTemplates.where((item) => versions.contains(item['version']));
    expect(items.where((item) => item['sourceMetadata']['analysisCategory'] == 'Sin clasificar'), isEmpty);
    for (final code in ['CL-3067', 'CL-2864', 'CL-2865']) {
      final question = bank.clinicalTemplates.firstWhere((item) => item['sourceMetadata']['shortCode'] == code);
      expect(question['status'], 'pending');
      expect(bank.templates.any((item) => item['id'] == question['id']), isFalse);
    }
    final fibroid = bank.clinicalTemplates.firstWhere((item) => item['sourceMetadata']['shortCode'] == 'CL-3265');
    expect(fibroid['status'], 'personal_use');
    expect(fibroid['prompt'], contains('5 cm de diámetro'));
    expect(fibroid['options'][3], contains('la GnRH'));
    expect(fibroid['answer'], fibroid['options'][2]);
    final parkinson = bank.clinicalTemplates.firstWhere((item) => item['sourceMetadata']['shortCode'] == 'CL-2852');
    expect(parkinson['status'], 'personal_use');
    expect((parkinson['sourceMetadata']['allReferences'] as List).length, greaterThanOrEqualTo(3));
    final thyroid = bank.clinicalTemplates.firstWhere((item) => item['sourceMetadata']['shortCode'] == 'CL-3475');
    expect(thyroid['status'], 'personal_use');
    expect(thyroid['prompt'], startsWith('Respecto al carcinoma'));
    expect(thyroid['answer'], thyroid['options'][3]);
    final diagnostics = bank.clinicalTemplates.firstWhere((item) => item['sourceMetadata']['shortCode'] == 'CL-2782');
    expect(diagnostics['status'], 'personal_use');
    expect(diagnostics['topic'], 'salud_publica');
    expect(diagnostics['clinicalTheme'], 'salud_publica_pruebas_diagnosticas');
    expect(diagnostics['answer'], diagnostics['options'][1]);
    expect(File(diagnostics['sourceMetadata']['imageAsset'] as String).existsSync(), isTrue);
    final corrected = bank.clinicalTemplates.firstWhere((item) => item['sourceMetadata']['shortCode'] == 'CL-380');
    expect(corrected['status'], 'personal_use');
    expect(corrected['prompt'], contains('Triglicéridos: 570 mg/dl'));
    expect(corrected['sourceMetadata']['allReferences'], isNotEmpty);
  });
  test('la tanda de neurología conserva claves y procedencias', () {
    final bank = _clinicalBank();
    final questions = bank.clinicalTemplates.where(
      (item) => item['version'] == 'clinical-neurologia-v1',
    ).toList();
    expect(questions, hasLength(290));
    for (final question in questions) {
      expect(question['clinicalPath'], hasLength(4));
      expect(question['options'], hasLength(5));
      expect(question['options'], contains(question['answer']));
      expect(question['sourceMetadata']['allReferences'], isNotEmpty);
    }
  });
  test('Prueba 1 conserva procedencia, etiquetas y exclusiones', () {
    final bank = _clinicalBank();
    final questions = bank.clinicalTemplates.where(
      (item) => item['version'] == 'clinical-prueba1-v1',
    ).toList();
    expect(questions, hasLength(177));
    expect(questions.map((q) => q['id']).toSet(), hasLength(177));
    final allowed = {
      'Definiciones y mecanismos básicos',
      'Criterios y confirmación diagnóstica',
      'Tratamiento', 'Seguimiento', 'Complicaciones', 'Pronóstico',
      'Prevención y salud pública',
    };
    for (final q in questions) {
      final metadata = q['sourceMetadata'] as Map<String, dynamic>;
      expect(q['options'], hasLength(5));
      expect(q['options'], contains(q['answer']));
      expect(allowed, contains(metadata['analysisCategory']));
      expect(metadata['questionNumber'], isNotNull);
      expect(bank.clinicalFolders.any((folder) =>
          (folder['themeIds'] as List).contains(q['clinicalTheme'])), isTrue);
      expect(metadata['section'] != 'primera' ||
          ![4, 16, 39].contains(metadata['questionNumber']), isTrue);
    }
    final selector = AdaptiveSelector(bank, random: Random(17));
    final candidates = selector.candidates([], moduleId: 'clinical');
    expect(candidates.where((q) => q['version'] == 'clinical-prueba1-v1'),
        hasLength(176));
  });

  test('conserva las correcciones clínicas y ubica la imagen de CL-220', () {
    final bank = _clinicalBank();
    Map<String, dynamic> byCode(String code) => bank.clinicalTemplates
        .firstWhere((item) => item['sourceMetadata']['shortCode'] == code);
    expect(byCode('CL-380')['prompt'], contains('Triglicéridos: 570 mg/dl'));
    final thyroid = byCode('CL-336');
    expect(thyroid['options'][0], endsWith('nerviosismo y temblor'));
    expect(thyroid['options'][2], endsWith('disminución de la TSH'));
    expect(thyroid['options'][3], endsWith('disminución marcada de la TSH'));
    expect(thyroid['answer'], thyroid['options'][0]);
    expect(thyroid['correctAnswers'], [thyroid['options'][0]]);
    expect(byCode('CL-349')['prompt'], contains('aumento de volumen tiroideo'));
    expect(byCode('CL-063')['prompt'], contains('patrón obstructivo moderado'));
    expect(
      byCode('CL-020')['prompt'],
      contains('pO2 57 mm de Hg, pCO2 35 mm de Hg'),
    );
    expect(
      byCode('CL-406')['explanation'],
      contains('signos de deshidratación'),
    );
    expect(
      byCode('CL-346')['explanation'],
      contains('causa más frecuente de bocio'),
    );
    expect(
      byCode('CL-690')['explanation'],
      contains('cobertura para Chlamydia trachomatis'),
    );
    expect(byCode('CL-685')['explanation'], contains('El fluconazol'));
    final syphilis = byCode('CL-511');
    expect(syphilis['answer'], syphilis['options'][2]);
    expect(syphilis['correctAnswers'], [syphilis['options'][2]]);
    expect(syphilis['explanation'], contains('se trata antes de confirmar.'));
    expect(syphilis['explanation'], contains('El RPR puede usarse en lugar del VDRL'));
    final otitis = byCode('CL-220');
    final metadata = otitis['sourceMetadata'] as Map<String, dynamic>;
    expect(otitis['prompt'], contains(metadata['imageAfter']));
    expect(
      otitis['prompt'].split(metadata['imageAfter']).last,
      contains('La conducta más adecuada es:'),
    );
    expect(File(metadata['imageAsset'] as String).existsSync(), isTrue);
    expect(otitis['explanation'], contains('curvas A'));
    expect(
      bank.clinicalTemplates.any(
        (item) => item['sourceMetadata']['shortCode'] == 'CL-512',
      ),
      isFalse,
    );
  });

  test('sin practicar excluye intentos previos y mantiene el filtro', () {
    final bank = _clinicalBank();
    final selector = AdaptiveSelector(bank, random: Random(9));
    final pool = selector.candidates(
      [],
      moduleId: 'clinical',
      performanceFilter: 'unpracticed',
    );
    final first = bank.instantiate(pool.first, Random(1));
    final attempt = Attempt(
      id: 'intento',
      sessionId: 'sesion',
      mode: 'quick',
      question: first,
      selected: null,
      elapsedMs: null,
      timedOut: false,
      at: DateTime(2026, 11, 24),
      masteryBefore: 0,
      masteryAfter: 0,
      reason: 'no_recall',
    );
    final history = [attempt];
    final remaining = selector.candidates(
      history,
      moduleId: 'clinical',
      performanceFilter: 'unpracticed',
    );
    expect(remaining, hasLength(pool.length - 1));
    expect(remaining.any((item) => item['id'] == first.templateId), isFalse);
    final next = selector.next(
      history,
      moduleId: 'clinical',
      performanceFilter: 'unpracticed',
      sessionHistory: history,
    );
    expect(next.templateId, isNot(first.templateId));
    expect(
      selector.candidates(
        history,
        moduleId: 'clinical',
        performanceFilter: 'unpracticed',
        concepts: {first.conceptId},
      ),
      isEmpty,
    );
    final session = StudySession(
      id: 'sesion',
      mode: 'quick',
      moduleId: 'clinical',
      limit: 10,
      question: first,
      performanceFilter: 'unpracticed',
    );
    final restored = StudySession.fromJson(
      jsonDecode(jsonEncode(session.toJson())),
    );
    expect(restored.performanceFilter, 'unpracticed');
  });

  test('Pediatría conserva claves y referencias y puede seleccionarse', () {
    final bank = _clinicalBank();
    final pediatric = bank.templates
        .where((item) => (item['id'] as String).startsWith('clinic_pediatria_'))
        .toList();
    expect(pediatric, hasLength(1079));
    final ids = <String>{};
    for (final item in pediatric) {
      expect(ids.add(item['id'] as String), isTrue);
      final question = bank.instantiate(item, Random(7));
      expect(question.options, item['options']);
      expect(question.options, contains(question.answer));
      expect(question.sourceMetadata?['allReferences'], isNotEmpty);
    }
    final conflict = bank.clinicalTemplates.firstWhere(
      (item) => item['sourceMetadata']['shortCode'] == 'CL-553',
    );
    expect(conflict['status'], 'personal_use');
    expect(conflict['answer'], 'Meningitis tuberculosa');
  });

  test(
    'importa los temas clínicos y excluye preguntas incompletas de evaluación',
    () {
      final bank = _clinicalBank();
      final catalog = bank.clinicalTemplates;
      final eligible = bank.templates
          .where((item) => item['moduleId'] == 'clinical')
          .toList();

      expect(catalog, hasLength(6996));
      expect(eligible, hasLength(6896));
      expect(
        catalog.where((item) => item['status'] == 'pending'),
        hasLength(100),
      );
      expect(eligible.map((item) => item['id']).toSet(), hasLength(6896));
      expect(eligible.any((item) => item['sourceMetadata']?['shortCode'] == 'CL-2251'), isFalse);
      expect(
        bank.clinicalFolders.map((folder) => folder['id']),
        containsAll([
          'respiratorio',
          'endocrinologia',
          'infeccioso',
          'salud_publica',
          'digestivo',
          'nefrologia',
          'pediatria',
        ]),
      );
      expect(
        bank.clinicalThemes.map((item) => item['id']),
        containsAll([
          'asma',
          'epoc',
          'diagnostico_funcional',
          'neumonia',
          'tep',
          'neumotorax',
          'tuberculosis',
          'infecciones_respiratorias',
          'derrame_pleural',
          'suprarrenales',
          'tiroides',
          'trastornos_metabolicos',
          'obesidad',
          'cetoacidosis_diabetica',
          'hipoglicemia',
          'diabetes_diagnostico',
          'diabetes_tratamiento',
          'estado_hiperosmolar',
          'sepsis',
          'vih',
          'infecciones_frecuentes',
          'its',
          'epidemiologia',
          'enfermedad_ulcerosa',
          'patologia_biliar',
          'hemorragia_digestiva',
          'hepatopatias',
          'erge',
          'dolor_abdominal',
          'pancreatitis',
          'trastornos_electroliticos',
          'enfermedad_renal_cronica',
          'lesion_renal_aguda',
          'equilibrio_acido_base',
          'pediatria_desarrollo',
        ]),
      );
      expect(
        catalog.any(
          (item) => (item['sourceMetadata']['allReferences'] as List).any(
            (ref) =>
                ref['exam'] == 'Cuestionario 2.1' && ref['questionNumber'] == 3,
          ),
        ),
        isFalse,
      );
      for (final theme in ['asma', 'epoc', 'diagnostico_funcional']) {
        expect(
          eligible.where((item) => item['clinicalTheme'] == theme),
          isNotEmpty,
          reason: theme,
        );
      }
      expect(
        eligible.where(
          (item) =>
              item['moduleId'] == 'clinical' && item['status'] == 'pending',
        ),
        isEmpty,
      );
    },
  );

  test(
    'conserva la pregunta piloto, su clave y sus referencias al serializar',
    () {
      final bank = _clinicalBank();
      final template = bank.clinicalTemplates.firstWhere(
        (item) => item['id'] == 'clinical_resp_epoc_pilot_001',
      );
      final originalOptions = [
        'Iniciar antibióticos y corticoides orales',
        'Agregar corticoides inhalados',
        'Iniciar corticoides orales',
        'Agregar broncodilatadores de acción larga',
        'Indicar oxigenoterapia domiciliaria',
      ];
      final question = bank.instantiate(template, Random(23));
      final restored = Question.fromJson(
        jsonDecode(jsonEncode(question.toJson())),
      );

      expect(question.options, originalOptions);
      expect(question.answer, originalOptions[3]);
      expect(question.correctAnswers, [originalOptions[3]]);
      expect(question.sources, isNotEmpty);
      expect(restored.sourceMetadata, question.sourceMetadata);
      expect(restored.sources, question.sources);
    },
  );

  test('consolida las copias idénticas y mantiene todas sus procedencias', () {
    final bank = _clinicalBank();
    final merged = bank.clinicalTemplates.where((item) {
      final references = List<Map<String, dynamic>>.from(
        item['sourceMetadata']['allReferences'] as List,
      );
      return references.length > 1;
    }).toList();

    expect(merged, hasLength(greaterThan(2)));
    for (final item in merged) {
      expect(item['sources'], isNotEmpty);
      expect(item['options'], isNotEmpty);
      if (item['status'] == 'personal_use') {
        expect(item['options'], contains(item['answer']));
      }
    }
  });

  test('aplica las claves encontradas y conserva incompletas pendientes', () {
    final bank = _clinicalBank();
    Map<String, dynamic> findQuestion(String theme, String exam, int number) =>
        bank.clinicalTemplates.firstWhere(
          (item) =>
              item['clinicalTheme'] == theme &&
              item['sourceMetadata']['section'] ==
                  'X) MIX DE PREGUNTAS DE MEDICINA INTERNA' &&
              item['sourceMetadata']['exam'] == exam &&
              item['sourceMetadata']['questionNumber'] == number,
        );

    final epoc22 = findQuestion('epoc', 'Prueba 3', 22);
    final epoc51 = findQuestion('epoc', 'Prueba 5', 51);
    final functional28 = findQuestion('diagnostico_funcional', 'Prueba 2', 28);
    final functional52 = findQuestion('diagnostico_funcional', 'Prueba 3', 52);
    final asthma47 = findQuestion('asma', 'Prueba 6', 47);

    expect(epoc22['answer'], startsWith('Dejar de fumar'));
    expect(epoc22['status'], 'personal_use');
    expect(epoc22['options'], hasLength(5));
    expect(epoc51['answer'], 'Espirometría');
    expect(epoc51['status'], 'personal_use');
    expect(
      functional28['answer'],
      'Pedir prueba de provocación bronquial con metacolina',
    );
    expect(functional28['status'], 'personal_use');
    expect(functional28['options'], hasLength(5));
    expect(functional52['answer'], 'Fibrosis pulmonar idiopática');
    expect(functional52['status'], 'personal_use');
    expect(
      asthma47['answer'],
      'Corticoides inhalados según horario y salbutamol según síntomas',
    );
    expect(asthma47['status'], 'personal_use');
    for (final question in [
      epoc22,
      epoc51,
      functional28,
      functional52,
      asthma47,
    ]) {
      expect(
        question['sourceMetadata']['answerKeySources'],
        contains(startsWith('corrección directa de la usuaria')),
      );
    }

    final spirometry = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'asma' &&
          item['sourceMetadata']['exam'] == 'Capítulo 1 - Prueba Final 1' &&
          item['sourceMetadata']['questionNumber'] == 42,
    );
    expect(spirometry['status'], 'personal_use');
    expect(spirometry['options'], hasLength(5));
    expect(spirometry['answer'], spirometry['options'][1]);
    expect(spirometry['explanation'], contains('patrón obstructivo'));
    expect(
      spirometry['sourceMetadata']['answerKeySources'],
      contains('corrección directa de la usuaria (captura)'),
    );

    final acuteEpoc = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'epoc' &&
          item['sourceMetadata']['exam'] == 'Capítulo 1 - Prueba Final 1' &&
          item['sourceMetadata']['questionNumber'] == 17,
    );
    expect(acuteEpoc['status'], 'personal_use');
    expect(acuteEpoc['options'], hasLength(5));
    expect(acuteEpoc['answer'], acuteEpoc['options'][1]);
    expect(acuteEpoc['explanation'], contains('PaCO2 es mayor a 60 mmHg'));

    final exacerbation = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'epoc' &&
          item['sourceMetadata']['exam'] == 'Capítulo 1 - Prueba Final 2' &&
          item['sourceMetadata']['questionNumber'] == 4,
    );
    expect(exacerbation['status'], 'personal_use');
    expect(exacerbation['options'], hasLength(5));
    expect(exacerbation['answer'], exacerbation['options'][1]);

    final oxygen = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'epoc' &&
          (item['sourceMetadata']['allReferences'] as List).any(
            (ref) =>
                ref['exam'] == 'Capítulo 1 - Prueba Final 2' &&
                ref['questionNumber'] == 37,
          ),
    );
    expect(oxygen['status'], 'personal_use');
    expect(oxygen['answer'], oxygen['options'][2]);
    expect(oxygen['explanation'], contains('aumenta la sobrevida'));

    final pediatricAsthma = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'asma' &&
          item['sourceMetadata']['exam'] == 'Capítulo 1 - Prueba Final 3' &&
          item['sourceMetadata']['questionNumber'] == 52,
    );
    expect(pediatricAsthma['status'], 'personal_use');
    expect(pediatricAsthma['options'], hasLength(5));
    expect(pediatricAsthma['answer'], pediatricAsthma['options'][0]);

    final adultAsthma = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'asma' &&
          item['sourceMetadata']['exam'] == 'Cuestionario Respiratorio 4.1' &&
          item['sourceMetadata']['questionNumber'] == 8,
    );
    expect(adultAsthma['status'], 'personal_use');
    expect(adultAsthma['options'], hasLength(5));
    expect(adultAsthma['answer'], adultAsthma['options'][1]);
    expect(adultAsthma['explanation'], contains('crisis asmática'));

    final smokingCessation = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'epoc' &&
          item['sourceMetadata']['exam'] == 'Cuestionario Respiratorio 4.2' &&
          item['sourceMetadata']['questionNumber'] == 12,
    );
    expect(smokingCessation['status'], 'personal_use');
    expect(smokingCessation['answer'], smokingCessation['options'][1]);

    final severeEpoc = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'epoc' &&
          item['sourceMetadata']['exam'] == 'Cuestionario Respiratorio 4.4' &&
          item['sourceMetadata']['questionNumber'] == 5,
    );
    expect(severeEpoc['status'], 'personal_use');
    expect(severeEpoc['options'], hasLength(5));
    expect(severeEpoc['answer'], severeEpoc['options'][3]);
    expect(severeEpoc['explanation'], contains('hipercarbia severa'));

    final epocExacerbation = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'epoc' &&
          (item['sourceMetadata']['allReferences'] as List).any(
            (ref) =>
                ref['exam'] == 'Cuestionario Respiratorio 4.4' &&
                ref['questionNumber'] == 11,
          ),
    );
    expect(epocExacerbation['status'], 'personal_use');
    expect(epocExacerbation['options'], hasLength(5));
    expect(epocExacerbation['answer'], epocExacerbation['options'][3]);
    expect(epocExacerbation['explanation'], contains('4 pilares'));

    final epocSeverity = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'epoc' &&
          (item['sourceMetadata']['allReferences'] as List).any(
            (ref) =>
                ref['exam'] == 'Cuestionario Respiratorio 4.5' &&
                ref['questionNumber'] == 15,
          ),
    );
    expect(epocSeverity['status'], 'personal_use');
    expect(epocSeverity['options'], hasLength(5));
    expect(epocSeverity['answer'], 'VEF1');
    expect(
      epocSeverity['explanation'],
      contains('porcentaje del valor teórico'),
    );

    final epocDiagnosis = bank.clinicalTemplates.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'epoc' &&
          item['sourceMetadata']['exam'] == 'Cuestionario Respiratorio 4.5' &&
          item['sourceMetadata']['questionNumber'] == 10,
    );
    expect(epocDiagnosis['status'], 'personal_use');
    expect(epocDiagnosis['options'], hasLength(5));
    expect(epocDiagnosis['answer'], epocDiagnosis['options'][4]);
    expect(epocDiagnosis['explanation'], contains('disnea de esfuerzo'));
  });

  test('selector filtra por tema y no ofrece preguntas pendientes', () {
    final bank = _clinicalBank();
    final selector = AdaptiveSelector(bank, random: Random(7));
    const expectedCounts = {
      'asma': 37,
      'epoc': 51,
      'diagnostico_funcional': 14,
      'neumonia': 63,
      'tep': 28,
      'neumotorax': 19,
      'tuberculosis': 51,
      'infecciones_respiratorias': 149,
      'derrame_pleural': 43,
    };

    for (final entry in expectedCounts.entries) {
      final concepts = bank.templates
          .where(
            (item) =>
                item['moduleId'] == 'clinical' &&
                    item['clinicalTheme'] == entry.key ||
                (item['clinicalThemes'] as List? ?? const []).contains(
                  entry.key,
                ),
          )
          .map((item) => item['conceptId'] as String)
          .toSet();
      final candidates = selector.candidates(
        const <Attempt>[],
        topic: 'respiratorio',
        concepts: concepts,
        moduleId: 'clinical',
      );
      expect(candidates, hasLength(entry.value), reason: entry.key);
      expect(
        candidates.every((item) => item['status'] == 'personal_use'),
        isTrue,
      );
    }

    final pendingIds = bank.clinicalTemplates
        .where((item) => item['status'] == 'pending')
        .map((item) => item['id'])
        .toSet();
    final allCandidates = selector.candidates(
      const <Attempt>[],
      topic: 'respiratorio',
      moduleId: 'clinical',
    );
    expect(allCandidates.length, 366);
    expect(
      allCandidates.any((item) => pendingIds.contains(item['id'])),
      isFalse,
    );
  });

  test(
    'incorpora los cuatro bancos respiratorios y excluye la ficha dudosa',
    () {
      final bank = _clinicalBank();
      final catalog = bank.clinicalTemplates;
      final pleuralLaterality = catalog
          .where(
            (item) =>
                item['clinicalTheme'] == 'derrame_pleural' &&
                item['sourceMetadata']['compilationQuestionNumber'] == 11,
          )
          .toList();

      expect(
        catalog.where((item) => item['clinicalTheme'] == 'neumotorax'),
        hasLength(19),
      );
      expect(
        catalog.where((item) => item['clinicalTheme'] == 'tuberculosis'),
        hasLength(50),
      );
      expect(
        catalog.where(
          (item) => item['clinicalTheme'] == 'infecciones_respiratorias',
        ),
        hasLength(50),
      );
      expect(
        catalog.where((item) => item['clinicalTheme'] == 'derrame_pleural'),
        hasLength(27),
      );
      expect(pleuralLaterality, isEmpty);
      expect(
        catalog.where(
          (item) => (item['clinicalThemes'] as List? ?? const []).contains(
            'infecciones_respiratorias',
          ),
        ),
        hasLength(152),
      );
    },
  );
}
