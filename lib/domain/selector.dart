import 'dart:math';
import 'bank.dart';
import 'clinical_mastery.dart';
import 'models.dart';
import 'policy.dart';
import 'learning_levels.dart';
import 'clinical_priority.dart';
import 'reference_catalog.dart';

class AdaptiveSelector {
  final ContentBank bank;
  final Random random;
  final LearningPolicy policy;
  final Set<String> Function()? excludedTemplateIds;
  AdaptiveSelector(
    this.bank, {
    Random? random,
    this.policy = LearningPolicy.defaults,
    this.excludedTemplateIds,
  }) : random = random ?? Random();
  String _concept(Map<String, dynamic> t) => t['moduleId'] == 'clinical'
      ? t['conceptId'] as String? ?? t['id'] as String
      : t['moduleId'] == 'pharmacology'
      ? 'pharm:${t['conceptId'] ?? t['id']}'
      : t['kind'] == 'clinical_pattern'
      ? 'pattern:${t['category']}'
      : t['kind'] == 'reference'
      ? t['concept'] as String
      : 'lab:${t['analyte']}';
  String _skill(Map<String, dynamic> t) => t['moduleId'] == 'clinical'
      ? t['skillId'] as String? ?? 'clinical_question'
      : t['moduleId'] == 'pharmacology'
      ? (t['taskType'] == 'dose_recognition'
            ? 'dose_recognition'
            : t['taskType'] == 'dose_entry'
            ? 'dose_entry'
            : 'treatment_selection')
      : t['kind'] == 'recognition'
      ? 'normal_range_recall'
      : t['kind'] == 'reference'
      ? switch (t['referenceTaskKind']) {
          'familiarization' => 'classification',
          'criticality' => 'criticality',
          'boundaryDiscrimination' => 'boundary_discrimination',
          'rangeRecall' => 'normal_range_recall',
          _ => 'classification',
        }
      : t['kind'] == 'multiple'
      ? 'boundary_discrimination'
      : t['kind'] == 'pattern' || t['kind'] == 'clinical_pattern'
      ? ((t['level'] as int? ?? 4) >= 6
            ? 'integration'
            : (t['level'] as int? ?? 4) >= 5
            ? 'report_reading'
            : 'relation')
      : 'classification';

  String _questionKey(Question q) => '${q.conceptId}|${q.skillId}';

  String _templateKey(Map<String, dynamic> template) =>
      '${_concept(template)}|${_skill(template)}';

  String _topic(Map<String, dynamic> template) =>
      template['moduleId'] == 'clinical'
      ? template['topic'] as String? ?? 'respiratorio'
      : template['moduleId'] == 'pharmacology'
      ? 'urgencias'
      : template['kind'] == 'reference'
      ? template['topic'] as String
      : template['kind'] == 'clinical_pattern'
      ? template['topic'] as String
      : bank.analyte(template['analyte'])['topic'] as String;

  ClinicalPriority _priority(Map<String, dynamic> template) {
    if (template['kind'] == 'reference') {
      final id = template['referenceId'] as String?;
      final catalog = bank.referenceCatalog;
      final record = id == null
          ? null
          : catalog?.references.cast<ReferenceRecord?>().firstWhere(
              (item) => item!.id == id,
              orElse: () => null,
            );
      if (record?.criterionKind == ReferenceCriterionKind.critical) {
        return ClinicalPriorities.forCriticalRecord(record!.analyteId);
      }
      return ClinicalPriorities.forTemplate(
        template,
        referenceAnalyteId: record?.analyteId,
      );
    }
    return ClinicalPriorities.forTemplate(template);
  }

  int priorityLevelForTemplateId(String templateId) {
    for (final template in bank.templates) {
      if (template['id'] == templateId) return _priority(template).value;
    }
    for (final template in bank.clinicalPatterns) {
      if (template['id'] == templateId) return _priority(template).value;
    }
    return ClinicalPriority.advanced.value;
  }

