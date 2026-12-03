import 'dart:math' as math;

import 'models.dart';
import 'clinical_priority.dart';

/// A learning objective that belongs to a level in the current content
/// catalog. The context key prevents evidence from incompatible populations,
/// specimens, or reference definitions from being combined.
class LevelObjective {
  final int level;
  final String topic;
  final String conceptId;
  final String skillId;
  final String contextKey;
  final bool essential;
  final bool available;
  final int clinicalPriorityLevel;

  const LevelObjective({
    required this.level,
    required this.topic,
    required this.conceptId,
    required this.skillId,
    this.contextKey = '',
    this.essential = false,
    this.available = true,
    this.clinicalPriorityLevel = 0,
  });

  String get key => '$level|$conceptId|$skillId|$contextKey';
}

/// Criteria are supplied by an explicitly chosen policy. The initial values
/// are configurable product defaults, not universal learning standards.
class LevelProgressCriteria {
  final int recentWindow;
  final double targetAccuracy;
  final double targetWithinTimeRate;
  final int minimumAttempts;
  final int minimumVariants;
  final int minimumSeparatedSessions;
  final Duration minimumSessionGap;
  final Map<String, int> targetMsByTaskType;
  final double requiredCoverage;
  final double laggingQuantile;
  final int reconsolidationErrors;
  final int reconsolidationWindow;

  const LevelProgressCriteria({
    required this.recentWindow,
    required this.targetAccuracy,
    required this.targetWithinTimeRate,
    required this.minimumAttempts,
    required this.minimumVariants,
    required this.minimumSeparatedSessions,
    required this.minimumSessionGap,
    required this.targetMsByTaskType,
    required this.requiredCoverage,
    required this.laggingQuantile,
    required this.reconsolidationErrors,
    required this.reconsolidationWindow,
  }) : assert(recentWindow > 0),
       assert(targetAccuracy > 0 && targetAccuracy <= 1),
       assert(targetWithinTimeRate > 0 && targetWithinTimeRate <= 1),
       assert(minimumAttempts > 0),
       assert(minimumVariants > 0),
       assert(minimumSeparatedSessions > 0),
       assert(requiredCoverage > 0 && requiredCoverage <= 1),
       assert(laggingQuantile >= 0 && laggingQuantile <= 1),
       assert(reconsolidationErrors > 0),
       assert(reconsolidationWindow > 0);
}

class LevelProgressPolicy {
  static const _previousVersion = '2026-09-23.level-order-1';

  final String version;
  final Map<int, LevelProgressCriteria> byLevel;

  const LevelProgressPolicy({required this.version, required this.byLevel});

  static const _initialTaskTargets = <String, int>{
    'normal_range_recall|number': 5000,
    'normal_range_recall|range': 8000,
    'classification|number': 2500,
    'criticality|number': 2500,
    'boundary_discrimination|number': 4000,
    'context_interpretation|number': 6000,
    'relation|pattern': 8000,
    'report_reading|pattern': 10000,
    'integration|pattern': 12000,
  };

  static const _initialCriteria = LevelProgressCriteria(
    recentWindow: 10,
    targetAccuracy: .90,
    targetWithinTimeRate: .80,
    minimumAttempts: 6,
    minimumVariants: 3,
    minimumSeparatedSessions: 2,
    minimumSessionGap: Duration(hours: 24),
    targetMsByTaskType: _initialTaskTargets,
    requiredCoverage: .80,
    laggingQuantile: .25,
    reconsolidationErrors: 2,
    reconsolidationWindow: 5,
  );

  /// Agreed first-pass thresholds for N1–N6. They remain versioned and
  /// serializable so later calibration does not require code-wide constants.
  static final initial = LevelProgressPolicy(
    version: '2026-10-04.level-precision-window-10',
    byLevel: {for (var level = 1; level <= 6; level++) level: _initialCriteria},
  );

  Map<String, dynamic> toJson() => {
    'version': version,
    'byLevel': {
      for (final entry in byLevel.entries)
        entry.key.toString(): {
          'recentWindow': entry.value.recentWindow,
          'targetAccuracy': entry.value.targetAccuracy,
          'targetWithinTimeRate': entry.value.targetWithinTimeRate,
          'minimumAttempts': entry.value.minimumAttempts,
          'minimumVariants': entry.value.minimumVariants,
          'minimumSeparatedSessions': entry.value.minimumSeparatedSessions,
          'minimumSessionGapMs': entry.value.minimumSessionGap.inMilliseconds,
          'targetMsByTaskType': entry.value.targetMsByTaskType,
          'requiredCoverage': entry.value.requiredCoverage,
          'laggingQuantile': entry.value.laggingQuantile,
          'reconsolidationErrors': entry.value.reconsolidationErrors,
          'reconsolidationWindow': entry.value.reconsolidationWindow,
        },
    },
  };

