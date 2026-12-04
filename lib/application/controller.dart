import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../data/database.dart';
import '../domain/bank.dart';
import '../domain/models.dart';
import '../domain/level_progress.dart';
import '../domain/policy.dart';
import '../domain/selector.dart';
import '../domain/session_scoring.dart';
import '../domain/clinical_priority.dart';
import '../domain/story_mode.dart';
import 'pomodoro_timer.dart';
import 'pomodoro_todos.dart';

final studyProvider = ChangeNotifierProvider<StudyController>(
  (ref) => throw UnimplementedError('Override at startup'),
);

final pomodoroProvider = ChangeNotifierProvider<PomodoroTimer>((ref) {
  final repository = ref.watch(studyProvider).repository;
  final timer = PomodoroTimer(
    database: repository is AppDatabase ? repository : null,
  );
  unawaited(timer.load());
  return timer;
});

final pomodoroTodosProvider = ChangeNotifierProvider<PomodoroTodoStore>((ref) {
  final repository = ref.watch(studyProvider).repository;
  final todos = PomodoroTodoStore(
    database: repository is AppDatabase ? repository : null,
  );
  unawaited(todos.load());
  return todos;
});

int storyStarsForSession(StudySession session, StoryStageDefinition stage) {
  final combat = session.storyCombat;
  final fastCorrect = session.attempts
      .where(
        (attempt) =>
            attempt.correct &&
            attempt.elapsedMs != null &&
            attempt.elapsedMs! <= stage.responseTargetMs,
      )
      .length;
  return stage.starsFor(
    waveCleared: combat?.cleared ?? false,
    remainingLives: combat?.lives ?? 0,
    correct: session.correct,
    answered: session.attempts.length,
    fastCorrect: fastCorrect,
  );
}

class StudyController extends ChangeNotifier {
  final StudyRepository repository;
  final ContentBank bank;
  LearningPolicy policy;
  LevelProgressPolicy levelProgressPolicy = LevelProgressPolicy.initial;
  final Map<String, LevelProgressMilestone> levelMilestones = {};
  late final List<LevelObjective> _levelObjectives = bank.levelObjectives;
  final LevelProgressEvaluator _levelEvaluator = const LevelProgressEvaluator();
  late AdaptiveSelector selector = _createSelector();
  final ResponseClock clock;
  List<Attempt> history = [];
  StudySession? session;
  bool busy = false, paused = false;
  bool _answerInProgress = false;
  String? error;
  StudySession? _pending;
  Attempt? _pendingAttempt;
  Future<void> _scoreStartSave = Future<void>.value();
  List<ReviewFlag> flags = [];
  List<PersonalScoreRecord> personalScores = [];
  final Map<String, StoryStageProgress> storyProgress = {};
  StoryAttackEvent? storyAttackEvent;
  final List<StoryAttackEvent> storyAttackEvents = [];
  StoryAttackEvent? _pendingStoryAttackEvent;
  DateTime? _storyTickAt;
  bool _storyFinishQueued = false;
  bool storyPreparing = false;
  int preferredClinicalPriorityLevel = ClinicalPriority.basic.value;
  StudyController(
    this.repository,
    this.bank, {
    ResponseClock? clock,
    LearningPolicy? policy,
  }) : clock = clock ?? ResponseClock(),
       policy = policy ?? LearningPolicy.defaults;

  AdaptiveSelector _createSelector() => AdaptiveSelector(
    bank,
    policy: policy,
    excludedTemplateIds: () => hiddenQuestionIds,
  );

  Set<String> get hiddenQuestionIds {
    final pending = flags.where((flag) => flag.status == 'pending');
    final ids = <String>{};
    for (final flag in pending) {
      ids.add(flag.templateId ?? flag.taskId);
      for (final attempt in history) {
        if (attempt.question.id == flag.taskId) {
          ids.add(attempt.question.templateId);
        }
      }
    }
    return ids;
  }

  Future<void> _resolveCorrectedFlags(AppDatabase database) async {
    final templates = {
      for (final item in bank.clinicalTemplates) item['id']: item,
    };
    for (var i = 0; i < flags.length; i++) {
      final flag = flags[i];
      if (flag.status != 'pending') continue;
      if (flag.reason == 'UX / Otro') continue;
      final template = templates[flag.templateId ?? flag.taskId];
      if (template == null || template['status'] != 'personal_use') continue;
      final metadata = template['sourceMetadata'] as Map<String, dynamic>?;
      final revision = metadata?['correctionRevision'] as String?;
      if (revision != null && revision != flag.correctionRevision) {
        final resolved = flag.copy(status: 'resolved');
        await database.saveFlag(resolved);
        flags[i] = resolved;
      }
    }
  }

