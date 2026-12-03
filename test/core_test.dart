import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/application/controller.dart';
import 'package:medicina_elemental/data/database.dart';
import 'package:medicina_elemental/domain/bank.dart';
import 'package:medicina_elemental/domain/models.dart';
import 'package:medicina_elemental/domain/policy.dart';
import 'package:medicina_elemental/domain/selector.dart';
import 'package:medicina_elemental/domain/story_mode.dart';

class MemoryRepository implements StudyRepository {
  final List<Attempt> attempts = [];
  StudySession? saved;
  bool fail = false;
  @override
  Future<List<Attempt>> history() async => [...attempts];
  @override
  Future<StudySession?> activeSession() async =>
      saved?.completed == false ? saved : null;
  @override
  Future<void> save(
    StudySession session, {
    Attempt? attempt,
    String? levelMilestonesPayload,
    String? storyProgressPayload,
  }) async {
    if (fail) throw const FileSystemException('Disk full');
    saved = StudySession.fromJson(jsonDecode(jsonEncode(session.toJson())));
    if (attempt != null && !attempts.any((a) => a.id == attempt.id)) {
      attempts.add(attempt);
    }
  }
}

class FakeClock extends ResponseClock {
  int ms = 0;
  @override
  int get activeMs => ms;
  @override
  int? get measuredMs => interrupted ? null : ms;
  @override
  void reset() {
    super.reset();
    ms = 0;
  }
}

ContentBank testBank() => ContentBank(
  File('assets/content/laboratory.json').readAsStringSync(),
  includeDrafts: true,
);
Attempt makeAttempt(
  Question q, {
  bool correct = true,
  int? ms = 1000,
  String session = 's1',
  String mode = 'quick',
  DateTime? at,
  String? confidence,
  String? errorTag,
}) => Attempt(
  id: newId(),
  sessionId: session,
  mode: mode,
  confidence: confidence,
  question: q,
  selected: correct
      ? q.answer
      : q.options.isEmpty
      ? '0|0'
      : q.options.firstWhere((o) => o != q.answer),
  elapsedMs: ms,
  timedOut: false,
  at: at ?? DateTime.now(),
  masteryBefore: 0,
  masteryAfter: 0,
  errorTag: errorTag,
);