  factory LevelProgressPolicy.fromJson(Map<String, dynamic> json) {
    final rawLevels = json['byLevel'];
    if (rawLevels is! Map) return initial;
    final storedVersion = json['version'] as String? ?? initial.version;
    final migrateRecentWindow = storedVersion == _previousVersion;
    final levels = <int, LevelProgressCriteria>{...initial.byLevel};
    for (final entry in rawLevels.entries) {
      final level = int.tryParse(entry.key.toString());
      if (level == null || level < 1 || level > 6 || entry.value is! Map) {
        continue;
      }
      final raw = Map<String, dynamic>.from(entry.value as Map);
      final fallback = initial.byLevel[level]!;
      final targets = <String, int>{...fallback.targetMsByTaskType};
      final rawTargets = raw['targetMsByTaskType'];
      if (rawTargets is Map) {
        for (final target in rawTargets.entries) {
          final milliseconds = (target.value as num?)?.toInt();
          if (milliseconds != null && milliseconds > 0) {
            targets[target.key.toString()] = milliseconds;
          }
        }
      }
      int integer(String key, int defaultValue) =>
          (raw[key] as num?)?.toInt() ?? defaultValue;
      double decimal(String key, double defaultValue) =>
          (raw[key] as num?)?.toDouble() ?? defaultValue;
      levels[level] = LevelProgressCriteria(
        recentWindow: migrateRecentWindow
            ? fallback.recentWindow
            : integer('recentWindow', fallback.recentWindow),
        targetAccuracy: decimal('targetAccuracy', fallback.targetAccuracy),
        targetWithinTimeRate: decimal(
          'targetWithinTimeRate',
          fallback.targetWithinTimeRate,
        ),
        minimumAttempts: integer('minimumAttempts', fallback.minimumAttempts),
        minimumVariants: integer('minimumVariants', fallback.minimumVariants),
        minimumSeparatedSessions: integer(
          'minimumSeparatedSessions',
          fallback.minimumSeparatedSessions,
        ),
        minimumSessionGap: Duration(
          milliseconds: integer(
            'minimumSessionGapMs',
            fallback.minimumSessionGap.inMilliseconds,
          ),
        ),
        targetMsByTaskType: Map.unmodifiable(targets),
        requiredCoverage: decimal(
          'requiredCoverage',
          fallback.requiredCoverage,
        ),
        laggingQuantile: decimal('laggingQuantile', fallback.laggingQuantile),
        reconsolidationErrors: integer(
          'reconsolidationErrors',
          fallback.reconsolidationErrors,
        ),
        reconsolidationWindow: integer(
          'reconsolidationWindow',
          fallback.reconsolidationWindow,
        ),
      );
    }
    return LevelProgressPolicy(
      version: migrateRecentWindow ? initial.version : storedVersion,
      byLevel: Map.unmodifiable(levels.isEmpty ? initial.byLevel : levels),
    );
  }
}

class LevelProgressMilestone {
  final String scopeKey;
  final int highestLevel;
  final DateTime achievedAt;
  final String policyVersion;
  final String catalogVersion;
  final List<String> topics;
  final List<String> conceptIds;
  final int? clinicalPriorityLevel;

  const LevelProgressMilestone({
    required this.scopeKey,
    required this.highestLevel,
    required this.achievedAt,
    required this.policyVersion,
    required this.catalogVersion,
    this.topics = const [],
    this.conceptIds = const [],
    this.clinicalPriorityLevel,
  });

  Map<String, dynamic> toJson() => {
    'scopeKey': scopeKey,
    'highestLevel': highestLevel,
    'achievedAt': achievedAt.toIso8601String(),
    'policyVersion': policyVersion,
    'catalogVersion': catalogVersion,
    'topics': topics,
    'conceptIds': conceptIds,
    'clinicalPriorityLevel': clinicalPriorityLevel,
  };