  String? _scheduledCorrection(List<Attempt> sessionHistory) {
    for (var i = sessionHistory.length - 1; i >= 0; i--) {
      final attempt = sessionHistory[i];
      final key = _questionKey(attempt.question);
      final gap = sessionHistory.length - 1 - i;
      final laterSame = sessionHistory
          .skip(i + 1)
          .any((a) => _questionKey(a.question) == key);
      if (laterSame) continue;
      if (!attempt.correct &&
          gap >= policy.correctionGapMin &&
          gap <= policy.correctionGapMax) {
        return key;
      }
      if (attempt.correct &&
          gap >= policy.recheckGapMin &&
          gap <= policy.recheckGapMax) {
        final priorError = sessionHistory
            .take(i)
            .lastWhere(
              (a) => _questionKey(a.question) == key && !a.correct,
              orElse: () => attempt,
            );
        if (!priorError.correct) return key;
      }
    }
    return null;
  }

  Question _instantiateNovel(
    Map<String, dynamic> template,
    List<Attempt> sessionHistory, {
    int? level,
  }) {
    final fingerprints = sessionHistory
        .map((a) => a.question.variantFingerprint)
        .whereType<String>()
        .toSet();
    Question? latest;
    for (var i = 0; i < 8; i++) {
      final question = bank.instantiate(
        template,
        random,
        levelOverride: level == 0
            ? 0
            : level == LearningLevels.interpretation
            ? LearningLevels.interpretation
            : null,
      );
      latest = question;
      if (question.variantFingerprint == null ||
          !fingerprints.contains(question.variantFingerprint)) {
        return question;
      }
    }
    return latest!;
  }

  List<Map<String, dynamic>> candidates(
    List<Attempt> history, {
    String? topic,
    Set<String>? topics,
    Set<String>? concepts,
    int? level,
    bool zombie = false,
    String? performanceFilter,
    int? clinicalPriorityLevel,
    String moduleId = 'laboratory',
  }) {
    final excluded = excludedTemplateIds?.call() ?? const <String>{};
    final maxLevel = recommendedLevel(history, topic: topic, policy: policy);
    final base = bank.templates
        .where(
          (t) =>
              (t['moduleId'] ?? 'laboratory') == moduleId &&
              !excluded.contains(t['id']) &&
              (concepts == null || concepts.contains(_concept(t))) &&
              (moduleId != 'laboratory' ||
                  clinicalPriorityLevel == null ||
                  _priority(t).value <= clinicalPriorityLevel) &&
              (topics == null
                  ? (topic == null || _topic(t) == topic)
                  : topics.contains(_topic(t))) &&
              (zombie
                  ? t['level'] == (level ?? maxLevel)
                  : level == 0
                  ? t['kind'] == 'recognition' ||
                        (t['kind'] == 'reference' &&
                            t['referenceTaskKind'] == 'familiarization')
                  : level == null
                  ? (t['level'] as int? ?? 1) <= maxLevel + 1
                  : (t['level'] as int? ?? 1) == level),
        )
        .toList();
    // Clinical patterns live in the shared bank but are not part of the JSON
    // numeric template list. Include them both for an explicit N4–N6 choice
    // and for adaptive/zombie sessions once the recommended level reaches
    // their range.
    final patternMaxLevel = level ?? (zombie ? maxLevel : maxLevel + 1);
    if (moduleId == 'laboratory' &&
        ((level != null && level >= 2) || level == null)) {
      base.addAll(
        bank.clinicalPatterns.where(
          (t) =>
              !excluded.contains(t['id']) &&
              (concepts == null || concepts.contains(_concept(t))) &&
              (clinicalPriorityLevel == null ||
                  _priority(t).value <= clinicalPriorityLevel) &&
              (level == null
                  ? (t['level'] as int? ?? 4) <= patternMaxLevel
                  : (t['level'] as int? ?? 4) == level) &&
              (topics == null
                  ? (topic == null || topic == t['topic'])
                  : topics.contains(t['topic'])),
        ),
      );
    }
    if (moduleId == 'clinical' && performanceFilter == 'errors') {
      final missed = history
          .where((a) => !a.correct && a.question.moduleId == moduleId)
          .map((a) => a.question.templateId)
          .toSet();
      return base.where((t) => missed.contains(t['id'])).toList();
    }
    if (moduleId == 'clinical' && performanceFilter == 'unpracticed') {
      final practiced = history
          .where((attempt) => attempt.question.moduleId == 'clinical')
          .map((attempt) => attempt.question.templateId)
          .toSet();
      return base
          .where((template) => !practiced.contains(template['id']))
          .toList();
    }
    if (performanceFilter == null || performanceFilter == 'all') return base;
    final index = ConceptSkillPerformance.index(history, policy: policy);
    return base.where((t) {
      final key = '${_concept(t)}|${_skill(t)}';
      final performance = index[key];
      final related = history
          .where(
            (a) =>
                a.question.conceptId == _concept(t) &&
                a.question.skillId == _skill(t),
          )
          .toList();
      switch (performanceFilter) {
        case 'learning':
          return performance == null ||
              performance.state == PerformanceState.learning;
        case 'slow':
          return related.any((a) => a.isSlow(policy));
        case 'errors':
          return related.any((a) => !a.correct);
        default:
          return true;
      }
    }).toList();
  }