void main() {
  late ContentBank bank;
  setUp(() => bank = testBank());
  test(
    '100 templates, all variants unique answers, levels and topic coverage',
    () {
      expect(bank.templates.length, 100);
      expect(bank.templates.map((t) => t['level']).toSet(), {1, 2, 3, 4});
      for (final t in bank.templates) {
        for (var seed = 0; seed < 20; seed++) {
          final q = bank.instantiate(t, Random(seed));
          expect(q.options.toSet().length, q.options.length);
          if (q.presentationKind == 'range') {
            expect(q.options, isEmpty);
          } else {
            expect(q.options.where((v) => v == q.answer).length, 1);
          }
          expect(q.sources, isNotEmpty);
          expect(q.reference, isNotEmpty);
          expect(q.context, isNotEmpty);
          expect(Question.fromJson(q.toJson()).toJson(), q.toJson());
        }
      }
    },
  );
  test('production includes only the approved catalog', () {
    final raw = File('assets/content/laboratory.json').readAsStringSync();
    final production = ContentBank(raw);
    expect(production.templates, hasLength(100));
    expect(
      production.templates.every((t) => t['status'] == 'approved'),
      isTrue,
    );
    final data = jsonDecode(raw);
    data['templates'][0]['reviewer'] = null;
    expect(() => ContentBank(jsonEncode(data)), throwsFormatException);
  });
  test('N5 selects only synthetic reports and tags report-reading skill', () {
    final selector = AdaptiveSelector(bank, random: Random(12));
    final reports = selector.candidates([], level: 5);
    expect(reports.length, greaterThanOrEqualTo(3));
    expect(reports.every((t) => (t['level'] as int) == 5), isTrue);
    expect(
      selector
          .candidates([], level: 4)
          .any((t) => (t['level'] as int? ?? 4) >= 5),
      isFalse,
    );
    final q = bank.instantiate(reports.first, Random(0), levelOverride: 5);
    expect(q.level, 5);
    expect(q.skillId, 'report_reading');
    expect(q.title, 'Lee el informe');
    expect(q.presentationKind, 'pattern');
  });
  test('N6 selects concise microcontexts and uses integration skill', () {
    final selector = AdaptiveSelector(bank, random: Random(14));
    final microcontexts = selector.candidates([], level: 6);
    expect(microcontexts.length, greaterThanOrEqualTo(3));
    final q = bank.instantiate(
      microcontexts.first,
      Random(0),
      levelOverride: 6,
    );
    expect(q.level, 6);
    expect(q.skillId, 'integration');
    expect(q.title, 'Integra el contexto');
    expect(q.context, isNotEmpty);
  });
  test(
    'adaptive N3 templates render interval recovery without an invented value',
    () {
      final template = bank.templates.firstWhere((t) => t['id'] == 'k_normal');
      final q = bank.instantiate(template, Random(21));
      expect(q.level, 3);
      expect(q.presentationKind, 'range');
      expect(q.skillId, 'normal_range_recall');
      expect(q.prompt, 'Potasio (mEq/L)');
      expect(q.prompt, isNot(contains(RegExp(r'\d'))));
    },
  );
  test(
    'N3 preparation references show unit and context without revealing limits',
    () {
      final lines = bank.normalRecallReferenceLines(topic: 'hemograma');
      expect(lines, isNotEmpty);
      expect(lines.every((line) => !line.contains('–')), isTrue);
      expect(lines.any((line) => line.contains('g/dL')), isTrue);
      expect(lines.any((line) => line.contains('Mujer adulta')), isTrue);
    },
  );
  test('fixed N1-N3 levels preserve the new skill order', () {
    final selector = AdaptiveSelector(bank, random: Random(31));
    final q1 = selector.next([], level: 1);
    final q2 = selector.next([], level: 2);
    final q3 = selector.next([], level: 3);
    expect(q1.skillId, 'classification');
    expect(q2.skillId, 'boundary_discrimination');
    expect(q3.skillId, 'normal_range_recall');
    expect(q1.presentationKind, 'number');
    expect(q2.presentationKind, 'number');
    expect(q3.presentationKind, 'range');
  });
  test('directed review can restrict the pool to selected concepts', () {
    final selector = AdaptiveSelector(bank, random: Random(15));
    final potassium = 'lab:k';
    final selected = selector.candidates(
      [],
      topics: {'electrolitos'},
      concepts: {potassium},
      level: 1,
    );
    expect(selected, isNotEmpty);
    expect(selected.every((template) => template['analyte'] == 'k'), isTrue);

    final question = selector.next(
      [],
      topics: {'electrolitos'},
      concepts: {potassium},
      level: 1,
    );
    final session = StudySession(
      id: 'directed-1',
      mode: 'manual',
      topics: const ['electrolitos'],
      concepts: [potassium],
      level: 1,
      limit: 10,
      question: question,
      sessionOrigin: 'manual',
      purpose: 'manual_review',
    );
    final restored = StudySession.fromJson(
      jsonDecode(jsonEncode(session.toJson())),
    );
    expect(restored.concepts, [potassium]);
    expect(restored.sessionOrigin, 'manual');
  });
  test('selection reason survives an active session snapshot', () {
    final q = bank.instantiate(
      bank.templates.firstWhere((t) => t['id'] == 'k_low'),
      Random(24),
    );
    final session = StudySession(
      id: 'reason-1',
      mode: 'quick',
      limit: 10,
      question: q,
      selectionReason: 'error reciente + recuperación programada',
    );
    final restored = StudySession.fromJson(
      jsonDecode(jsonEncode(session.toJson())),
    );
    expect(restored.selectionReason, contains('recuperación programada'));
  });
  test(
    'boundary variants remain normal; invalid rounded variants are rejected',
    () {
      final data = jsonDecode(
        File('assets/content/laboratory.json').readAsStringSync(),
      );
      data['analytes'][0]['normal'] = [136, 145];
      expect(
        ContentBank(jsonEncode(data), includeDrafts: true).templates.length,
        100,
      );
      data['analytes'][0]['low'] = [136];
      expect(() => ContentBank(jsonEncode(data)), throwsFormatException);
    },
  );
  test(
    'errors weighted above slow, slow above fast; overdue increases priority',
    () {
      final selector = AdaptiveSelector(bank, random: Random(4));
      final t = bank.templates.first;
      final q = bank.instantiate(t, Random(0));
      final now = DateTime.now();
      final error = selector.weight(t, [makeAttempt(q, correct: false)], now);
      final slow = selector.weight(t, [makeAttempt(q, ms: 6000)], now);
      final fast = selector.weight(t, [makeAttempt(q)], now);
      expect(error, greaterThan(slow));
      expect(slow, greaterThan(fast));
      expect(
        selector.weight(t, [
          makeAttempt(q, at: now.subtract(const Duration(days: 5))),
        ], now),
        greaterThan(fast),
      );
    },
  );
  test('high-confidence errors receive additional adaptive priority', () {
    final selector = AdaptiveSelector(bank, random: Random(4));
    final t = bank.templates.first;
    final q = bank.instantiate(t, Random(0));
    final now = DateTime.now();
    final ordinary = selector.weight(t, [makeAttempt(q, correct: false)], now);
    final confident = selector.weight(t, [
      makeAttempt(q, correct: false, confidence: 'Muy segura'),
    ], now);
    expect(confident, greaterThan(ordinary));
  });
  test('three different intervening concepts before repetition', () {
    final selector = AdaptiveSelector(bank, random: Random(9));
    final history = <Attempt>[];
    for (var i = 0; i < 100; i++) {
      final q = selector.next(history);
      expect(
        history.reversed.take(3).map((a) => a.question.conceptId),
        isNot(contains(q.conceptId)),
      );
      history.add(makeAttempt(q, correct: false));
    }
  });
  test('error schedules a different variant after two intervening items', () {
    final selector = AdaptiveSelector(bank, random: Random(22));
    final target = bank.templates.firstWhere((t) => t['id'] == 'k_low');
    final others = bank.templates
        .where((t) => t['level'] == 1 && t['analyte'] != 'k')
        .take(2)
        .toList();
    final failedQuestion = bank.instantiate(target, Random(1));
    final sessionHistory = <Attempt>[
      makeAttempt(failedQuestion, correct: false, session: 'corrective'),
      makeAttempt(
        bank.instantiate(others[0], Random(2)),
        session: 'corrective',
      ),
      makeAttempt(
        bank.instantiate(others[1], Random(3)),
        session: 'corrective',
      ),
    ];
    final next = selector.next(
      sessionHistory,
      level: 1,
      sessionHistory: sessionHistory,
    );
    expect(next.conceptId, 'lab:k');
    expect(next.templateId, isNot(failedQuestion.templateId));
    expect(
      selector.explain(sessionHistory, target, DateTime.now()),
      contains('recuperación programada'),
    );
  });
  test('successful recovery schedules a later recheck', () {
    final selector = AdaptiveSelector(bank, random: Random(23));
    final target = bank.templates.firstWhere((t) => t['id'] == 'k_low');
    final others = bank.templates
        .where((t) => t['level'] == 1 && t['analyte'] != 'k')
        .take(2)
        .toList();
    final failedQuestion = bank.instantiate(target, Random(4));
    final history = <Attempt>[
      makeAttempt(failedQuestion, correct: false, session: 'spacing'),
      makeAttempt(bank.instantiate(others[0], Random(5)), session: 'spacing'),
      makeAttempt(bank.instantiate(others[1], Random(6)), session: 'spacing'),
    ];
    final recovery = selector.next(history, level: 1, sessionHistory: history);
    history.add(makeAttempt(recovery, session: 'spacing'));
    for (var i = 0; i < 9; i++) {
      history.add(
        makeAttempt(
          bank.instantiate(others[i % others.length], Random(30 + i)),
          session: 'spacing',
        ),
      );
    }
    final recheck = selector.next(history, level: 1, sessionHistory: history);
    expect(recheck.conceptId, 'lab:k');
  });
  test(
    'retention stays separate and only confirms after a delayed recovery',
    () {
      final q = bank.instantiate(bank.templates.first, Random(3));
      final first = DateTime(2026, 1, 1);
      final performance = ConceptSkillPerformance.index([
        makeAttempt(q, session: 's1', at: first),
        makeAttempt(q, session: 's2', at: first.add(const Duration(days: 8))),
      ]).values.single;
      expect(performance.state, PerformanceState.learning);
      expect(performance.retention, RetentionState.confirmed);
      expect(performance.retentionChecks, 1);
    },
  );
  test(
    'progression requires 20 attempts, 90 percent, and two sessions; speed does not block',
    () {
      final q = bank.instantiate(
        bank.template('na_low'),
        Random(0),
        levelOverride: 1,
      );
      final list = List.generate(
        20,
        (i) => makeAttempt(q, correct: i < 18, ms: 20000),
      );
      expect(recommendedLevel(list), 1);
      list[19] = makeAttempt(q, correct: false, session: 's2');
      expect(recommendedLevel(list), 2);
      expect(recommendedLevel(list.take(19).toList()), 1);
      expect(
        recommendedLevel(
          list
              .map((a) => makeAttempt(q, mode: 'zombie', session: a.sessionId))
              .toList(),
        ),
        1,
      );
    },
  );
  test(
    'learning policy is configurable and is snapshotted in a session',
    () async {
      final policy = LearningPolicy.defaults.copyWith(
        version: 'test-policy',
        spacingDays: [1, 2, 4],
        responseTargetMs: {1: 2500, 2: 3500},
      );
      final repo = MemoryRepository();
      final controller = StudyController(
        repo,
        bank,
        clock: FakeClock(),
        policy: policy,
      );
      await controller.start(level: 1);
      expect(controller.session!.policyVersion, 'test-policy');
      controller.questionVisible();
      await controller.answer(controller.session!.question.answer);
      final attempt = controller.history.single;
      expect(attempt.policyVersion, 'test-policy');
      final hours = attempt.dueAt!.difference(attempt.at).inHours;
      expect(hours, greaterThanOrEqualTo(47));
      expect(hours, lessThanOrEqualTo(48));
      expect(attempt.question.level, 1);
      expect(attempt.elapsedMs, isNotNull);
    },
  );
  test('learning policy round-trips JSON without losing calibration', () {
    final policy = LearningPolicy.defaults.copyWith(
      version: 'pilot-1',
      masteryAccuracyCutoff: .85,
      spacingDays: [1, 2, 5, 12],
      responseTargetMs: {1: 2200, 2: 4200},
    );
    final restored = LearningPolicy.fromJson(policy.toJson());
    expect(restored.version, 'pilot-1');
    expect(restored.masteryAccuracyCutoff, .85);
    expect(restored.spacingDays, [1, 2, 5, 12]);
    expect(restored.targetMsFor(1), 2200);
    expect(restored.targetMsFor(6), LearningPolicy.defaults.targetMsFor(6));
  });
  test(
    'error footprint distinguishes observable difficulty types and survives JSON',
    () {
      final identify = Iterable<int>.generate(20)
          .map(
            (seed) => bank.instantiate(
              bank.template('na_low'),
              Random(seed),
              levelOverride: 1,
            ),
          )
          .firstWhere(
            (question) => question.answer.toLowerCase().contains('hipo'),
          );
      final high = identify.options.firstWhere(
        (option) => option.toLowerCase().contains('hiper'),
      );
      expect(
        errorFootprintFor(
          identify,
          reason: 'answer',
          correct: false,
          timedOut: false,
          selected: high,
          elapsedMs: 1200,
        ),
        'direction',
      );
      final recall = bank.instantiate(
        bank.template('na_normal'),
        Random(3),
        levelOverride: 3,
      );
      expect(
        errorFootprintFor(
          recall,
          reason: 'answer',
          correct: false,
          timedOut: false,
          selected: '0|0',
          elapsedMs: 5000,
        ),
        'retrieval',
      );
      final tagged = makeAttempt(
        identify,
        correct: false,
        errorTag: 'direction',
      );
      expect(Attempt.fromJson(tagged.toJson()).errorTag, 'direction');
      final performance = ConceptSkillPerformance.index([tagged]).values.single;
      expect(performance.errorFootprints['direction'], 1);
    },
  );
  test('median excludes errors and interrupted questions', () {
    final q = bank.instantiate(bank.templates.first, Random(0));
    expect(
      medianTime([
        makeAttempt(q, ms: 1000),
        makeAttempt(q, ms: 3000),
        makeAttempt(q, correct: false, ms: 9000),
        makeAttempt(q, ms: null),
      ]),
      2,
    );
  });
  test(
    'failed save is visible; retry preserves exact attempt and blocks double taps',
    () async {
      final repo = MemoryRepository();
      final clock = FakeClock();
      final c = StudyController(repo, bank, clock: clock);
      await c.start();
      c.questionVisible();
      clock.ms = 1200;
      repo.fail = true;
      final answer = c.session!.question.answer;
      await c.answer(answer);
      expect(c.error, isNotNull);
      expect(c.history, isEmpty);
      expect(c.session!.attempts, isEmpty);
      await c.answer(answer);
      repo.fail = false;
      expect(await c.retry(), true);
      expect(c.history.length, 1);
      expect(repo.attempts.length, 1);
      expect(c.session!.attempts.single.elapsedMs, 1200);
      await c.answer(answer);
      expect(repo.attempts.length, 1);
    },
  );
  test('review flags never borrow the previous question answer', () async {
    final repo = MemoryRepository();
    final c = StudyController(repo, bank, clock: FakeClock());
    await c.start();
    c.questionVisible();
    final first = c.session!.question;
    await c.answer(first.answer);
    await c.advance();
    final second = c.session!.question;
    expect(second.id, isNot(first.id));

    await c.addReviewFlag(question: second, reason: 'UX / Otro');
    expect(c.flags.single.taskId, second.id);
    expect(c.flags.single.userAnswer, isNull);
    expect(c.flags.single.elapsedMs, isNull);
  });
  test(
    'pause excludes latency and session survives restart with variants intact',
    () async {
      final repo = MemoryRepository();
      final c = StudyController(repo, bank, clock: FakeClock());
      await c.start();
      c.questionVisible();
      c.pause();
      c.resume();
      await c.answer(c.session!.question.answer);
      expect(c.history.single.elapsedMs, isNull);
      final restored = StudyController(repo, bank);
      await restored.load();
      expect(restored.session!.toJson(), c.session!.toJson());
      expect(restored.paused, true);
    },
  );
  test(
    'quick and study end at 10 and 30, saved completed sessions do not resume',
    () async {
      for (final mode in ['quick', 'study']) {
        final repo = MemoryRepository();
        final c = StudyController(repo, bank, clock: FakeClock());
        await c.start(mode: mode);
        final count = mode == 'quick' ? 10 : 30;
        for (var i = 0; i < count; i++) {
          c.questionVisible();
          await c.answer(c.session!.question.answer);
          await c.advance();
        }
        expect(c.session!.completed, true);
        expect(c.session!.attempts.length, count);
        expect(await repo.activeSession(), isNull);
        expect(c.session!.bestStreak, count);
      }
    },
  );
  test(
    'zombie late correct tap becomes timeout, three timeouts end game',
    () async {
      final repo = MemoryRepository();
      final clock = FakeClock();
      final c = StudyController(repo, bank, clock: clock);
      await c.start(mode: 'zombie');
      for (var i = 0; i < 3; i++) {
        c.questionVisible();
        clock.ms = c.deadlineMs + 1;
        await c.answer(c.session!.question.answer);
        await c.advance();
      }
      expect(c.session!.lives, 0);
      expect(c.session!.completed, true);
      expect(c.history.every((a) => a.timedOut && !a.correct), true);
    },
  );
  test(
    'zombie accelerates after five hits, slows after loss, ends at 20',
    () async {
      final repo = MemoryRepository();
      final c = StudyController(repo, bank, clock: FakeClock());
      await c.start(mode: 'zombie');
      for (var i = 0; i < 5; i++) {
        c.questionVisible();
        await c.answer(c.session!.question.answer);
        await c.advance();
      }
      expect(c.session!.zombieFactor, closeTo(1.8, .001));
      c.questionVisible();
      final zombieQuestion = c.session!.question;
      final wrong = zombieQuestion.options.isEmpty
          ? '0|0'
          : zombieQuestion.options.firstWhere(
              (a) => a != zombieQuestion.answer,
            );
      await c.answer(wrong);
      await c.advance();
      expect(c.session!.zombieFactor, closeTo(1.98, .001));
      while (!c.session!.completed) {
        c.questionVisible();
        await c.answer(c.session!.question.answer);
        await c.advance();
      }
      expect(c.session!.attempts.length, 20);
    },
  );
  test(
    'story selects the stage concept pool and advances immediately after save',
    () async {
      final repo = MemoryRepository();
      final c = StudyController(repo, bank, clock: FakeClock());
      final stages = StoryWorldCatalog.world1.stages;
      expect(await c.tryStartStoryStage(stages[1]), isFalse);
      expect(await c.tryStartStoryStage(stages.first), isTrue);
      expect(c.session!.purpose, 'story');
      expect(c.session!.level, 1);
      expect(stages.first.concepts, contains(c.session!.question.conceptId));
      expect(c.session!.storyCombat!.zombies, hasLength(2));

      expect(c.canAnswer, isFalse);
      c.completeStoryPreparation();
      c.questionVisible();
      await c.answer(c.session!.question.answer);
      expect(c.session!.attempts, hasLength(1));
      expect(c.session!.correct, 1);
      expect(c.session!.answered, isFalse);
      expect(c.session!.storyCombat!.zombies, hasLength(2));
      expect(c.session!.storyCombat!.pendingSpawns, 3);
    },
  );
  test(
    'story preparation gates response and preserves resumed question and score clock',
    () async {
      final repo = MemoryRepository();
      final clock = FakeClock();
      final c = StudyController(repo, bank, clock: clock);
      await c.tryStartStoryStage(StoryWorldCatalog.world1.stages.first);
      c.questionVisible();
      expect(clock.started, false);
      final combat = c.session!.storyCombat;
      c.tickStory();
      c.tickStory();
      expect(c.session!.storyCombat, same(combat));
      await c.answer(c.session!.question.answer);
      expect(c.session!.attempts, isEmpty);
      c.completeStoryPreparation();
      c.questionVisible();
      expect(clock.started, true);
      final scoreStart = c.session!.scoreQuestionStartedAt;
      final questionId = c.session!.question.id;
      clock.ms = 1200;
      c.pause();
      c.resume();
      expect(c.storyPreparing, true);
      expect(c.canAnswer, false);
      c.questionVisible();
      expect(c.session!.scoreQuestionStartedAt, scoreStart);
      expect(clock.activeMs, 1200);
      c.completeStoryPreparation();
      expect(c.session!.question.id, questionId);
      expect(c.canAnswer, true);
      final restored = StudyController(repo, bank, clock: FakeClock());
      await restored.load();
      expect(restored.paused, true);
      restored.resume();
      expect(restored.storyPreparing, true);
      expect(restored.session!.question.id, questionId);
      expect(restored.session!.scoreQuestionStartedAt, scoreStart);
      restored.completeStoryPreparation();
      restored.questionVisible();
      expect(restored.canAnswer, true);
    },
  );
}