  factory LevelProgressMilestone.fromJson(Map<String, dynamic> json) =>
      LevelProgressMilestone(
        scopeKey: json['scopeKey'] as String,
        highestLevel: (json['highestLevel'] as num).toInt().clamp(1, 6).toInt(),
        achievedAt: DateTime.parse(json['achievedAt'] as String),
        policyVersion: json['policyVersion'] as String? ?? 'unknown',
        catalogVersion: json['catalogVersion'] as String? ?? 'unknown',
        topics: List<String>.from(json['topics'] ?? const []),
        conceptIds: List<String>.from(json['conceptIds'] ?? const []),
        clinicalPriorityLevel: json['clinicalPriorityLevel'] as int?,
      );
}

class ConceptLevelProgress {
  final LevelObjective objective;
  final int attempts;
  final int correct;
  final int distinctVariants;
  final int separatedSessions;
  final double recentAccuracy;
  final double withinTimeRate;
  final double precisionProgress;
  final double fluencyProgress;
  final double evidenceProgress;
  final double stabilityProgress;
  final double progress;
  final bool hasEnoughEvidence;
  final bool requiresReconsolidation;
  final bool highConfidenceErrorPending;

  const ConceptLevelProgress({
    required this.objective,
    required this.attempts,
    required this.correct,
    required this.distinctVariants,
    required this.separatedSessions,
    required this.recentAccuracy,
    required this.withinTimeRate,
    required this.precisionProgress,
    required this.fluencyProgress,
    required this.evidenceProgress,
    required this.stabilityProgress,
    required this.progress,
    required this.hasEnoughEvidence,
    required this.requiresReconsolidation,
    required this.highConfidenceErrorPending,
  });

  bool get achieved =>
      hasEnoughEvidence &&
      !requiresReconsolidation &&
      precisionProgress >= 1 &&
      fluencyProgress >= 1 &&
      evidenceProgress >= 1 &&
      stabilityProgress >= 1;
}

class LevelProgressRow {
  final int level;
  final double progress;
  final bool achieved;
  final bool available;
  final int achievedObjectives;
  final int totalObjectives;
  final List<ConceptLevelProgress> concepts;

  const LevelProgressRow({
    required this.level,
    required this.progress,
    required this.achieved,
    required this.available,
    required this.achievedObjectives,
    required this.totalObjectives,
    required this.concepts,
  });
}

class LevelProgressSnapshot {
  final String scopeLabel;
  final String policyVersion;
  final int currentLevel;
  final int highestAchievedLevel;
  final bool hasAvailableObjectives;
  final List<LevelProgressRow> levels;

  const LevelProgressSnapshot({
    required this.scopeLabel,
    required this.policyVersion,
    required this.currentLevel,
    required this.highestAchievedLevel,
    required this.hasAvailableObjectives,
    required this.levels,
  });

  LevelProgressRow? rowFor(int level) {
    for (final row in levels) {
      if (row.level == level) return row;
    }
    return null;
  }
}

/// Deterministic evaluator for an explicitly supplied objective catalog and
/// policy. It is independent of Flutter and reads no user-interface state.
class LevelProgressEvaluator {
  const LevelProgressEvaluator();