  Future<void> load() async {
    history = await repository.history();
    if (repository is AppDatabase) {
      final database = repository as AppDatabase;
      flags = await database.flags();
      if (bank.clinicalTemplates.isNotEmpty) {
        await _resolveCorrectedFlags(database);
      }
      personalScores = await database.personalScores();
      storyProgress
        ..clear()
        ..addEntries(
          (await database.storyProgress(
            StoryWorldCatalog.world1.id,
          )).map((item) => MapEntry(item.stageId, item)),
        );
      final savedPriority = await database.readConfig(
        'clinical_priority_level',
      );
      preferredClinicalPriorityLevel =
          int.tryParse(savedPriority ?? '')?.clamp(0, 2) ??
          ClinicalPriority.basic.value;
      final rawPolicy = await database.readConfig('learning_policy');
      if (rawPolicy != null) {
        try {
          policy = LearningPolicy.fromJson(jsonDecode(rawPolicy));
          selector = _createSelector();
        } catch (_) {
          // Una configuración local dañada no debe impedir abrir el progreso.
          // Se conserva la política por defecto y se podrá restablecer desde
          // Configuración.
        }
      }
      final rawLevelPolicy = await database.readConfig('level_progress_policy');
      if (rawLevelPolicy != null) {
        try {
          final savedPolicy = Map<String, dynamic>.from(
            jsonDecode(rawLevelPolicy) as Map,
          );
          levelProgressPolicy = LevelProgressPolicy.fromJson(savedPolicy);
          if (levelProgressPolicy.version != savedPolicy['version']) {
            await database.writeConfig(
              'level_progress_policy',
              jsonEncode(levelProgressPolicy.toJson()),
            );
          }
        } catch (_) {
          levelProgressPolicy = LevelProgressPolicy.initial;
        }
      }
      final rawMilestones = await database.readConfig(
        'level_progress_milestones',
      );
      if (rawMilestones != null) {
        try {
          final values = jsonDecode(rawMilestones) as Map<String, dynamic>;
          levelMilestones
            ..clear()
            ..addAll({
              for (final entry in values.entries)
                entry.key: LevelProgressMilestone.fromJson(
                  Map<String, dynamic>.from(entry.value as Map),
                ),
            });
        } catch (_) {
          levelMilestones.clear();
        }
      }
    }
    session = await repository.activeSession();
    if (session != null) {
      clock.reset();
      clock.interrupted = true;
      paused = true;
    }
    await _rebuildProgressMilestones();
  }

  /// Revisa las incidencias cuya pregunta quedó disponible al cargar su banco.
  Future<void> onClinicalBankLoaded() async {
    if (repository is AppDatabase) {
      await _resolveCorrectedFlags(repository as AppDatabase);
    }
    notifyListeners();
  }

  String get levelCatalogVersion =>
      '${bank.version}/${bank.referenceCatalog?.catalogVersion ?? 'none'}';

  Future<void> rememberClinicalPriority(int level) async {
    final bounded = level.clamp(0, 2);
    preferredClinicalPriorityLevel = bounded;
    if (repository is AppDatabase) {
      await (repository as AppDatabase).writeConfig(
        'clinical_priority_level',
        '$bounded',
      );
    }
    notifyListeners();
  }

  String _scopeKey({
    Set<String>? topics,
    Set<String>? conceptIds,
    int? clinicalPriorityLevel,
  }) {
    final sortedTopics = (topics ?? const <String>{}).toList()..sort();
    final sortedConcepts = (conceptIds ?? const <String>{}).toList()..sort();
    if (sortedTopics.isEmpty &&
        sortedConcepts.isEmpty &&
        clinicalPriorityLevel == null) {
      return 'all';
    }
    return jsonEncode({
      'topics': sortedTopics,
      'concepts': sortedConcepts,
      'clinicalPriorityLevel': clinicalPriorityLevel,
    });
  }

  LevelProgressSnapshot levelProgressSnapshot({
    Set<String>? topics,
    Set<String>? conceptIds,
    int? clinicalPriorityLevel,
  }) {
    final normalizedTopics = topics == null || topics.isEmpty ? null : topics;
    final normalizedConcepts = conceptIds == null || conceptIds.isEmpty
        ? null
        : conceptIds;
    final key = _scopeKey(
      topics: normalizedTopics,
      conceptIds: normalizedConcepts,
      clinicalPriorityLevel: clinicalPriorityLevel,
    );
    final excludedAttemptId =
        session?.phase == 'confidence' && session!.attempts.isNotEmpty
        ? session!.attempts.last.id
        : null;
    final evidence = excludedAttemptId == null
        ? history
        : history.where((attempt) => attempt.id != excludedAttemptId);
    return _levelEvaluator.evaluate(
      objectives: _levelObjectives.where(
        (objective) =>
            clinicalPriorityLevel == null ||
            objective.clinicalPriorityLevel <= clinicalPriorityLevel,
      ),
      history: evidence,
      policy: levelProgressPolicy,
      topics: normalizedTopics,
      conceptIds: normalizedConcepts,
      clinicalPriorityLevel: clinicalPriorityLevel,
      previouslyAchievedLevel: levelMilestones[key]?.highestLevel ?? 0,
    );
  }

  Future<bool> updateLevelProgressPolicy(LevelProgressPolicy next) async {
    if (busy) return false;
    try {
      if (repository is AppDatabase) {
        await (repository as AppDatabase).writeConfig(
          'level_progress_policy',
          jsonEncode(next.toJson()),
        );
      }
      levelProgressPolicy = next;
      notifyListeners();
      return true;
    } catch (_) {
      error = 'No pudimos guardar los criterios de progreso local.';
      notifyListeners();
      return false;
    }
  }

