import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:drift/native.dart';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/data/database.dart';
import 'package:medicina_elemental/domain/bank.dart';
import 'package:medicina_elemental/domain/learning_reports.dart';
import 'package:medicina_elemental/domain/models.dart';
import 'package:medicina_elemental/domain/story_mode.dart';
import 'core_test.dart' show testBank, makeAttempt;

void main() {
  test(
    'SQLite commit is idempotent; reopen preserves history, schema and snapshot',
    () async {
      final dir = Directory('build/test-databases')
        ..createSync(recursive: true);
      final file = File('${dir.path}/${newId()}.sqlite');
      var db = AppDatabase(NativeDatabase(file));
      final bank = testBank();
      final q = bank.instantiate(bank.templates.first, Random(0));
      final attempt = makeAttempt(q);
      final s = StudySession(
        id: attempt.sessionId,
        mode: 'quick',
        limit: 10,
        question: q,
        attempts: [attempt],
      );
      const milestones = '{"all":{"highestLevel":2}}';
      await db.save(s, attempt: attempt, levelMilestonesPayload: milestones);
      await db.save(s, attempt: attempt);
      expect((await db.history()).length, 1);
      expect((await db.activeSession())!.toJson(), s.toJson());
      expect(
        (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
          'user_version',
        ),
        7,
      );
      expect(
        (await db.customSelect('PRAGMA foreign_key_list(attempt_rows)').get())
            .length,
        1,
      );
      final stored = await db.storedPerformance();
      expect(stored, hasLength(1));
      expect(stored.values.single.attempts, 1);
      expect(await db.readConfig('level_progress_milestones'), milestones);
      await db.close();
      db = AppDatabase(NativeDatabase(file));
      expect((await db.history()).single.question.toJson(), q.toJson());
      expect((await db.activeSession())!.attempts.length, 1);
      expect((await db.storedPerformance()).values.single.correct, 1);
      expect(await db.readConfig('level_progress_milestones'), milestones);
      await db.save(s.copy(completed: true));
      expect(await db.activeSession(), isNull);
      expect((await db.history()).length, 1);
      await db.close();
    },
  );
  test('SQLite failure rolls back session and attempt together', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final bank = testBank();
    final q = bank.instantiate(bank.templates.first, Random(0));
    final initial = StudySession(
      id: 's',
      mode: 'quick',
      limit: 10,
      question: q,
    );
    await db.save(initial);
    final invalid = makeAttempt(q, session: 'nonexistent');
    await expectLater(
      db.save(initial.copy(attempts: [invalid]), attempt: invalid),
      throwsA(anything),
    );
    expect((await db.activeSession())!.attempts, isEmpty);
    expect(await db.history(), isEmpty);
    await db.close();
  });
  test(
    'clinical learning reports wait for ten complete sessions and persist',
    () async {
      final dir = Directory('build/test-databases')
        ..createSync(recursive: true);
      final file = File('${dir.path}/${newId()}-clinical-reports.sqlite');
      final content = ContentBank(
        '{"version":"test","templates":[],"sources":[]}',
        clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
      );
      final q = content.instantiate(content.clinicalTemplates.first, Random(2));
      var db = AppDatabase(NativeDatabase(file));
      final notifications = <String>[];
      db.onLearningReportReady = notifications.add;

      Future<void> saveClinical(String id, {required int index}) async {
        final at = DateTime.utc(2026, 1, 1).add(Duration(days: index));
        final a = makeAttempt(q, correct: index.isEven, session: id, at: at);
        final session = StudySession(
          id: id,
          mode: 'study',
          moduleId: 'clinical',
          limit: 1,
          completed: true,
          completedAt: at,
          completionReason: 'natural',
          question: q,
          attempts: [a],
        );
        await db.save(session, attempt: a);
      }

      for (var i = 0; i < 9; i++) {
        await saveClinical('clinical-$i', index: i);
      }
      final excludedAttempt = makeAttempt(
        q,
        session: 'laboratory-1',
        at: DateTime.utc(2026, 2, 1),
      );
      await db.save(
        StudySession(
          id: 'laboratory-1',
          mode: 'quick',
          moduleId: 'laboratory',
          limit: 1,
          completed: true,
          completedAt: DateTime.utc(2026, 2, 1),
          completionReason: 'natural',
          question: q,
          attempts: [excludedAttempt],
        ),
        attempt: excludedAttempt,
      );
      final earlyAttempt = makeAttempt(
        q,
        session: 'clinical-manual',
        at: DateTime.utc(2026, 2, 2),
      );
      await db.save(
        StudySession(
          id: 'clinical-manual',
          mode: 'study',
          moduleId: 'clinical',
          limit: 2,
          completed: true,
          completedAt: DateTime.utc(2026, 2, 2),
          completionReason: 'manual',
          question: q,
          attempts: [earlyAttempt],
        ),
        attempt: earlyAttempt,
      );
      var state = await db.learningReportState();
      expect(state['completedTowardNext'], 9);
      expect(state['reports'], isEmpty);
      expect(notifications, isEmpty);

      await db.startLearningReportPeriod();
      await saveClinical('clinical-9', index: 9);
      state = await db.learningReportState();
      expect((state['reports'] as List), hasLength(1));
      expect(state['completedTowardNext'], 0);
      final report = Map<String, dynamic>.from(
        (state['reports'] as List).first,
      );
      expect(notifications, [report['id']]);
      final metrics = Map<String, dynamic>.from(report['metrics'] as Map);
      expect(metrics['attempts'], 10);
      expect(metrics['uniqueQuestions'], 1);
      expect(metrics['repeats'], 9);
      expect(metrics['correct'], 5);
      expect(metrics['incorrect'], 5);
      final signals = Map<String, dynamic>.from(report['signals'] as Map);
      expect(signals['repeatedQuestionErrors'], hasLength(1));
      final exported = ClinicalLearningReport.fromJson(report);
      final markdown = exported.toMarkdown();
      final shared = exported.toSharePayload();
      final sharedJson = jsonDecode(shared['json']!) as Map<String, dynamic>;
      expect(sharedJson['id'], report['id']);
      expect(sharedJson['metrics']['attempts'], 10);
      expect(shared['markdown'], contains(q.prompt));
      expect(shared['markdown'], contains(q.answer));
      expect(shared['markdown'], contains('Solicitud de análisis'));
      expect(markdown, contains(q.prompt));
      expect(markdown, contains(q.answer));
      expect(markdown, contains('Alternativas:'));
      expect(
        jsonDecode(jsonEncode(exported.toJson()))['metrics']['attempts'],
        10,
      );
      expect((state['periods'] as List).single['reportIds'], [report['id']]);

      // Re-saving the same completed session must not create a second report.
      final stored = await db
          .customSelect(
            'SELECT payload FROM session_rows WHERE id = ?',
            variables: [Variable.withString('clinical-9')],
          )
          .getSingle();
      await db.save(
        StudySession.fromJson(jsonDecode(stored.read<String>('payload'))),
      );
      expect(notifications, hasLength(1));
      expect(
        ((await db.learningReportState())['reports'] as List),
        hasLength(1),
      );

      for (var i = 10; i < 20; i++) {
        await saveClinical('clinical-$i', index: i);
      }
      await db.stopLearningReportPeriod();
      state = await db.learningReportState();
      expect((state['reports'] as List), hasLength(2));
      expect(notifications.toSet(), hasLength(2));
      expect((state['periods'] as List).single['ended'], isTrue);
      expect((state['periods'] as List).single['reportIds'], hasLength(2));
      await db.customStatement('PRAGMA user_version = 5');
      await db.close();

      // Reopening as a version-5 database exercises the additive migration
      // while retaining the already populated history and report records.
      db = AppDatabase(NativeDatabase(file));
      state = await db.learningReportState();
      expect(
        (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
          'user_version',
        ),
        7,
      );
      expect((state['reports'] as List), hasLength(2));
      final period = await db.learningPeriod(
        state['periods'].first['id'] as String,
      );
      expect((period!['reports'] as List), hasLength(2));
      await db.close();
    },
  );
  test(
    'story progress and active combat snapshot survive closing and reopening',
    () async {
      final dir = Directory('build/test-databases')
        ..createSync(recursive: true);
      final file = File('${dir.path}/${newId()}-story-progress.sqlite');
      var db = AppDatabase(NativeDatabase(file));
      final question = testBank().instantiate(
        testBank().templates.first,
        Random(7),
      );
      final combat = StoryCombatState.start(
        StoryWorldCatalog.world1.stages.first,
      );
      final session = StudySession(
        id: 'story-session',
        mode: 'zombie',
        limit: 20,
        question: question,
        purpose: 'story',
        storyWorldId: 'world_1_outskirts',
        storyStageId: 'w1_stage_01',
        storyConfigurationVersion: 'test-v1',
        storyCombat: combat,
      );
      final achievedAt = DateTime.utc(2026, 9, 30);
      final twoStars = StoryStageProgress(
        worldId: 'world_1_outskirts',
        stageId: 'w1_stage_01',
        bestStars: 2,
        firstCompletedAt: achievedAt,
      );
      await db.save(
        session,
        storyProgressPayload: jsonEncode(twoStars.toJson()),
      );
      final lowerLater = twoStars.merge(1, DateTime.utc(2026, 10, 1));
      await db.save(
        session,
        storyProgressPayload: jsonEncode(lowerLater.toJson()),
      );
      expect((await db.storyProgress('world_1_outskirts')).single.bestStars, 2);
      await db.close();

      db = AppDatabase(NativeDatabase(file));
      final savedSession = await db.activeSession();
      expect(savedSession?.storyStageId, 'w1_stage_01');
      expect(savedSession?.storyCombat?.zombies, hasLength(2));
      final savedProgress = (await db.storyProgress(
        'world_1_outskirts',
      )).single;
      expect(savedProgress.bestStars, 2);
      expect(savedProgress.firstCompletedAt, achievedAt);
      await db.close();
    },
  );
  test('review flags persist and can be marked resolved', () async {
    final db = AppDatabase(NativeDatabase.memory());
    final flag = ReviewFlag(
      id: 'flag-1',
      taskId: 'task-1',
      conceptId: 'lab:na',
      skillId: 'classification',
      prompt: 'Na 128 mEq/L',
      options: 'Bajo | Normal | Alto',
      consideredAnswer: 'Hiponatremia',
      userAnswer: 'Normal',
      note: 'Revisar contexto',
      level: 2,
      elapsedMs: 1200,
      at: DateTime(2026, 1, 1),
      reason: 'Contenido médico',
      contentVersion: 'test/1',
    );
    await db.saveFlag(flag);
    expect((await db.flags()).single.status, 'pending');
    await db.saveFlag(flag.copy(status: 'resolved'));
    expect((await db.flags()).single.status, 'resolved');
    await db.close();
  });
  test(
    '3-to-4 migration permutes saved session, attempts, policies and flags once',
    () async {
      final dir = Directory('build/test-databases')
        ..createSync(recursive: true);
      final file = File('${dir.path}/${newId()}-level-order.sqlite');
      var db = AppDatabase(NativeDatabase(file));
      final baseQuestion = testBank().instantiate(
        testBank().templates.first,
        Random(19),
      );
      final legacyQuestion = Question.fromJson({
        ...baseQuestion.toJson(),
        'level': 1,
        'skillId': 'classification',
      });
      final attempt = makeAttempt(legacyQuestion, session: 'legacy-session');
      final session = StudySession(
        id: 'legacy-session',
        mode: 'quick',
        level: 1,
        limit: 10,
        question: legacyQuestion,
        attempts: [attempt],
      );
      await db.save(session, attempt: attempt);
      final flag = ReviewFlag(
        id: 'old-flag',
        taskId: legacyQuestion.id,
        conceptId: legacyQuestion.conceptId,
        skillId: legacyQuestion.skillId,
        prompt: legacyQuestion.prompt,
        options: legacyQuestion.options.join(' | '),
        consideredAnswer: legacyQuestion.answer,
        userAnswer: 'respuesta',
        note: 'nota',
        level: 2,
        elapsedMs: 900,
        at: DateTime.utc(2026, 9, 1),
        reason: 'UX / Otro',
        contentVersion: legacyQuestion.version,
      );
      await db.saveFlag(flag);
      await db.writeConfig(
        'learning_policy',
        '{"version":"old","responseTargetMs":{"1":4100,"2":5200,"3":6300}}',
      );
      await db.writeConfig(
        'level_progress_policy',
        '{"version":"old","byLevel":{"1":{"recentWindow":11},"2":{"recentWindow":12},"3":{"recentWindow":13}}}',
      );
      await db.writeConfig('level_progress_milestones', '{"all":{}}');
      await db.customStatement(
        '''INSERT INTO personal_score_records
      (session_id, score, completed_at, level, mode, question_limit,
       answered_count, score_policy_version, category_key)
      VALUES ('legacy-score', 44, 1000, 1, 'quick', 10, 10, 'v1', '1|quick|10')''',
      );
      await db.customStatement('PRAGMA user_version = 3');
      await db.close();

      db = AppDatabase(NativeDatabase(file));
      var restored = (await db.activeSession())!;
      expect(restored.level, 3);
      expect(restored.question.level, 3);
      expect(restored.attempts.single.question.level, 3);
      expect((await db.history()).single.question.level, 3);
      expect((await db.flags()).single.level, 1);
      final targets =
          jsonDecode((await db.readConfig('learning_policy'))!)
              as Map<String, dynamic>;
      expect(targets['responseTargetMs'], {'3': 4100, '1': 5200, '2': 6300});
      final levelPolicy =
          jsonDecode((await db.readConfig('level_progress_policy'))!)
              as Map<String, dynamic>;
      expect(levelPolicy['byLevel'].keys.toSet(), {'1', '2', '3'});
      expect(levelPolicy['byLevel']['3']['recentWindow'], 11);
      expect(levelPolicy['byLevel']['1']['recentWindow'], 12);
      expect(levelPolicy['byLevel']['2']['recentWindow'], 13);
      expect(await db.readConfig('level_progress_milestones'), isNull);
      expect(
        await db.readConfig(
          'level_progress_milestones_before_level_order_2026_09',
        ),
        '{"all":{}}',
      );
      final scores = await db.personalScores();
      expect(scores.single.level, 3);
      expect(scores.single.categoryKey, '3|quick|10');
      expect(
        (await db.customSelect('PRAGMA user_version').getSingle()).read<int>(
          'user_version',
        ),
        7,
      );
      await db.close();

      db = AppDatabase(NativeDatabase(file));
      restored = (await db.activeSession())!;
      expect(restored.level, 3, reason: 'the migration must not run twice');
      expect(restored.question.level, 3);
      await db.close();
    },
  );
  test(
    'local learning policy configuration survives reopening the database',
    () async {
      final dir = Directory('build/test-databases')
        ..createSync(recursive: true);
      final file = File('${dir.path}/${newId()}-config.sqlite');
      var db = AppDatabase(NativeDatabase(file));
      await db.writeConfig('learning_policy', '{"version":"pilot-2"}');
      expect(await db.readConfig('learning_policy'), '{"version":"pilot-2"}');
      await db.close();
      db = AppDatabase(NativeDatabase(file));
      expect(await db.readConfig('learning_policy'), '{"version":"pilot-2"}');
      await db.close();
    },
  );
}