  LevelProgressSnapshot evaluate({
    required Iterable<LevelObjective> objectives,
    required Iterable<Attempt> history,
    required LevelProgressPolicy policy,
    String? topic,
    Set<String>? topics,
    Set<String>? conceptIds,
    int? clinicalPriorityLevel,
    int previouslyAchievedLevel = 0,
  }) {
    final scoped = objectives
        .where((item) => item.level >= 1 && item.level <= 6)
        .where((item) => topic == null || item.topic == topic)
        .where((item) => topics == null || topics.contains(item.topic))
        .where(
          (item) => conceptIds == null || conceptIds.contains(item.conceptId),
        )
        .where(
          (item) =>
              clinicalPriorityLevel == null ||
              item.clinicalPriorityLevel <= clinicalPriorityLevel,
        )
        .toList();
    // N0 never contributes mastery, but it remains an exposure for spacing:
    // seeing a reference today means a later successful session cannot be
    // treated as a delayed retention check from before that exposure.
    final attempts = history.toList()..sort((a, b) => a.at.compareTo(b.at));
    final rows = <LevelProgressRow>[];
    var highestAchieved = 0;
    var currentLevel = 1;
    var progressionOpen = true;

    for (var level = 1; level <= 6; level++) {
      final levelObjectives = scoped
          .where((item) => item.level == level)
          .toList();
      final criteria = policy.byLevel[level];
      final conceptResults = <ConceptLevelProgress>[];
      if (criteria != null) {
        for (final objective in levelObjectives) {
          final matching = attempts.where((attempt) {
            final question = attempt.question;
            final context =
                question.referenceId ??
                question.referenceContext ??
                question.population;
            return question.level == objective.level &&
                question.conceptId == objective.conceptId &&
                question.skillId == objective.skillId &&
                (objective.contextKey.isEmpty ||
                    context == objective.contextKey);
          }).toList();
          final exposures = attempts.where((attempt) {
            final question = attempt.question;
            final context =
                question.referenceId ??
                question.referenceContext ??
                question.population;
            return question.level >= 0 &&
                question.conceptId == objective.conceptId &&
                (objective.contextKey.isEmpty ||
                    context == objective.contextKey);
          }).toList();
          conceptResults.add(
            _evaluateConcept(objective, matching, exposures, criteria),
          );
        }
      }
      final availableObjectives = conceptResults
          .where((item) => item.objective.available)
          .toList();
      final achievedCount = availableObjectives
          .where((item) => item.achieved)
          .length;
      final available =
          criteria != null &&
          levelObjectives.isNotEmpty &&
          levelObjectives.every((item) => item.available) &&
          availableObjectives.isNotEmpty;
      final achievedCoverage = availableObjectives.isEmpty
          ? 0.0
          : _cap(
              achievedCount /
                  availableObjectives.length /
                  criteria!.requiredCoverage,
            );
      final partialCoverage = availableObjectives.isEmpty
          ? 0.0
          : _cap(
              availableObjectives
                      .map((item) => item.progress)
                      .reduce((a, b) => a + b) /
                  availableObjectives.length /
                  criteria!.requiredCoverage,
            );
      final sorted = availableObjectives.map((item) => item.progress).toList()
        ..sort();
      final lagging = sorted.isEmpty
          ? 0.0
          : _cap(
              sorted[((sorted.length - 1) *
                          (criteria!.laggingQuantile.clamp(0, 1)))
                      .floor()] /
                  criteria.requiredCoverage,
            );
      final essentials = availableObjectives
          .where((item) => item.objective.essential)
          .toList();
      final essentialProgress = essentials.isEmpty
          ? 1.0
          : _cap(
              essentials.map((item) => item.progress).reduce(math.min) /
                  criteria!.requiredCoverage,
            );
      final progress = available
          ? math.min(partialCoverage, math.min(lagging, essentialProgress))
          : 0.0;
      final earned =
          available &&
          achievedCoverage >= 1 &&
          lagging >= 1 &&
          essentialProgress >= 1;
      final achieved = earned || level <= previouslyAchievedLevel;
      rows.add(
        LevelProgressRow(
          level: level,
          progress: _cap(progress),
          achieved: achieved,
          available: available,
          achievedObjectives: achievedCount,
          totalObjectives: availableObjectives.length,
          concepts: List.unmodifiable(conceptResults),
        ),
      );
      if (progressionOpen && achieved) {
        highestAchieved = level;
        currentLevel = level == 6 ? 6 : level + 1;
      } else {
        progressionOpen = false;
      }
    }
    currentLevel = highestAchieved == 0 ? 1 : math.min(6, highestAchieved + 1);
    final topicLabel =
        topic ??
        (topics == null
            ? (conceptIds == null
                  ? 'Todo Laboratorio'
                  : 'Conceptos seleccionados')
            : topics.length == 1
            ? topicNames[topics.first] ?? topics.first
            : topics.map((item) => topicNames[item] ?? item).join(' · '));
    final priorityLabel = ClinicalPriority.scopeLabel(clinicalPriorityLevel);
    final label = clinicalPriorityLevel == null
        ? topicLabel
        : '$priorityLabel · $topicLabel';
    return LevelProgressSnapshot(
      scopeLabel: label,
      policyVersion: policy.version,
      currentLevel: currentLevel,
      highestAchievedLevel: highestAchieved,
      hasAvailableObjectives: rows.any((row) => row.available),
      levels: List.unmodifiable(rows),
    );
  }