  Map<String, LevelProgressMilestone> _calculateMilestones(
    Iterable<Attempt> evidence, {
    StudySession? sessionScope,
  }) {
    final evidenceList = evidence.toList();
    final scopes =
        <String, ({Set<String>? topics, Set<String>? concepts, int? priority})>{
          'all': (topics: null, concepts: null, priority: null),
        };
    for (final priority in [0, 1, 2]) {
      scopes[_scopeKey(clinicalPriorityLevel: priority)] = (
        topics: null,
        concepts: null,
        priority: priority,
      );
    }
    final practicedTopics = evidenceList
        .where((attempt) => attempt.question.level > 0)
        .map((attempt) => attempt.question.topic)
        .toSet();
    for (final objective in _levelObjectives.where(
      (item) => practicedTopics.contains(item.topic),
    )) {
      scopes.putIfAbsent(
        _scopeKey(topics: {objective.topic}),
        () => (topics: {objective.topic}, concepts: null, priority: null),
      );
    }
    for (final milestone in levelMilestones.values) {
      final topics = milestone.topics.isEmpty ? null : milestone.topics.toSet();
      final concepts = milestone.conceptIds.isEmpty
          ? null
          : milestone.conceptIds.toSet();
      scopes[milestone.scopeKey] = (
        topics: topics,
        concepts: concepts,
        priority: milestone.clinicalPriorityLevel,
      );
    }
    if (sessionScope != null) {
      final topics = <String>{
        ...sessionScope.topics,
        if (sessionScope.topic != null) sessionScope.topic!,
      };
      final concepts = sessionScope.concepts.toSet();
      final priority = sessionScope.clinicalPriorityLevel;
      if (topics.isNotEmpty || concepts.isNotEmpty || priority != null) {
        scopes[_scopeKey(
          topics: topics,
          conceptIds: concepts,
          clinicalPriorityLevel: priority,
        )] = (
          topics: topics.isEmpty ? null : topics,
          concepts: concepts.isEmpty ? null : concepts,
          priority: priority,
        );
      }
    }
    final updated = Map<String, LevelProgressMilestone>.from(levelMilestones);
    for (final entry in scopes.entries) {
      final previous = updated[entry.key];
      final snapshot = _levelEvaluator.evaluate(
        objectives: _levelObjectives.where(
          (objective) =>
              entry.value.priority == null ||
              objective.clinicalPriorityLevel <= entry.value.priority!,
        ),
        history: evidenceList,
        policy: levelProgressPolicy,
        topics: entry.value.topics,
        conceptIds: entry.value.concepts,
        previouslyAchievedLevel: previous?.highestLevel ?? 0,
      );
      if (snapshot.highestAchievedLevel > (previous?.highestLevel ?? 0)) {
        final topicList = entry.value.topics?.toList() ?? const <String>[];
        final conceptList = entry.value.concepts?.toList() ?? const <String>[];
        updated[entry.key] = LevelProgressMilestone(
          scopeKey: entry.key,
          highestLevel: snapshot.highestAchievedLevel,
          achievedAt: DateTime.now(),
          policyVersion: levelProgressPolicy.version,
          catalogVersion: levelCatalogVersion,
          topics: topicList,
          conceptIds: conceptList,
          clinicalPriorityLevel: entry.value.priority,
        );
      }
    }
    return updated;
  }

  String _milestonesJson(Map<String, LevelProgressMilestone> milestones) =>
      jsonEncode({
        for (final entry in milestones.entries) entry.key: entry.value.toJson(),
      });

  Future<void> _rebuildProgressMilestones() async {
    final updated = _calculateMilestones(history);
    if (updated.length == levelMilestones.length &&
        updated.entries.every(
          (entry) =>
              levelMilestones[entry.key]?.highestLevel ==
              entry.value.highestLevel,
        )) {
      return;
    }
    if (repository is AppDatabase) {
      await (repository as AppDatabase).writeConfig(
        'level_progress_milestones',
        _milestonesJson(updated),
      );
    }
    levelMilestones
      ..clear()
      ..addAll(updated);
  }

  Future<bool> updatePolicy(LearningPolicy next) async {
    if (busy) return false;
    try {
      if (repository is AppDatabase) {
        await (repository as AppDatabase).writeConfig(
          'learning_policy',
          jsonEncode(next.toJson()),
        );
      }
      policy = next;
      selector = _createSelector();
      notifyListeners();
      return true;
    } catch (e) {
      error = 'No pudimos guardar la configuración local.';
      notifyListeners();
      return false;
    }
  }

  bool get canAnswer =>
      session != null &&
      !session!.preparing &&
      !session!.answered &&
      !session!.finished &&
      !session!.completed &&
      session!.phase == 'practice' &&
      !busy &&
      !_answerInProgress &&
      !paused &&
      !storyPreparing &&
      error == null &&
      clock.started;
  bool get hasPendingSave => _pending != null;
  Future<bool> saveSelectedOptions(Set<String> values) async {
    final current = session;
    if (current == null ||
        current.moduleId != 'pharmacology' ||
        current.question.presentationKind != 'multi_select' ||
        current.answered ||
        busy ||
        values.any((value) => !current.question.options.contains(value))) {
      return false;
    }
    final next = values.toList()..sort();
    return _commit(current.copy(selectedOptions: next));
  }

  void completeStoryAttack(String attemptId) {
    if (storyAttackEvents.isEmpty ||
        storyAttackEvents.first.attemptId != attemptId) {
      return;
    }
    storyAttackEvents.removeAt(0);
    notifyListeners();
  }

  int get deadlineMs =>
      (policy.targetMsFor(session!.question.level) * session!.zombieFactor)
          .round();
  double get danger =>
      session == null ? 0 : (clock.activeMs / deadlineMs).clamp(0, 1);
  Future<bool> _commit(
    StudySession candidate, {
    Attempt? attempt,
    StoryStageProgress? storyProgressUpdate,
    bool timerCheckpoint = false,
  }) async {
    busy = true;
    error = null;
    notifyListeners();
    try {
      final nextMilestones = attempt != null && candidate.phase != 'confidence'
          ? _calculateMilestones([
              ...history.where((item) => item.id != attempt.id),
              attempt,
            ], sessionScope: candidate)
          : null;
      await repository.save(
        candidate,
        attempt: attempt,
        levelMilestonesPayload: nextMilestones == null
            ? null
            : _milestonesJson(nextMilestones),
        storyProgressPayload: storyProgressUpdate == null
            ? null
            : jsonEncode(storyProgressUpdate.toJson()),
      );
      session = candidate;
      if (attempt != null && !history.any((a) => a.id == attempt.id)) {
        history.add(attempt);
      }
      if (attempt != null &&
          attempt.correct &&
          candidate.purpose == 'story' &&
          _pendingStoryAttackEvent?.attemptId == attempt.id) {
        storyAttackEvent = _pendingStoryAttackEvent;
        if (!storyAttackEvents.any(
          (event) => event.attemptId == _pendingStoryAttackEvent!.attemptId,
        )) {
          storyAttackEvents.add(_pendingStoryAttackEvent!);
        }
        _pendingStoryAttackEvent = null;
      }
      if (nextMilestones != null) {
        levelMilestones
          ..clear()
          ..addAll(nextMilestones);
      }
      if (storyProgressUpdate != null) {
        storyProgress[storyProgressUpdate.stageId] = storyProgressUpdate;
      }
      _pending = null;
      _pendingAttempt = null;
      return true;
    } catch (e) {
      error =
          'No pudimos guardar. Tu respuesta está retenida en esta pantalla. Reintenta antes de salir.';
      _pending = candidate;
      _pendingAttempt = attempt;
      return false;
    } finally {
      if (timerCheckpoint) _checkpointRemainingMs = null;
      busy = false;
      notifyListeners();
    }
  }