  double weight(
    Map<String, dynamic> template,
    List<Attempt> history,
    DateTime now,
  ) {
    final concept = _concept(template);
    final skill = _skill(template);
    final related = history
        .where(
          (a) => a.question.conceptId == concept && a.question.skillId == skill,
        )
        .toList();
    return _weightFromRelated(template, related, now);
  }

  double _weightFromRelated(
    Map<String, dynamic> template,
    List<Attempt> related,
    DateTime now,
  ) {
    if (related.isEmpty) return policy.newItemWeight;
    final last = related.last;
    final age = now.difference(last.at).inHours / 24;
    final recent = related.reversed.take(policy.recentWindow).toList();
    // The performance index excludes level-zero attempts; only its attempt
    // count is needed here, so no full-history index is necessary.
    final scoredAttempts = related.where((a) => a.question.level != 0).length;
    final accuracy = recent.isEmpty
        ? 0.0
        : recent.where((a) => a.correct).length / recent.length;
    final slow = template['moduleId'] == 'pharmacology'
        ? 0.0
        : recent.where((a) => a.isSlow(policy)).length /
              (recent.isEmpty ? 1 : recent.length);
    final wrong = recent.where((a) => !a.correct).length;
    final noRecall = recent.where((a) => a.reason == 'no_recall').length;
    final timeouts = recent.where((a) => a.timedOut).length;
    final highConfidenceErrors = recent
        .where((a) => !a.correct && a.confidence == 'Muy segura')
        .length;
    final due = last.dueAt != null
        ? (now.isAfter(last.dueAt!) ? 1.0 : 0.0)
        : (age >= policy.spacingDaysFor(0) ? 1.0 : 0.0);
    final sparse = max(0.0, 1 - scoredAttempts / policy.recentWindow);
    return 1 +
        policy.wrongWeight * min(2, wrong) +
        policy.noRecallWeight * min(1, noRecall) +
        policy.timeoutWeight * min(1, timeouts) +
        policy.highConfidenceErrorWeight * min(1, highConfidenceErrors) +
        policy.accuracyWeight * (1 - accuracy) +
        policy.slowWeight * slow +
        policy.dueWeight * due +
        policy.sparseWeight * sparse +
        min(2, max(0, policy.ageWeight * age / 7));
  }