  ConceptLevelProgress _evaluateConcept(
    LevelObjective objective,
    List<Attempt> attempts,
    List<Attempt> exposures,
    LevelProgressCriteria criteria,
  ) {
    attempts = attempts.where((attempt) => attempt.question.level > 0).toList();
    final recent = attempts.reversed.take(criteria.recentWindow).toList();
    final evaluable = attempts.where((attempt) => !attempt.timedOut).toList();
    final recentEvaluable = recent
        .where((attempt) => !attempt.timedOut)
        .toList();
    final correctCount = recentEvaluable
        .where((attempt) => attempt.correct)
        .length;
    final accuracy = recentEvaluable.isEmpty
        ? 0.0
        : correctCount / recentEvaluable.length;
    final timed = recentEvaluable
        .where((attempt) => attempt.correct && attempt.elapsedMs != null)
        .toList();
    final within = timed.isEmpty
        ? 0.0
        : timed.where((attempt) {
                final type =
                    '${attempt.question.skillId}|${attempt.question.presentationKind}';
                final target = criteria.targetMsByTaskType[type];
                return target != null && attempt.elapsedMs! <= target;
              }).length /
              timed.length;
    final variants = evaluable
        .map(
          (attempt) =>
              attempt.question.variantFingerprint ?? attempt.question.id,
        )
        .toSet()
        .length;
    final sessions = <String, List<Attempt>>{};
    for (final attempt in evaluable) {
      (sessions[attempt.sessionId] ??= []).add(attempt);
    }
    final separatedPassing =
        <({String sessionId, DateTime start, DateTime end})>[];
    for (final entry in sessions.entries) {
      final sessionAttempts = entry.value..sort((a, b) => a.at.compareTo(b.at));
      final sessionAccuracy =
          sessionAttempts.where((item) => item.correct).length /
          sessionAttempts.length;
      final sessionTimed = sessionAttempts
          .where((item) => item.correct && item.elapsedMs != null)
          .toList();
      final sessionWithinRate = sessionTimed.isEmpty
          ? 0.0
          : sessionTimed.where((item) {
                  final taskType =
                      '${item.question.skillId}|${item.question.presentationKind}';
                  final target = criteria.targetMsByTaskType[taskType];
                  return target != null && item.elapsedMs! <= target;
                }).length /
                sessionTimed.length;
      if (sessionAccuracy >= criteria.targetAccuracy &&
          sessionWithinRate >= criteria.targetWithinTimeRate) {
        separatedPassing.add((
          sessionId: entry.key,
          start: sessionAttempts.first.at,
          end: sessionAttempts.last.at,
        ));
      }
    }
    separatedPassing.sort((a, b) => a.start.compareTo(b.start));
    var separatedCount = 0;
    DateTime? lastCounted;
    for (final session in separatedPassing) {
      final at = session.start;
      final lastExposureSinceCounted = lastCounted == null
          ? null
          : exposures
                .where(
                  (attempt) =>
                      attempt.sessionId != session.sessionId &&
                      attempt.at.isAfter(lastCounted!) &&
                      !attempt.at.isAfter(at),
                )
                .fold<DateTime>(
                  lastCounted,
                  (latest, attempt) =>
                      attempt.at.isAfter(latest) ? attempt.at : latest,
                );
      final spacingAnchor = lastExposureSinceCounted ?? lastCounted;
      if (spacingAnchor == null ||
          at.difference(spacingAnchor) >= criteria.minimumSessionGap) {
        separatedCount++;
        lastCounted = session.end;
      }
    }
    final errorWindow = attempts.reversed.take(
      math.min(criteria.reconsolidationWindow, attempts.length),
    );
    final recentErrors = errorWindow
        .where((attempt) => !attempt.correct && !attempt.timedOut)
        .toList();
    final highConfidenceError = recentErrors.any(
      (attempt) => attempt.confidence == 'Muy segura',
    );
    final repeatErrors = recentErrors.length >= criteria.reconsolidationErrors;
    final evidence = _cap(
      math.min(
        evaluable.length / criteria.minimumAttempts,
        math.min(
          variants / criteria.minimumVariants,
          separatedCount / criteria.minimumSeparatedSessions,
        ),
      ),
    );
    final precision = _cap(accuracy / criteria.targetAccuracy);
    final fluency = _cap(within / criteria.targetWithinTimeRate);
    final stability = _cap(separatedCount / criteria.minimumSeparatedSessions);
    final progress = math.min(
      precision,
      math.min(fluency, math.min(evidence, stability)),
    );
    return ConceptLevelProgress(
      objective: objective,
      attempts: evaluable.length,
      correct: evaluable.where((attempt) => attempt.correct).length,
      distinctVariants: variants,
      separatedSessions: separatedCount,
      recentAccuracy: accuracy,
      withinTimeRate: within,
      precisionProgress: precision,
      fluencyProgress: fluency,
      evidenceProgress: evidence,
      stabilityProgress: stability,
      progress: _cap(progress),
      hasEnoughEvidence: evidence >= 1,
      requiresReconsolidation: repeatErrors,
      highConfidenceErrorPending: highConfidenceError,
    );
  }

  double _cap(double value) => value.clamp(0.0, 1.0).toDouble();
}
