import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:medicina_elemental/domain/bank.dart';
import 'package:medicina_elemental/domain/models.dart';
import 'package:medicina_elemental/domain/selector.dart';

void require(bool condition, String message) {
  if (!condition) throw StateError(message);
}

void main() {
  final bank = ContentBank(
    File('assets/content/laboratory.json').readAsStringSync(),
    pharmacologyJson: File(
      'assets/content/pharmacology.json',
    ).readAsStringSync(),
    clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
  );
  final clinical = bank.clinicalTemplates;
  final evaluable = bank.templates
      .where((item) => item['moduleId'] == 'clinical')
      .toList();
  final pending = clinical
      .where((item) => item['status'] == 'pending')
      .toList();

  require(clinical.length == 278, 'El catálogo no contiene 278 fichas únicas.');
  require(
    evaluable.length == 273,
    'El selector no ofrece las 273 preguntas evaluables.',
  );
  require(
    pending.length == 5,
    'El catálogo no conserva las 5 preguntas pendientes.',
  );

  const expectedByTheme = {
    'asma': 23,
    'epoc': 34,
    'diagnostico_funcional': 6,
    'neumonia': 56,
    'tep': 24,
    'neumotorax': 18,
    'tuberculosis': 48,
    'infecciones_respiratorias': 143,
    'derrame_pleural': 41,
  };
  final selector = AdaptiveSelector(bank, random: Random(17));
  for (final entry in expectedByTheme.entries) {
    final concepts = evaluable
        .where(
          (item) =>
              item['clinicalTheme'] == entry.key ||
              (item['clinicalThemes'] as List? ?? const []).contains(entry.key),
        )
        .map((item) => item['conceptId'] as String)
        .toSet();
    final candidates = selector.candidates(
      const <Attempt>[],
      topic: 'respiratorio',
      concepts: concepts,
      moduleId: 'clinical',
    );
    require(
      candidates.length == entry.value,
      'Cantidad incorrecta para ${entry.key}.',
    );
    require(
      candidates.every((item) => item['status'] == 'personal_use'),
      'El selector ofrece una ficha pendiente en ${entry.key}.',
    );
  }

  final ids = clinical.map((item) => item['id'] as String).toSet();
  require(ids.length == clinical.length, 'Hay identificadores duplicados.');
  require(
    clinical.every(
      (item) => !(item['sourceMetadata']['allReferences'] as List).any(
        (ref) =>
            ref['exam'] == 'Cuestionario 2.1' && ref['questionNumber'] == 3,
      ),
    ),
    'La pregunta excluida Cuestionario 2.1, pregunta 3, sigue en el catálogo.',
  );
  for (final template in evaluable) {
    final options = List<String>.from(template['options'] as List);
    final answers = List<String>.from(template['correctAnswers'] as List);
    require(options.length == 5, 'Alternativas incompletas: ${template['id']}');
    require(
      answers.length == 1 && options.contains(answers.single),
      'Clave inválida: ${template['id']}',
    );
    require(
      template['sourceMetadata']['internalId'] == template['id'],
      'ID interno incorrecto.',
    );
    final pleuralLaterality = clinical.firstWhere(
      (item) =>
          item['clinicalTheme'] == 'derrame_pleural' &&
          item['sourceMetadata']['compilationQuestionNumber'] == 11,
    );
    require(
      pleuralLaterality['status'] == 'pending' &&
          (pleuralLaterality['pendingReason'] as String).contains(
            'lateralidad',
          ) &&
          pleuralLaterality['sourceMetadata']['imageAsset'] ==
              'assets/content/clinical_images/pleural_image1.png',
      'La pregunta ambigua de derrame pleural no quedó excluida correctamente.',
    );
  }

  final pilotTemplate = clinical.firstWhere(
    (item) => item['id'] == 'clinical_resp_epoc_pilot_001',
  );
  final pilot = bank.instantiate(pilotTemplate, Random(1));
  final restored = Question.fromJson(jsonDecode(jsonEncode(pilot.toJson())));
  require(
    restored.answer == 'Agregar broncodilatadores de acción larga' &&
        restored.sourceMetadata?['internalId'] ==
            'clinical_resp_epoc_pilot_001',
    'No se conservó la respuesta o el identificador de la pregunta piloto.',
  );

  final epoc22 = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'epoc' &&
        item['sourceMetadata']['section'] ==
            'X) MIX DE PREGUNTAS DE MEDICINA INTERNA' &&
        item['sourceMetadata']['exam'] == 'Prueba 3' &&
        item['sourceMetadata']['questionNumber'] == 22,
  );
  final epoc51 = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'epoc' &&
        item['sourceMetadata']['exam'] == 'Prueba 5' &&
        item['sourceMetadata']['questionNumber'] == 51,
  );
  final functional52 = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'diagnostico_funcional' &&
        item['sourceMetadata']['exam'] == 'Prueba 3' &&
        item['sourceMetadata']['questionNumber'] == 52,
  );
  final asthma47 = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'asma' &&
        item['sourceMetadata']['section'] ==
            'X) MIX DE PREGUNTAS DE MEDICINA INTERNA' &&
        item['sourceMetadata']['exam'] == 'Prueba 6' &&
        item['sourceMetadata']['questionNumber'] == 47,
  );
  final functional28 = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'diagnostico_funcional' &&
        item['sourceMetadata']['section'] ==
            'X) MIX DE PREGUNTAS DE MEDICINA INTERNA' &&
        item['sourceMetadata']['exam'] == 'Prueba 2' &&
        item['sourceMetadata']['questionNumber'] == 28,
  );
  require(
    epoc22['status'] == 'personal_use' && epoc22['options'].length == 5,
    'No se completó EPOC Prueba 3, pregunta 22.',
  );
  require(
    epoc51['status'] == 'personal_use' && epoc51['answer'] == 'Espirometría',
    'No se aplicó la clave de EPOC Prueba 5, pregunta 51.',
  );
  require(
    asthma47['status'] == 'personal_use' &&
        asthma47['answer'] ==
            'Corticoides inhalados según horario y salbutamol según síntomas',
    'No se aplicó la clave de Asma Prueba 6, pregunta 47.',
  );
  require(
    functional28['status'] == 'personal_use' &&
        functional28['options'].length == 5 &&
        functional28['answer'] ==
            'Pedir prueba de provocación bronquial con metacolina',
    'No se completó Diagnóstico funcional, Prueba 2, pregunta 28.',
  );
  require(
    functional52['status'] == 'personal_use' &&
        functional52['answer'] == 'Fibrosis pulmonar idiopática',
    'No se aplicó la clave de diagnóstico funcional Prueba 3, pregunta 52.',
  );

  final spirometry = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'asma' &&
        item['sourceMetadata']['exam'] == 'Capítulo 1 - Prueba Final 1' &&
        item['sourceMetadata']['questionNumber'] == 42,
  );
  require(
    spirometry['status'] == 'personal_use' &&
        spirometry['options'].length == 5 &&
        spirometry['answer'] == spirometry['options'][1] &&
        (spirometry['explanation'] as String).contains('patrón obstructivo') &&
        spirometry['sourceMetadata']['answerKeySources'].contains(
          'corrección directa de la usuaria (captura)',
        ),
    'No se integró correctamente Asma, Capítulo 1, pregunta 42.',
  );

  final acuteEpoc = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'epoc' &&
        item['sourceMetadata']['exam'] == 'Capítulo 1 - Prueba Final 1' &&
        item['sourceMetadata']['questionNumber'] == 17,
  );
  require(
    acuteEpoc['status'] == 'personal_use' &&
        acuteEpoc['options'].length == 5 &&
        acuteEpoc['answer'] == acuteEpoc['options'][1] &&
        (acuteEpoc['explanation'] as String).contains(
          'PaCO2 es mayor a 60 mmHg',
        ),
    'No se integró correctamente EPOC, Capítulo 1, pregunta 17.',
  );

  final epocUpgrade = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'epoc' &&
        item['sourceMetadata']['exam'] == 'Capítulo 1 - Prueba Final 2' &&
        item['sourceMetadata']['questionNumber'] == 4,
  );
  final homeOxygen = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'epoc' &&
        (item['sourceMetadata']['allReferences'] as List).any(
          (ref) =>
              ref['exam'] == 'Capítulo 1 - Prueba Final 2' &&
              ref['questionNumber'] == 37,
        ),
  );
  final asthmaAttack = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'asma' &&
        item['sourceMetadata']['exam'] == 'Capítulo 1 - Prueba Final 3' &&
        item['sourceMetadata']['questionNumber'] == 52,
  );
  final asthmaBreathlessness = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'asma' &&
        item['sourceMetadata']['exam'] == 'Cuestionario Respiratorio 4.1' &&
        item['sourceMetadata']['questionNumber'] == 8,
  );
  final smokingCessation = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'epoc' &&
        item['sourceMetadata']['exam'] == 'Cuestionario Respiratorio 4.2' &&
        item['sourceMetadata']['questionNumber'] == 12,
  );
  final severeEpoc = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'epoc' &&
        item['sourceMetadata']['exam'] == 'Cuestionario Respiratorio 4.4' &&
        item['sourceMetadata']['questionNumber'] == 5,
  );
  final epocSeverity = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'epoc' &&
        (item['sourceMetadata']['allReferences'] as List).any(
          (ref) =>
              ref['exam'] == 'Cuestionario Respiratorio 4.5' &&
              ref['questionNumber'] == 15,
        ),
  );
  final epocDiagnosis = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'epoc' &&
        item['sourceMetadata']['exam'] == 'Cuestionario Respiratorio 4.5' &&
        item['sourceMetadata']['questionNumber'] == 10,
  );
  final epocExacerbation = clinical.firstWhere(
    (item) =>
        item['clinicalTheme'] == 'epoc' &&
        (item['sourceMetadata']['allReferences'] as List).any(
          (ref) =>
              ref['exam'] == 'Cuestionario Respiratorio 4.4' &&
              ref['questionNumber'] == 11,
        ),
  );
  require(
    epocUpgrade['status'] == 'personal_use' &&
        epocUpgrade['options'].length == 5 &&
        epocUpgrade['answer'] == epocUpgrade['options'][1] &&
        homeOxygen['status'] == 'personal_use' &&
        homeOxygen['answer'] == homeOxygen['options'][2] &&
        asthmaAttack['status'] == 'personal_use' &&
        asthmaAttack['options'].length == 5 &&
        asthmaAttack['answer'] == asthmaAttack['options'][0] &&
        asthmaBreathlessness['status'] == 'personal_use' &&
        asthmaBreathlessness['answer'] == asthmaBreathlessness['options'][1] &&
        smokingCessation['status'] == 'personal_use' &&
        smokingCessation['answer'] == smokingCessation['options'][1] &&
        severeEpoc['status'] == 'personal_use' &&
        severeEpoc['answer'] == severeEpoc['options'][3] &&
        epocSeverity['status'] == 'personal_use' &&
        epocSeverity['answer'] == 'VEF1' &&
        epocSeverity['options'].length == 5 &&
        (epocSeverity['explanation'] as String).contains(
          'porcentaje del valor teórico',
        ) &&
        epocDiagnosis['status'] == 'personal_use' &&
        epocDiagnosis['options'].length == 5 &&
        epocDiagnosis['answer'] == epocDiagnosis['options'][4] &&
        (epocDiagnosis['explanation'] as String).contains(
          'disnea de esfuerzo',
        ) &&
        epocExacerbation['status'] == 'personal_use' &&
        epocExacerbation['options'].length == 5 &&
        epocExacerbation['answer'] == epocExacerbation['options'][3] &&
        (epocExacerbation['explanation'] as String).contains('4 pilares'),
    'No se integraron correctamente las preguntas de las capturas.',
  );

  stdout.writeln(
    'Clínica verificada: 278 fichas, 273 evaluables, 5 pendientes; exclusión aplicada.',
  );
}