  String explain(
    List<Attempt> history,
    Map<String, dynamic> template,
    DateTime now,
  ) {
    final concept = _concept(template);
    final skill = _skill(template);
    final related = history
        .where(
          (a) => a.question.conceptId == concept && a.question.skillId == skill,
        )
        .toList();
    if (related.isEmpty) return 'concepto nuevo + poca evidencia';
    final recent = related.reversed.take(policy.recentWindow).toList();
    final reasons = <String>[];
    if (_scheduledCorrection(history) == '$concept|$skill') {
      reasons.add('recuperación programada');
    }
    if (recent.any((a) => !a.correct)) reasons.add('error reciente');
    if (recent.any((a) => !a.correct && a.confidence == 'Muy segura')) {
      reasons.add('error con alta confianza');
    }
    if (recent.any((a) => a.reason == 'no_recall')) {
      reasons.add('fallo de recuperación');
    }
    if (recent.isNotEmpty &&
        recent.where((a) => a.correct).length / recent.length <
            policy.learningAccuracyCutoff) {
      reasons.add('precisión reciente baja');
    }
    if (template['moduleId'] != 'pharmacology' &&
        recent.any((a) => a.isSlow(policy))) {
      reasons.add('velocidad lenta');
    }
    if (now.difference(related.last.at).inDays >= policy.spacingDaysFor(0)) {
      reasons.add('revisión vencida');
    }
    if (reasons.isEmpty) reasons.add('diversidad y antigüedad');
    return reasons.join(' + ');
  }

  String reasonForQuestion(
    List<Attempt> history,
    Question question, {
    DateTime? now,
  }) {
    Map<String, dynamic>? template;
    for (final candidate in bank.templates) {
      if (candidate['id'] == question.templateId) {
        template = candidate;
        break;
      }
    }
    template ??= bank.clinicalPatterns.cast<Map<String, dynamic>>().firstWhere(
      (candidate) => candidate['id'] == question.templateId,
      orElse: () => <String, dynamic>{},
    );
    if (template.isEmpty) return 'selección adaptativa';
    return explain(history, template, now ?? DateTime.now());
  }