  Future<bool> retry() async {
    if (_pending == null || busy) return false;
    final candidate = _pending!;
    final previous = session?.question.id;
    final ok = await _commit(candidate, attempt: _pendingAttempt);
    if (ok && candidate.question.id != previous) {
      clock.reset();
      notifyListeners();
    }
    if (ok && candidate.purpose == 'story' && candidate.answered) {
      await advance();
    }
    return ok;
  }

  Future<bool> start({
    String mode = 'quick',
    String? topic,
    int? level,
    bool prepare = false,
    String sessionOrigin = 'adaptive',
    String purpose = 'practice',
    Set<String>? topics,
    Set<String>? concepts,
    String? performanceFilter,
    int? clinicalPriorityLevel,
    StoryCombatState? storyCombat,
    String? storyWorldId,
    String? storyStageId,
    String? storyConfigurationVersion,
    String moduleId = 'laboratory',
    int? sessionLimit,
    int? practiceDurationMs,
  }) async {
    if (busy || error != null) return false;
    // Only one live session: the UI offers continuing or finishing it first.
    if (session != null && !session!.completed) return false;
    final selectedPriority =
        clinicalPriorityLevel ?? preferredClinicalPriorityLevel;
    try {
      final moduleHistory = history
          .where((attempt) => attempt.question.moduleId == moduleId)
          .toList();
      final clinicalPoolSize = moduleId == 'clinical'
          ? selector
                .candidates(
                  moduleHistory,
                  topic: topic,
                  topics: topics,
                  concepts: concepts,
                  level: level,
                  performanceFilter: performanceFilter,
                  moduleId: moduleId,
                )
                .length
          : 0;
      if (moduleId == 'clinical' && clinicalPoolSize == 0) {
        throw StateError('No hay preguntas verificadas para esta selección.');
      }
      final effectiveLimit = moduleId == 'clinical'
          ? (sessionLimit ?? 10).clamp(1, clinicalPoolSize).toInt()
          : moduleId == 'pharmacology'
          ? 20
          : mode == 'study'
          ? 30
          : mode == 'zombie'
          ? 20
          : 10;
      final question = selector.next(
        moduleHistory,
        topic: topic,
        topics: topics,
        concepts: concepts,
        level: level,
        zombie: mode == 'zombie',
        performanceFilter: performanceFilter,
        clinicalPriorityLevel: selectedPriority,
        moduleId: moduleId,
      );
      final candidate = StudySession(
        id: newId(),
        mode: mode,
        moduleId: moduleId,
        topic: topic,
        topics: topics?.toList() ?? const [],
        concepts: concepts?.toList() ?? const [],
        performanceFilter: performanceFilter,
        level: level,
        limit: effectiveLimit,
        remainingPracticeMs: practiceDurationMs,
        question: question,
        selectionReason: selector.reasonForQuestion(moduleHistory, question),
        clinicalPriorityLevel: selectedPriority,
        phase: prepare ? 'preparation' : 'practice',
        sessionOrigin: mode == 'manual' ? 'manual' : sessionOrigin,
        purpose: mode == 'manual' ? 'manual_review' : purpose,
        policyVersion: policy.version,
        scorePolicyVersion:
            moduleId == 'laboratory' &&
                SessionScoring.eligible(
                  level: level,
                  mode: mode,
                  purpose: purpose,
                )
            ? '2026-09-22.score-v1'
            : null,
        storyWorldId: storyWorldId,
        storyStageId: storyStageId,
        storyConfigurationVersion: storyConfigurationVersion,
        storyCombat: storyCombat,
      );
      clock.reset();
      paused = false;
      storyPreparing = purpose == 'story';
      _storyTickAt = null;
      return await _commit(candidate);
    } catch (e) {
      error = e is StateError
          ? e.message.toString()
          : 'No se pudo iniciar la sesión.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> startStoryStage(StoryStageDefinition stage) => start(
    mode: 'zombie',
    level: 1,
    concepts: stage.concepts.toSet(),
    sessionOrigin: 'story',
    purpose: 'story',
    storyWorldId: StoryWorldCatalog.world1.id,
    storyStageId: stage.id,
    storyConfigurationVersion: StoryWorldCatalog.world1.configurationVersion,
    storyCombat: StoryCombatState.start(stage),
  );

  Future<bool> tryStartStoryStage(StoryStageDefinition stage) {
    final world = StoryWorldCatalog.world1;
    if (!stage.playable) {
      return Future.value(false);
    }
    if (stage.number > 1) {
      final previous = world.stages[stage.number - 2];
      if ((storyProgress[previous.id]?.bestStars ?? 0) < 1) {
        return Future.value(false);
      }
    }
    return startStoryStage(stage);
  }

  Future<bool> beginPrepared() async {
    final s = session;
    if (s == null || !s.preparing || busy || error != null) return false;
    clock.reset();
    paused = false;
    return _commit(s.copy(phase: 'practice'));
  }

  Future<bool> startReview(
    List<Attempt> failed, {
    int? clinicalPriorityLevel,
  }) async {
    if (busy || error != null || failed.isEmpty) return false;
    final hidden = hiddenQuestionIds;
    final available = failed
        .where((attempt) => !hidden.contains(attempt.question.templateId))
        .toList();
    if (available.isEmpty) return false;
    final first = available.first;
    try {
      final question = selector.fromTemplateId(
        first.question.templateId,
        levelOverride: first.question.level,
      );
      final queue = available
          .skip(1)
          .map((a) => a.question.templateId)
          .toList();
      final originQueue = available.skip(1).map((a) => a.id).toList();
      final candidate = StudySession(
        id: newId(),
        mode: 'review',
        moduleId: first.question.moduleId,
        sessionOrigin: 'manual',
        topic: first.question.topic,
        level: first.question.level,
        limit: available.length,
        question: question,
        originSessionId: first.sessionId,
        reviewQueue: queue,
        reviewOriginQueue: originQueue,
        currentOriginAttemptId: first.id,
        purpose: 'error_review',
        policyVersion: policy.version,
        scorePolicyVersion: null,
        clinicalPriorityLevel: clinicalPriorityLevel,
      );
      clock.reset();
      paused = false;
      storyPreparing = false;
      return await _commit(candidate);
    } catch (e) {
      error = 'No se pudo preparar el repaso.';
      notifyListeners();
      return false;
    }
  }

  void clearSelectionError() {
    if (_pending == null) {
      error = null;
      notifyListeners();
    }
  }

  void questionVisible() {
    if (!paused &&
        !storyPreparing &&
        !busy &&
        error == null &&
        session != null &&
        !session!.completed &&
        !session!.preparing &&
        !session!.answered) {
      final clockWasStarted = clock.started;
      clock.visible();
      if (session!.remainingPracticeMs != null) _practiceTimer.start();
      if (session!.purpose == 'story' && _storyTickAt == null) {
        _storyTickAt = DateTime.now().toUtc();
      }
      if (session!.scorePolicyVersion != null &&
          SessionScoring.eligible(
            level: session!.level,
            mode: session!.mode,
            purpose: session!.purpose,
          ) &&
          session!.scoreQuestionId != session!.question.id) {
        session = session!.copy(
          scoreQuestionId: session!.question.id,
          scoreQuestionStartedAt: DateTime.now().toUtc(),
        );
        _scoreStartSave = repository.save(session!).catchError((_) {});
      }
      // Answer buttons depend on clock.started. Notify once after the
      // question becomes visible so they are enabled without a screen tick.
      if (!clockWasStarted && clock.started) notifyListeners();
    }
  }

  final _practiceTimer = Stopwatch();
  int? _checkpointRemainingMs;
  bool get isTimerCheckpoint => _checkpointRemainingMs != null;

  int? get practiceRemainingMs {
    if (_checkpointRemainingMs case final remaining?) return remaining;
    final stored = session?.remainingPracticeMs;
    return stored == null
        ? null
        : (stored - _practiceTimer.elapsedMilliseconds)
              .clamp(0, stored)
              .toInt();
  }

  StudySession _stopPracticeTimer(StudySession active) {
    final remaining = practiceRemainingMs;
    _practiceTimer
      ..stop()
      ..reset();
    return remaining == null
        ? active
        : active.copy(remainingPracticeMs: remaining);
  }

  void pause() {
    if (session?.purpose == 'story') tickStory();
    clock.pause();
    paused = true;
    _storyTickAt = null;
    notifyListeners();
    final active = session;
    if (active?.remainingPracticeMs != null &&
        !busy &&
        !active!.completed &&
        error == null) {
      unawaited(_commit(_stopPracticeTimer(active)));
    }
    if (active?.purpose == 'story' && !busy) {
      repository.save(active!).catchError((_) {});
    }
  }

  void resume() {
    paused = false;
    if (session?.purpose == 'story' && session?.completed == false) {
      storyPreparing = true;
      clock.stop();
      _storyTickAt = null;
    } else if (session?.answered == false) {
      clock.resume();
    }
    notifyListeners();
  }

  void completeStoryPreparation() {
    if (!storyPreparing || paused || busy || error != null) return;
    storyPreparing = false;
    _storyTickAt = null;
    if (session?.answered == false) clock.resume();
    notifyListeners();
  }

  void tickStory() {
    final current = session;
    if (current == null || current.purpose != 'story') return;
    final now = DateTime.now().toUtc();
    final previous = _storyTickAt;
    _storyTickAt = now;
    if (previous == null ||
        paused ||
        storyPreparing ||
        busy ||
        _answerInProgress ||
        current.answered) {
      return;
    }
    final elapsed = now.difference(previous).inMilliseconds.clamp(0, 500);
    if (elapsed == 0 || current.storyCombat == null) return;
    final combat = current.storyCombat!.tick(elapsed);
    if (identical(combat, current.storyCombat)) return;
    session = current.copy(storyCombat: combat, lives: combat.lives);
    notifyListeners();
    if (combat.defeated && !_storyFinishQueued) {
      _storyFinishQueued = true;
      Future<void>.microtask(() {
        _storyFinishQueued = false;
        if (session?.purpose == 'story' && session?.completed == false) {
          finish();
        }
      });
    }
  }

  Future<void> answer(
    String? selected, {
    bool timedOut = false,
    bool noRecall = false,
  }) async {
    await _submitAnswer(
      selected,
      selectedOptions: selected == null ? const {} : {selected},
      timedOut: timedOut,
      noRecall: noRecall,
    );
  }

  Future<void> answerMultiple(Set<String> selectedOptions) async {
    final s = session;
    if (s == null ||
        s.question.presentationKind != 'multi_select' ||
        selectedOptions.isEmpty) {
      return;
    }
    await _submitAnswer(
      selectedOptions.join(' | '),
      selectedOptions: selectedOptions,
      timedOut: false,
      noRecall: false,
    );
  }

  Future<void> _submitAnswer(
    String? selected, {
    required Set<String> selectedOptions,
    bool timedOut = false,
    bool noRecall = false,
  }) async {
    if (!canAnswer) return;
    final s = session!;
    if (!timedOut &&
        !noRecall &&
        s.question.presentationKind != 'range' &&
        s.question.presentationKind != 'dose_input' &&
        (s.question.presentationKind == 'multi_select'
            ? selectedOptions.isEmpty ||
                  selectedOptions.any(
                    (value) => !s.question.options.contains(value),
                  )
            : !s.question.options.contains(selected))) {
      return;
    }
    if (!timedOut &&
        !noRecall &&
        s.question.presentationKind == 'dose_input' &&
        (selected == null ||
            selected.split('|').length != s.question.numericAnswer.length ||
            !_rangeMatches(selected, s.question.answer))) {
      return;
    }
    if (s.purpose != 'story' &&
        s.mode == 'zombie' &&
        clock.activeMs >= deadlineMs) {
      timedOut = true;
      selected = null;
    }
    if (practiceRemainingMs == 0) {
      await finish();
      return;
    }
    final capturedAtUtc = DateTime.now().toUtc();
    final capturedElapsedMs = clock.measuredMs;
    clock.stop();
    _answerInProgress = true;
    try {
      await _recordAnswer(
        _stopPracticeTimer(s),
        selected,
        timedOut: timedOut,
        noRecall: noRecall,
        capturedAtUtc: capturedAtUtc,
        capturedElapsedMs: capturedElapsedMs,
        selectedOptions: selectedOptions,
      );
    } finally {
      _answerInProgress = false;
      notifyListeners();
    }
  }

  Future<void> _recordAnswer(
    StudySession s,
    String? selected, {
    required bool timedOut,
    required bool noRecall,
    required DateTime capturedAtUtc,
    required int? capturedElapsedMs,
    required Set<String> selectedOptions,
  }) async {
    await _scoreStartSave;
    clock.stop();
    final conceptHistory = history
        .where((a) => a.question.conceptId == s.question.conceptId)
        .toList();
    var partialCredit = 0.0;
    var correct = false;
    if (!timedOut && !noRecall) {
      if (s.question.presentationKind == 'multi_select') {
        final expected = s.question.correctAnswers.toSet();
        final chosen = selectedOptions;
        final hasWrong = chosen.any((value) => !expected.contains(value));
        partialCredit = hasWrong || expected.isEmpty
            ? 0
            : chosen.intersection(expected).length / expected.length;
        correct = partialCredit == 1.0;
      } else {
        correct =
            s.question.presentationKind == 'range' ||
                s.question.presentationKind == 'dose_input'
            ? _rangeMatches(selected, s.question.answer)
            : selected == s.question.answer;
        partialCredit = correct ? 1 : 0;
      }
    }
    final prior = history
        .where(
          (a) =>
              a.question.conceptId == s.question.conceptId &&
              a.question.skillId == s.question.skillId,
        )
        .toList();
    final priorStep = prior.isEmpty ? 0 : prior.last.spacingStep;
    final spacingStep = correct ? min(4, priorStep + 1) : 0;
    final recent = conceptHistory.reversed
        .take(max(0, policy.recentWindow - 1))
        .toList();
    final after =
        (recent.where((a) => a.correct).length + (correct ? 1 : 0)) /
        (recent.length + 1);
    final reason = timedOut
        ? 'timeout'
        : noRecall
        ? 'no_recall'
        : s.question.presentationKind == 'multi_select' &&
              partialCredit > 0 &&
              !correct
        ? 'partial'
        : 'answer';
    final elapsedMs = capturedElapsedMs;
    final scoreEnabled =
        s.scorePolicyVersion != null &&
        SessionScoring.eligible(
          level: s.level,
          mode: s.mode,
          purpose: s.purpose,
        );
    final score = scoreEnabled
        ? SessionScoring.calculate(
            correct: correct,
            elapsedMs: s.scoreQuestionStartedAt == null
                ? (elapsedMs ?? 0)
                : capturedAtUtc
                      .difference(s.scoreQuestionStartedAt!)
                      .inMilliseconds,
            previousStreak: s.currentScoreStreak,
          )
        : null;
    final attempt = Attempt(
      id: '${s.id}/${s.question.id}',
      sessionId: s.id,
      mode: s.mode,
      sessionOrigin: s.sessionOrigin,
      question: s.question,
      selected: selected,
      elapsedMs: elapsedMs,
      timedOut: timedOut,
      at: DateTime.now(),
      masteryBefore: mastery(conceptHistory, policy: policy),
      masteryAfter: after,
      reason: reason,
      errorTag: errorFootprintFor(
        s.question,
        reason: reason,
        correct: correct,
        timedOut: timedOut,
        selected: selected,
        elapsedMs: elapsedMs,
        policy: policy,
      ),
      originAttemptId: s.currentOriginAttemptId,
      policyVersion: policy.version,
      evaluatedCorrect: correct,
      spacingStep: spacingStep,
      scoreTenths: score?.tenths,
      scorePoints: score?.points ?? 0,
      scoreMultiplier: score?.streakMultiplier ?? 1,
      scoreStreak: score?.streak ?? 0,
      dueAt: DateTime.now().add(
        Duration(days: policy.spacingDaysFor(spacingStep)),
      ),
      partialCredit: partialCredit,
      selectedOptions: selectedOptions.toList()..sort(),
    );
    var factor = s.zombieFactor;
    if (s.mode == 'zombie') {
      if (correct && (s.correct + 1) % 5 == 0) factor = max(1, factor * .9);
      if (!correct) factor = min(2, factor * 1.1);
    }
    final storyCombat = s.purpose == 'story'
        ? s.storyCombat?.answer(correct: correct)
        : null;
    final target = correct ? s.storyCombat?.nearestTarget : null;
    _pendingStoryAttackEvent = target == null
        ? null
        : StoryAttackEvent(
            attemptId: attempt.id,
            targetZombieId: target.id,
            targetProgress: target.progress,
          );
    final committed = await _commit(
      s.copy(
        attempts: [...s.attempts, attempt],
        selectedOptions: const [],
        lives:
            storyCombat?.lives ??
            (s.mode == 'zombie' && !correct ? s.lives - 1 : s.lives),
        storyCombat: storyCombat,
        zombieFactor: factor,
        phase:
            (s.moduleId == 'laboratory' &&
                s.purpose != 'story' &&
                s.attempts.length + 1 >= s.limit &&
                !noRecall &&
                !timedOut)
            ? 'confidence'
            : s.phase,
        resetScoreQuestion: true,
      ),
      attempt: attempt,
    );
    if (committed && s.purpose == 'story') await advance();
  }

  bool _rangeMatches(String? selected, String answer) {
    if (selected == null) return false;
    Set<double> parseNumberCandidates(String value) {
      var text = value.trim().replaceAll(' ', '');
      if (text.contains(',') && text.contains('.')) {
        text = text.replaceAll('.', '').replaceFirst(',', '.');
        return {double.parse(text)};
      }
      text = text.replaceAll(',', '.');
      final candidates = <double>{};
      final decimalValue = double.tryParse(text);
      if (decimalValue != null) candidates.add(decimalValue);
      if (RegExp(r'^-?\d{1,3}(\.\d{3})+$').hasMatch(text)) {
        candidates.add(double.parse(text.replaceAll('.', '')));
      }
      if (candidates.isEmpty) throw const FormatException('Número inválido');
      return candidates;
    }

    List<Set<double>> parseEntered(String value) => value
        .split('|')
        .where((x) => x.trim().isNotEmpty)
        .map(parseNumberCandidates)
        .toList();
    try {
      final got = parseEntered(selected);
      final expected = answer.split('|').where((x) => x.trim().isNotEmpty).map((
        value,
      ) {
        final numeric = value.trim().replaceFirst(
          RegExp(r'^(<=|>=|<|>|≤|≥)'),
          '',
        );
        return double.parse(numeric);
      }).toList();
      return got.length == expected.length &&
          List.generate(got.length, (i) {
            final tolerance = max(expected[i].abs() * 1e-9, 1e-9);
            return got[i].any(
              (candidate) => (candidate - expected[i]).abs() <= tolerance,
            );
          }).every((matches) => matches);
    } catch (_) {
      return false;
    }
  }

  Future<bool> recordConfidence(String value) async {
    final s = session;
    if (s == null || s.phase != 'confidence' || s.attempts.isEmpty || busy) {
      return false;
    }
    final updated = s.attempts.last.copy(confidence: value);
    final candidate = s.copy(
      attempts: [...s.attempts.take(s.attempts.length - 1), updated],
      phase: 'practice',
    );
    final ok = await _commit(candidate);
    if (ok) {
      final index = history.indexWhere((a) => a.id == updated.id);
      if (index >= 0) history[index] = updated;
      if (repository is AppDatabase) {
        await (repository as AppDatabase).updateAttempt(updated);
      }
      await _rebuildProgressMilestones();
    }
    if (ok && candidate.finished) {
      await finish();
    }
    return ok;
  }

  Future<void> addReviewFlag({
    required Question question,
    required String reason,
    String? note,
  }) async {
    final s = session;
    final last = s?.attempts.isNotEmpty == true ? s!.attempts.last : null;
    final sameQuestion = last?.question.id == question.id;
    final flag = ReviewFlag(
      id: newId(),
      taskId: question.sourceMetadata?['internalId'] as String? ?? question.id,
      conceptId: question.conceptId,
      skillId: question.skillId,
      prompt: question.prompt,
      options: question.options.join(' | '),
      consideredAnswer: question.answer,
      // A flag may be opened while the automatic feedback transition is
      // completing. Never attach the previous question's answer to the
      // current question's snapshot.
      userAnswer: sameQuestion ? last?.selected : null,
      note: note,
      templateId: question.templateId,
      correctionRevision:
          question.sourceMetadata?['correctionRevision'] as String?,
      level: question.level,
      elapsedMs: sameQuestion ? last?.elapsedMs : null,
      at: DateTime.now(),
      reason: reason,
      contentVersion: question.version,
    );
    if (repository is AppDatabase) {
      await (repository as AppDatabase).saveFlag(flag);
    }
    flags = [...flags, flag];
    notifyListeners();
  }

  Future<void> updateReviewFlagStatus(ReviewFlag flag, String status) async {
    final updated = flag.copy(status: status);
    final index = flags.indexWhere((item) => item.id == flag.id);
    if (index < 0) return;
    if (repository is AppDatabase) {
      await (repository as AppDatabase).saveFlag(updated);
    }
    flags = [...flags]..[index] = updated;
    notifyListeners();
  }

  Future<bool> advance() async {
    if (session == null || !session!.answered || busy || error != null) {
      return false;
    }
    if (session!.finished) return finish();
    final s = session!;
    try {
      Question question;
      List<String> queue = s.reviewQueue;
      List<String> originQueue = s.reviewOriginQueue;
      String? currentOrigin;
      if (s.mode == 'review') {
        final hidden = hiddenQuestionIds;
        while (queue.isNotEmpty && hidden.contains(queue.first)) {
          queue = queue.skip(1).toList();
          if (originQueue.isNotEmpty) {
            originQueue = originQueue.skip(1).toList();
          }
        }
        if (queue.isEmpty) return await finish();
        question = selector.fromTemplateId(queue.first, levelOverride: s.level);
        queue = queue.skip(1).toList();
        currentOrigin = originQueue.isEmpty ? null : originQueue.first;
        if (originQueue.isNotEmpty) originQueue = originQueue.skip(1).toList();
      } else {
        Set<String>? nextConcepts = s.concepts.isEmpty
            ? null
            : s.concepts.toSet();
        if (s.purpose == 'story' &&
            {
              StoryWorldCatalog.world1.configurationVersion,
              StoryWorldCatalog.legacyWorld1MvpVersion,
            }.contains(s.storyConfigurationVersion)) {
          final stage = StoryWorldCatalog.world1.stages.firstWhere(
            (item) => item.id == s.storyStageId,
          );
          nextConcepts =
              stage.nextOpeningConcepts(
                s.attempts.map((attempt) => attempt.question.conceptId),
              ) ??
              nextConcepts;
        }
        final moduleHistory = history
            .where((attempt) => attempt.question.moduleId == s.moduleId)
            .toList();
        if (s.moduleId == 'clinical') {
          final asked = s.attempts
              .map((attempt) => attempt.question.templateId)
              .toSet();
          final remaining = selector
              .candidates(
                moduleHistory,
                topic: s.topic,
                topics: s.topics.isEmpty ? null : s.topics.toSet(),
                concepts: nextConcepts,
                performanceFilter: s.performanceFilter,
                level: s.level,
                moduleId: s.moduleId,
              )
              .where((template) => !asked.contains(template['id']));
          if (remaining.isEmpty) return await finish();
        }
        question = selector.next(
          moduleHistory,
          topic: s.topic,
          topics: s.topics.isEmpty ? null : s.topics.toSet(),
          concepts: nextConcepts,
          performanceFilter: s.performanceFilter,
          level: s.level,
          zombie: s.mode == 'zombie',
          sessionHistory: s.attempts,
          clinicalPriorityLevel: s.clinicalPriorityLevel,
          moduleId: s.moduleId,
        );
      }
      final scopedHistory = history
          .where((attempt) => attempt.question.moduleId == s.moduleId)
          .toList();
      final selectionReason = selector.reasonForQuestion(
        scopedHistory,
        question,
      );
      final ok = await _commit(
        s.copy(
          question: question,
          selectedOptions: const [],
          selectionReason: selectionReason,
          reviewQueue: queue,
          reviewOriginQueue: originQueue,
          currentOriginAttemptId: currentOrigin,
        ),
      );
      if (ok) {
        clock.reset();
        notifyListeners();
      }
      return ok;
    } catch (e) {
      // Do not leave an answered screen looking inert after a selector or
      // catalog error. The session remains intact and the user can return
      // safely instead of losing the saved attempts.
      error = e is StateError
          ? e.message.toString()
          : 'No se pudo cargar la siguiente tarea.';
      notifyListeners();
      return false;
    }
  }

  /// Closes the session. A story battle only closes once won or lost, unless
  /// [abandon] is set: then it closes unfinished and awards no stars.
  Future<bool> finish({bool abandon = false}) async {
    if (session == null || busy || error != null) return false;
    if (session!.completed) return true;
    final abandoned = session!.purpose == 'story' && !session!.finished;
    if (abandoned && !abandon) return false;
    clock.stop();
    final ending = _stopPracticeTimer(session!);
    final complete = ending.finished;
    final completedAt = DateTime.now().toUtc();
    StoryStageProgress? storyProgressUpdate;
    if (session!.purpose == 'story' && session!.storyWorldId != null) {
      final stage = StoryWorldCatalog.world1.stages.firstWhere(
        (item) => item.id == session!.storyStageId,
      );
      final storyStars = storyStarsForSession(session!, stage);
      final previous = storyProgress[stage.id];
      if (storyStars > 0) {
        storyProgressUpdate =
            (previous ??
                    StoryStageProgress(
                      worldId: StoryWorldCatalog.world1.id,
                      stageId: stage.id,
                      bestStars: 0,
                    ))
                .merge(storyStars, completedAt);
      }
    }
    final ok = await _commit(
      ending.copy(
        completed: true,
        completedAt: completedAt,
        completionReason: abandoned
            ? 'story_abandoned'
            : session!.purpose == 'story'
            ? (session!.storyCombat?.cleared == true
                  ? 'story_cleared'
                  : 'story_defeated')
            : complete
            ? 'natural'
            : 'manual',
      ),
      storyProgressUpdate: storyProgressUpdate,
    );
    if (ok && repository is AppDatabase) {
      personalScores = await (repository as AppDatabase).personalScores();
      notifyListeners();
    }
    return ok;
  }

  void checkTimeout() {
    final active = session;
    if (active?.remainingPracticeMs != null &&
        !active!.completed &&
        !busy &&
        !_answerInProgress &&
        error == null &&
        !active.answered) {
      if (practiceRemainingMs == 0) {
        unawaited(finish());
        return;
      }
      if (!paused && _practiceTimer.elapsedMilliseconds >= 5000) {
        final checkpoint = _stopPracticeTimer(active);
        _checkpointRemainingMs = checkpoint.remainingPracticeMs;
        unawaited(_commit(checkpoint, timerCheckpoint: true));
        return;
      }
    }
    if (canAnswer &&
        session!.purpose != 'story' &&
        session!.mode == 'zombie' &&
        clock.activeMs >= deadlineMs) {
      answer(null, timedOut: true);
    }
  }
}
