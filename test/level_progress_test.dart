import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/domain/level_progress.dart';
import 'package:medicina_elemental/domain/models.dart';

void main() {
  const evaluator = LevelProgressEvaluator();
  const criteria = LevelProgressCriteria(
    recentWindow: 8,
    targetAccuracy: .9,
    targetWithinTimeRate: .8,
    minimumAttempts: 2,
    minimumVariants: 2,
    minimumSeparatedSessions: 2,
    minimumSessionGap: Duration(days: 1),
    targetMsByTaskType: {'classification|number': 2500},
    requiredCoverage: 1,
    laggingQuantile: .25,
    reconsolidationErrors: 2,
    reconsolidationWindow: 5,
  );
  const policy = LevelProgressPolicy(
    version: 'test-only',
    byLevel: {1: criteria, 2: criteria},
  );

  test('initial policy is versioned and round-trips its accepted criteria', () {
    final accepted = LevelProgressPolicy.initial;
    final restored = LevelProgressPolicy.fromJson(accepted.toJson());

    expect(restored.version, '2026-10-04.level-precision-window-10');
    expect(restored.byLevel.keys.toSet(), {1, 2, 3, 4, 5, 6});
    for (final criteria in restored.byLevel.values) {
      expect(criteria.recentWindow, 10);
      expect(criteria.minimumAttempts, 6);
      expect(criteria.minimumVariants, 3);
      expect(criteria.minimumSeparatedSessions, 2);
      expect(criteria.minimumSessionGap, const Duration(hours: 24));
      expect(criteria.targetAccuracy, .90);
      expect(criteria.targetWithinTimeRate, .80);
      expect(criteria.requiredCoverage, .80);
      expect(criteria.reconsolidationErrors, 2);
      expect(criteria.reconsolidationWindow, 5);
    }
    expect(
      restored.byLevel[6]!.targetMsByTaskType['integration|pattern'],
      12000,
    );
  });

  test('migrates the previous progress policy to a 10-attempt window', () {
    final restored = LevelProgressPolicy.fromJson({
      'version': '2026-09-23.level-order-1',
      'byLevel': {
        '1': {'recentWindow': 20, 'targetAccuracy': .85},
      },
    });

    expect(restored.version, LevelProgressPolicy.initial.version);
    expect(restored.byLevel[1]!.recentWindow, 10);
    expect(restored.byLevel[1]!.targetAccuracy, .85);
    expect(restored.byLevel[2]!.recentWindow, 10);
  });

  test('progress precision reflects the last ten attempts, not all history', () {
    final history = [
      for (var i = 0; i < 25; i++)
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's${i < 15 ? 1 : 2}',
          variant: 'v$i',
          correct: i >= 15,
          at: DateTime(2026, 1, 1).add(Duration(minutes: i)),
        ),
    ];

    final snapshot = evaluator.evaluate(
      objectives: const [
        LevelObjective(
          level: 1,
          topic: 'electrolitos',
          conceptId: 'sodium',
          skillId: 'classification',
        ),
      ],
      history: history,
      policy: LevelProgressPolicy.initial,
    );

    final concept = snapshot.rowFor(1)!.concepts.single;
    expect(concept.attempts, 25);
    expect(concept.recentAccuracy, 1);
    expect(concept.precisionProgress, 1);
  });

  test(
    'excludes N0 and many responses about one concept do not advance globally',
    () {
      final history = [
        _attempt(level: 0, concept: 'sodium', session: 'intro', correct: true),
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's1',
          variant: 'a',
          at: DateTime(2026, 1, 1),
        ),
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's1',
          variant: 'b',
          at: DateTime(2026, 1, 1, 0, 1),
        ),
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's2',
          variant: 'c',
          at: DateTime(2026, 1, 3),
        ),
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's2',
          variant: 'd',
          at: DateTime(2026, 1, 3, 0, 1),
        ),
      ];
      final snapshot = evaluator.evaluate(
        objectives: const [
          LevelObjective(
            level: 1,
            topic: 'electrolitos',
            conceptId: 'sodium',
            skillId: 'classification',
          ),
          LevelObjective(
            level: 1,
            topic: 'electrolitos',
            conceptId: 'potassium',
            skillId: 'classification',
          ),
        ],
        history: history,
        policy: policy,
      );

      expect(snapshot.highestAchievedLevel, 0);
      expect(snapshot.currentLevel, 1);
      expect(snapshot.rowFor(1)!.achievedObjectives, 1);
      expect(snapshot.rowFor(1)!.totalObjectives, 2);
      expect(snapshot.rowFor(1)!.progress, lessThan(1));
    },
  );

  test('an N0 exposure resets the retention spacing clock', () {
    final history = [
      _attempt(
        level: 1,
        concept: 'sodium',
        session: 's1',
        variant: 'a',
        at: DateTime(2026, 1, 1),
      ),
      _attempt(
        level: 1,
        concept: 'sodium',
        session: 's1',
        variant: 'b',
        at: DateTime(2026, 1, 1, 0, 1),
      ),
      _attempt(
        level: 0,
        concept: 'sodium',
        session: 'intro',
        at: DateTime(2026, 1, 2, 18),
      ),
      _attempt(
        level: 1,
        concept: 'sodium',
        session: 's2',
        variant: 'c',
        at: DateTime(2026, 1, 3),
      ),
      _attempt(
        level: 1,
        concept: 'sodium',
        session: 's2',
        variant: 'd',
        at: DateTime(2026, 1, 3, 0, 1),
      ),
    ];
    final snapshot = evaluator.evaluate(
      objectives: const [
        LevelObjective(
          level: 1,
          topic: 'electrolitos',
          conceptId: 'sodium',
          skillId: 'classification',
        ),
      ],
      history: history,
      policy: policy,
    );

    expect(snapshot.rowFor(1)!.concepts.single.attempts, 4);
    expect(snapshot.rowFor(1)!.concepts.single.separatedSessions, 1);
  });

  test(
    'slow correct answers do not satisfy fluency or separated session stability',
    () {
      final history = [
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's1',
          variant: 'a',
          at: DateTime(2026, 1, 1),
          elapsedMs: 8000,
        ),
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's1',
          variant: 'b',
          at: DateTime(2026, 1, 1, 0, 1),
          elapsedMs: 8000,
        ),
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's2',
          variant: 'c',
          at: DateTime(2026, 1, 3),
          elapsedMs: 8000,
        ),
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's2',
          variant: 'd',
          at: DateTime(2026, 1, 3, 0, 1),
          elapsedMs: 8000,
        ),
      ];
      final snapshot = evaluator.evaluate(
        objectives: const [
          LevelObjective(
            level: 1,
            topic: 'electrolitos',
            conceptId: 'sodium',
            skillId: 'classification',
          ),
        ],
        history: history,
        policy: policy,
      );

      final concept = snapshot.rowFor(1)!.concepts.single;
      expect(concept.recentAccuracy, 1);
      expect(concept.withinTimeRate, 0);
      expect(concept.achieved, isFalse);
      expect(concept.fluencyProgress, 0);
    },
  );

  test(
    'repeated incorrect answers with high confidence mark reconsolidation',
    () {
      final history = [
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's1',
          correct: false,
          confidence: 'Muy segura',
          at: DateTime(2026, 1, 1),
        ),
        _attempt(
          level: 1,
          concept: 'sodium',
          session: 's2',
          correct: false,
          confidence: 'Muy segura',
          at: DateTime(2026, 1, 2),
        ),
      ];
      final snapshot = evaluator.evaluate(
        objectives: const [
          LevelObjective(
            level: 1,
            topic: 'electrolitos',
            conceptId: 'sodium',
            skillId: 'classification',
          ),
        ],
        history: history,
        policy: policy,
      );

      expect(
        snapshot.rowFor(1)!.concepts.single.requiresReconsolidation,
        isTrue,
      );
      expect(snapshot.rowFor(1)!.concepts.single.achieved, isFalse);
    },
  );

  test(
    'one high-confidence error requests reinforcement without a level reset',
    () {
      final snapshot = evaluator.evaluate(
        objectives: const [
          LevelObjective(
            level: 1,
            topic: 'electrolitos',
            conceptId: 'sodium',
            skillId: 'classification',
          ),
        ],
        history: [
          _attempt(
            level: 1,
            concept: 'sodium',
            session: 's1',
            correct: false,
            confidence: 'Muy segura',
          ),
        ],
        policy: policy,
      );

      final concept = snapshot.rowFor(1)!.concepts.single;
      expect(concept.highConfidenceErrorPending, isTrue);
      expect(concept.requiresReconsolidation, isFalse);
    },
  );

  test(
    'an earned milestone stays achieved while evidence requests reconsolidation',
    () {
      final snapshot = evaluator.evaluate(
        objectives: const [
          LevelObjective(
            level: 1,
            topic: 'electrolitos',
            conceptId: 'sodium',
            skillId: 'classification',
          ),
        ],
        history: [
          _attempt(
            level: 1,
            concept: 'sodium',
            session: 's1',
            correct: false,
            at: DateTime(2026, 1, 3),
          ),
          _attempt(
            level: 1,
            concept: 'sodium',
            session: 's2',
            correct: false,
            at: DateTime(2026, 1, 4),
          ),
        ],
        policy: policy,
        previouslyAchievedLevel: 1,
      );

      expect(snapshot.highestAchievedLevel, 1);
      expect(
        snapshot.rowFor(1)!.concepts.single.requiresReconsolidation,
        isTrue,
      );
      expect(snapshot.rowFor(1)!.achieved, isTrue);
    },
  );
}

Attempt _attempt({
  required int level,
  required String concept,
  required String session,
  String variant = 'v1',
  DateTime? at,
  bool correct = true,
  String? confidence,
  int elapsedMs = 2000,
}) {
  final question = Question(
    id: '$session-$concept-$variant-${at?.microsecondsSinceEpoch ?? 0}',
    templateId: '$concept-template',
    conceptId: concept,
    topic: 'electrolitos',
    version: 'test',
    title: concept,
    prompt: 'Clasifica el valor',
    context: 'Adulto',
    reference: 'referencia',
    explanation: 'explicación',
    level: level,
    options: const ['normal', 'alterado'],
    sources: const [],
    answer: 'normal',
    skillId: 'classification',
    variantFingerprint: variant,
  );
  final timestamp = at ?? DateTime(2026, 1, 1);
  return Attempt(
    id: '$session-${question.id}',
    sessionId: session,
    mode: 'study',
    question: question,
    selected: correct ? 'normal' : 'alterado',
    elapsedMs: elapsedMs,
    timedOut: false,
    at: timestamp,
    masteryBefore: 0,
    masteryAfter: correct ? 1 : 0,
    confidence: confidence,
    evaluatedCorrect: correct,
  );
}