  Question next(
    List<Attempt> history, {
    String? topic,
    Set<String>? topics,
    Set<String>? concepts,
    int? level,
    bool zombie = false,
    String? performanceFilter,
    List<Attempt>? sessionHistory,
    int? clinicalPriorityLevel,
    String moduleId = 'laboratory',
  }) {
    var pool = candidates(
      history,
      topic: topic,
      topics: topics,
      concepts: concepts,
      level: level,
      zombie: zombie,
      performanceFilter: performanceFilter,
      clinicalPriorityLevel: clinicalPriorityLevel,
      moduleId: moduleId,
    );
    final activeHistory = sessionHistory ?? const <Attempt>[];
    if (moduleId == 'clinical' && activeHistory.isNotEmpty) {
      final alreadyAsked = activeHistory
          .map((attempt) => attempt.question.templateId)
          .toSet();
      pool = pool
          .where((template) => !alreadyAsked.contains(template['id']))
          .toList();
    }
    if (pool.isEmpty) {
      throw StateError('No hay tareas disponibles para esta selección.');
    }
    final mastery = moduleId == 'clinical'
        ? clinicalMasteryByQuestion(history)
        : const <String, ClinicalMastery>{};
    final correctionKey = _scheduledCorrection(activeHistory);
    if (correctionKey != null) {
      final correctionPool = pool
          .where(
            (t) =>
                _templateKey(t) == correctionKey &&
                mastery[t['id']] != ClinicalMastery.consolidated,
          )
          .toList();
      if (correctionPool.isNotEmpty) {
        final lastTarget = activeHistory.lastWhere(
          (a) => _questionKey(a.question) == correctionKey,
        );
        final alternateTemplates = correctionPool
            .where((t) => t['id'] != lastTarget.question.templateId)
            .toList();
        final chosenPool = alternateTemplates.isNotEmpty
            ? alternateTemplates
            : correctionPool;
        return _instantiateNovel(
          chosenPool[random.nextInt(chosenPool.length)],
          activeHistory,
          level: level,
        );
      }
    }
    // Require three DIFFERENT intervening concepts before showing an error again.
    final recent = <String>{};
    final recentTemplates = <String>{};
    for (final a in history.reversed) {
      recent.add(a.question.conceptId);
      recentTemplates.add(a.question.templateId);
      if (recent.length == 3) break;
    }
    final spaced = pool.where((t) => !recent.contains(_concept(t))).toList();
    if (spaced.isNotEmpty) pool = spaced;
    final fresh = pool
        .where((t) => !recentTemplates.contains(t['id']))
        .toList();
    if (fresh.isNotEmpty) pool = fresh;
    final now = DateTime.now();
    final historyByKey = <String, List<Attempt>>{};
    for (final attempt in history) {
      (historyByKey[_questionKey(attempt.question)] ??= []).add(attempt);
    }
    double indexedWeight(Map<String, dynamic> template) => _weightFromRelated(
      template,
      historyByKey[_templateKey(template)] ?? const <Attempt>[],
      now,
    );
    // Primero se sortea el objetivo concepto+habilidad y solo después una
    // plantilla. Así, tener más redacciones o variantes no multiplica por sí
    // solo la probabilidad de un conocimiento.
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final template in pool) {
      (grouped[_templateKey(template)] ??= []).add(template);
    }
    if (moduleId == 'clinical') {
      final weights = [
        for (final template in pool)
          indexedWeight(template) *
              (switch (mastery[template['id']]) {
                null || ClinicalMastery.unpracticed => 4.0,
                ClinicalMastery.consolidated => 0.04,
                _ => 1.0,
              }) /
              grouped[_templateKey(template)]!.length,
      ];
      var draw = random.nextDouble() * weights.reduce((a, b) => a + b);
      for (var index = 0; index < pool.length; index++) {
        draw -= weights[index];
        if (draw <= 0) return bank.instantiate(pool[index], random);
      }
      return bank.instantiate(pool.last, random);
    }
    final groups = grouped.entries.toList();
    final weights = groups
        .map((group) => indexedWeight(group.value.first))
        .toList();
    var pick = random.nextDouble() * weights.reduce((a, b) => a + b);
    for (var i = 0; i < groups.length; i++) {
      pick -= weights[i];
      if (pick <= 0) {
        final templates = groups[i].value;
        final template = templates[random.nextInt(templates.length)];
        return bank.instantiate(
          template,
          random,
          levelOverride: level == 0
              ? 0
              : level == LearningLevels.interpretation
              ? LearningLevels.interpretation
              : null,
        );
      }
    }
    return bank.instantiate(
      groups.last.value[random.nextInt(groups.last.value.length)],
      random,
      levelOverride: level == 0
          ? 0
          : level == LearningLevels.interpretation
          ? LearningLevels.interpretation
          : null,
    );
  }

  Question fromTemplateId(String id, {int? levelOverride}) {
    for (final clinical in bank.clinicalPatterns) {
      if (clinical['id'] == id) {
        return bank.instantiate(clinical, random, levelOverride: levelOverride);
      }
    }
    return bank.instantiate(
      bank.template(id),
      random,
      levelOverride: levelOverride,
    );
  }
}

class ResponseClock {
  final Stopwatch _watch = Stopwatch();
  bool interrupted = false;
  bool started = false;
  void reset() {
    _watch
      ..stop()
      ..reset();
    interrupted = false;
    started = false;
  }

  void visible() {
    if (!started) {
      started = true;
      _watch.start();
    }
  }

  void pause() {
    if (started) {
      interrupted = true;
      _watch.stop();
    }
  }

  void resume() {
    if (started) _watch.start();
  }

  void stop() => _watch.stop();
  int get activeMs => _watch.elapsedMilliseconds;
  int? get measuredMs => interrupted ? null : activeMs;
}
