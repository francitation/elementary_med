import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/domain/clinical_mastery.dart';
import 'package:medicina_elemental/domain/models.dart';

void main() {
  const question = Question(
    id: 'q',
    templateId: 'bank-q',
    conceptId: 'q',
    topic: 'clinical',
    version: '1',
    title: '',
    prompt: '',
    context: '',
    reference: '',
    explanation: '',
    level: 1,
    options: ['sí', 'no'],
    sources: [],
    answer: 'sí',
    moduleId: 'clinical',
  );
  Attempt answer(
    String id,
    String session,
    DateTime at, {
    bool correct = true,
  }) => Attempt(
    id: id,
    sessionId: session,
    mode: 'quick',
    question: question,
    selected: correct ? 'sí' : 'no',
    elapsedMs: 1000,
    timedOut: false,
    at: at,
    masteryBefore: 0,
    masteryAfter: 0,
  );

  test('celebra solo el cambio a aprendida o consolidada', () {
    final start = DateTime(2026, 11, 20);
    final first = answer('1', 's1', start);
    final second = answer('2', 's2', start.add(const Duration(hours: 1)));
    final third = answer('3', 's3', start.add(const Duration(hours: 2)));
    final fourth = answer('4', 's4', start.add(const Duration(hours: 27)));
    final fifth = answer('5', 's5', start.add(const Duration(hours: 28)));
    expect(clinicalMasteryTransition([first, second], second), isNull);
    expect(
      clinicalMasteryTransition([first, second, third], third),
      ClinicalMastery.learned,
    );
    expect(
      clinicalMasteryTransition([first, second, third, fourth], fourth),
      ClinicalMastery.consolidated,
    );
    expect(
      clinicalMasteryTransition([first, second, third, fourth, fifth], fifth),
      isNull,
    );
    expect(clinicalMasteryTransition([first, second], third), isNull);
    final wrong = answer(
      '6',
      's6',
      start.add(const Duration(hours: 29)),
      correct: false,
    );
    expect(
      clinicalMasteryTransition([first, second, third, fourth, wrong], wrong),
      isNull,
    );
  });

  test('dos respuestas en una sesión no completan el aprendizaje', () {
    final start = DateTime(2026, 11, 20);
    final first = answer('1', 's1', start);
    final second = answer('2', 's2', start.add(const Duration(hours: 1)));
    final repeated = answer('3', 's2', start.add(const Duration(hours: 2)));
    expect(
      clinicalMasteryTransition([first, second, repeated], repeated),
      isNull,
    );
  });
}
