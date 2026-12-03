import 'dart:math';
import 'policy.dart';
import 'learning_levels.dart';
import 'story_mode.dart';

const topicNames = {
  'electrolitos': 'Electrolitos',
  'hemograma': 'Hemograma',
  'renal': 'Función renal',
  'glucosa': 'Glucosa',
  'hepatico': 'Perfil hepático',
  // Categories used by the Pagana reference catalog. Keep the historical
  // Spanish topic keys above for existing saved questions.
  'lipids': 'Perfil lipídico',
  'coagulation': 'Coagulación',
  'blood_gas': 'Gasometría y ácido-base',
  'hepatic': 'Perfil hepático',
  'differential': 'Leucograma diferencial',
  'urinalysis': 'Orina y sedimento',
  'critical_values': 'Valores críticos',
  'cardiac': 'Marcadores cardíacos',
  'pancreatic': 'Enzimas pancreáticas',
  'reproductive': 'Reproductivo',
  'endocrine': 'Endocrino',
  'tumor_markers': 'Marcadores tumorales',
  'inflammation': 'Inflamación',
  'metabolic': 'Metabolismo',
};
const levelNames = [
  'Memorizar valores normales',
  'Interpretar un valor',
  'Discriminar límites y contexto',
  'Recuperar valores normales por escrito',
  'Relacionar resultados',
  'Leer un informe',
  'Integrar en microcontexto',
];
const futureModules = [
  'Gasometría y ácido-base',
  'EKG elemental',
  'Fórmulas clínicas',
  'Scores relevantes',
  'Microbiología y antibióticos',
  'Dosis críticas de urgencias',
];
int thresholdMs(int level) => LearningPolicy.defaults.targetMsFor(level);

int questionResponseTargetMs(Question question, LearningPolicy policy) =>
    question.moduleId == 'clinical'
    ? 40000
    : policy.targetMsFor(question.level);

const skillNames = {
  'normal_range_recall': 'Recordar valores normales',
  'classification': 'Clasificar bajo/normal/alto',
  'boundary_discrimination': 'Discriminar límites',
  'context_interpretation': 'Interpretar contexto',
  'relation': 'Relacionar resultados',
  'report_reading': 'Leer un informe',
  'integration': 'Integrar información',
  'criticality': 'Reconocer valores críticos',
};

const errorFootprintNames = {
  'treatment': 'Elección de tratamiento',
  'retrieval': 'Recuperación',
  'classification': 'Clasificación',
  'direction': 'Dirección alto/bajo',
  'boundary': 'Límites',
  'context': 'Contexto',
  'relation': 'Relaciones',
  'integration': 'Integración',
  'speed': 'Velocidad',
  'criticality': 'Criticidad',
};

enum PerformanceState {
  learning,
  acquisition,
  mastered,
  automated,
  consolidated,
}

/// Retención se mantiene separada de la fluidez: una respuesta rápida hoy no
/// demuestra que el concepto se conserve después de varios días.
enum RetentionState { pending, confirmed, needsReview }

class ConceptSkillPerformance {
  final String conceptId;
  final String skillId;
  final int attempts;
  final int correct;
  final int noRecall;
  final int timeouts;
  final double recentAccuracy;
  final double historicalAccuracy;
  final double? medianCorrectMs;
  final DateTime? lastExposure;
  final DateTime? lastError;
  final int distinctVariants;
  final int distinctSessions;
  final int streak;
  final DateTime? dueAt;
  final PerformanceState state;
  final RetentionState retention;
  final int retentionChecks;
  final Map<String, int> errorFootprints;

  const ConceptSkillPerformance({
    required this.conceptId,
    required this.skillId,
    required this.attempts,
    required this.correct,
    required this.noRecall,
    required this.timeouts,
    required this.recentAccuracy,
    required this.historicalAccuracy,
    required this.medianCorrectMs,
    required this.lastExposure,
    required this.lastError,
    required this.distinctVariants,
    required this.distinctSessions,
    required this.streak,
    required this.dueAt,
    required this.state,
    this.retention = RetentionState.pending,
    this.retentionChecks = 0,
    this.errorFootprints = const {},
  });

  static Map<String, ConceptSkillPerformance> index(
    Iterable<Attempt> history, {
    DateTime? now,
    LearningPolicy policy = LearningPolicy.defaults,
  }) {
    final current = now ?? DateTime.now();
    final groups = <String, List<Attempt>>{};
    for (final attempt in history) {
      if (attempt.question.level == 0) continue;
      final key = '${attempt.question.conceptId}|${attempt.question.skillId}';
      (groups[key] ??= []).add(attempt);
    }
    return {
      for (final entry in groups.entries)
        entry.key: _fromAttempts(entry.value, current, policy),
    };
  }

  Map<String, dynamic> toJson() => {
    'conceptId': conceptId,
    'skillId': skillId,
    'attempts': attempts,
    'correct': correct,
    'noRecall': noRecall,
    'timeouts': timeouts,
    'recentAccuracy': recentAccuracy,
    'historicalAccuracy': historicalAccuracy,
    'medianCorrectMs': medianCorrectMs,
    'lastExposure': lastExposure?.toIso8601String(),
    'lastError': lastError?.toIso8601String(),
    'distinctVariants': distinctVariants,
    'distinctSessions': distinctSessions,
    'streak': streak,
    'dueAt': dueAt?.toIso8601String(),
    'state': state.name,
    'retention': retention.name,
    'retentionChecks': retentionChecks,
    'errorFootprints': errorFootprints,
  };

  factory ConceptSkillPerformance.fromJson(Map<String, dynamic> json) {
    PerformanceState parseState(String? value) =>
        PerformanceState.values.firstWhere(
          (item) => item.name == value,
          orElse: () => PerformanceState.learning,
        );
    RetentionState parseRetention(String? value) =>
        RetentionState.values.firstWhere(
          (item) => item.name == value,
          orElse: () => RetentionState.pending,
        );
    return ConceptSkillPerformance(
      conceptId: json['conceptId'],
      skillId: json['skillId'],
      attempts: json['attempts'] ?? 0,
      correct: json['correct'] ?? 0,
      noRecall: json['noRecall'] ?? 0,
      timeouts: json['timeouts'] ?? 0,
      recentAccuracy: (json['recentAccuracy'] as num?)?.toDouble() ?? 0,
      historicalAccuracy: (json['historicalAccuracy'] as num?)?.toDouble() ?? 0,
      medianCorrectMs: (json['medianCorrectMs'] as num?)?.toDouble(),
      lastExposure: json['lastExposure'] == null
          ? null
          : DateTime.parse(json['lastExposure']),
      lastError: json['lastError'] == null
          ? null
          : DateTime.parse(json['lastError']),
      distinctVariants: json['distinctVariants'] ?? 0,
      distinctSessions: json['distinctSessions'] ?? 0,
      streak: json['streak'] ?? 0,
      dueAt: json['dueAt'] == null ? null : DateTime.parse(json['dueAt']),
      state: parseState(json['state']),
      retention: parseRetention(json['retention']),
      retentionChecks: json['retentionChecks'] ?? 0,
      errorFootprints: Map<String, int>.from(json['errorFootprints'] ?? {}),
    );
  }

  static ConceptSkillPerformance _fromAttempts(
    List<Attempt> all,
    DateTime now,
    LearningPolicy policy,
  ) {
    final ordered = [...all]..sort((a, b) => a.at.compareTo(b.at));
    final recent = ordered.reversed.take(policy.recentWindow).toList();
    Iterable<Attempt> valid(Iterable<Attempt> xs) =>
        xs.where((a) => !a.timedOut);
    final allValid = valid(ordered).toList();
    final recentValid = valid(recent).toList();
    double accuracy(List<Attempt> xs) =>
        xs.isEmpty ? 0.0 : xs.where((a) => a.correct).length / xs.length;
    final times =
        allValid
            .where((a) => a.correct && a.elapsedMs != null)
            .map((a) => a.elapsedMs!)
            .toList()
          ..sort();
    final median = times.isEmpty
        ? null
        : times.length.isOdd
        ? times[times.length ~/ 2].toDouble()
        : (times[times.length ~/ 2 - 1] + times[times.length ~/ 2]) / 2;
    final correct = allValid.where((a) => a.correct).length;
    final recentAccuracy = accuracy(recentValid);
    final errors = ordered.where((a) => !a.correct).toList();
    final errorFootprints = <String, int>{};
    for (final attempt in ordered) {
      final tag = attempt.errorTag;
      if (tag != null) {
        errorFootprints[tag] = (errorFootprints[tag] ?? 0) + 1;
      }
    }
    final variants = ordered
        .map((a) => a.question.variantFingerprint ?? a.question.id)
        .toSet()
        .length;
    final distinctSessions = ordered.map((a) => a.sessionId).toSet().length;
    final timedCorrect = allValid
        .where((a) => a.correct && a.elapsedMs != null)
        .toList();
    final accuracyOnly = ordered.first.question.moduleId == 'pharmacology';
    final withinTarget = accuracyOnly
        ? 1.0
        : timedCorrect.isEmpty
        ? 0.0
        : timedCorrect
                  .where((a) => a.elapsedMs! <= a.responseTargetMs(policy))
                  .length /
              timedCorrect.length;
    final masteryEvidence =
        allValid.length >= policy.minMasteryAttempts &&
        recentAccuracy >= policy.masteryAccuracyCutoff &&
        variants >= policy.minMasteryVariants &&
        distinctSessions >= policy.minMasterySessions;
    final baseState =
        allValid.length < policy.minMasteryAttempts ||
            recentAccuracy < policy.learningAccuracyCutoff
        ? PerformanceState.learning
        : recentAccuracy < policy.masteryAccuracyCutoff || !masteryEvidence
        ? PerformanceState.acquisition
        : recentAccuracy >= policy.automatedAccuracyCutoff &&
              (accuracyOnly || withinTarget >= policy.automatedWithinTarget)
        ? PerformanceState.automated
        : PerformanceState.mastered;
    var delayedCorrect = false;
    var delayedFailure = false;
    var retentionChecks = 0;
    for (var i = 1; i < ordered.length; i++) {
      final gap = ordered[i].at.difference(ordered[i - 1].at);
      if (gap < Duration(days: policy.retentionGapDays) ||
          ordered[i].timedOut) {
        continue;
      }
      retentionChecks++;
      if (ordered[i].correct) {
        delayedCorrect = true;
      } else {
        delayedFailure = true;
      }
    }
    final retention = delayedFailure
        ? RetentionState.needsReview
        : delayedCorrect
        ? RetentionState.confirmed
        : RetentionState.pending;
    final state =
        baseState == PerformanceState.automated &&
            retention == RetentionState.confirmed
        ? PerformanceState.consolidated
        : baseState;
    return ConceptSkillPerformance(
      conceptId: ordered.first.question.conceptId,
      skillId: ordered.first.question.skillId,
      attempts: all.length,
      correct: correct,
      noRecall: ordered.where((a) => a.reason == 'no_recall').length,
      timeouts: ordered.where((a) => a.timedOut).length,
      recentAccuracy: recentAccuracy,
      historicalAccuracy: accuracy(allValid),
      medianCorrectMs: median,
      lastExposure: ordered.last.at,
      lastError: errors.isEmpty ? null : errors.last.at,
      distinctVariants: variants,
      distinctSessions: distinctSessions,
      streak: ordered.reversed.takeWhile((a) => a.correct).length,
      dueAt:
          ordered.last.dueAt ??
          ordered.last.at.add(Duration(days: policy.spacingDaysFor(0))),
      state: state,
      retention: retention,
      retentionChecks: retentionChecks,
      errorFootprints: Map.unmodifiable(errorFootprints),
    );
  }
}

/// Formats a laboratory value for the learner-facing UI.
///
/// `maxDecimals` is intentionally opt-in: editorial reference limits keep
/// their stored precision, while generated variants can be rounded to a
/// clinically readable precision before they are shown or evaluated.
String number(num value, {int? maxDecimals}) {
  var raw = maxDecimals == null
      ? value.toString()
      : value.toDouble().toStringAsFixed(maxDecimals);
  if (raw.contains('.')) {
    raw = raw.replaceFirst(RegExp(r'0+$'), '');
    raw = raw.replaceFirst(RegExp(r'\.$'), '');
  }
  if (raw.endsWith('.0')) raw = raw.substring(0, raw.length - 2);
  final negative = raw.startsWith('-');
  if (negative) raw = raw.substring(1);
  final parts = raw.split('.');
  var integer = parts.first;
  if (integer.length > 4) {
    final grouped = StringBuffer();
    for (var i = 0; i < integer.length; i++) {
      if (i > 0 && (integer.length - i) % 3 == 0) grouped.write('.');
      grouped.write(integer[i]);
    }
    integer = grouped.toString();
  }
  final decimal = parts.length > 1 ? ',${parts.sublist(1).join()}' : '';
  return '${negative ? '-' : ''}$integer$decimal';
}

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 32)}';

class Question {
  final String id,
      templateId,
      conceptId,
      topic,
      version,
      title,
      prompt,
      context,
      reference,
      explanation;
  final int level;
  final List<String> options, sources;
  final String answer;
  final List<String> correctAnswers;
  final String moduleId;

  /// Presentation metadata kept with the question so historical attempts
  /// remain readable after the content bank evolves.
  final String presentationKind;
  final String population;

  /// Referencia editorial que resolvió esta presentación. Es opcional para
  /// snapshots históricos del banco anterior.
  final String? referenceId;
  final String? referenceVersion;
  final String? referenceContext;

  /// Optional source information for imported question banks. Kept in the
  /// question snapshot so sessions and attempts remain traceable.
  final Map<String, dynamic>? sourceMetadata;
  final String? patternCategory;
  final String skillId;
  final String? variantFingerprint;
  final double? boundaryDistance;
  final String? inputUnit;
  final List<String> inputLabels;
  final List<double> numericAnswer;
  const Question({
    required this.id,
    required this.templateId,
    required this.conceptId,
    required this.topic,
    required this.version,
    required this.title,
    required this.prompt,
    required this.context,
    required this.reference,
    required this.explanation,
    required this.level,
    required this.options,
    required this.sources,
    required this.answer,
    this.correctAnswers = const [],
    this.moduleId = 'laboratory',
    this.presentationKind = 'number',
    this.population = 'Adulto',
    this.referenceId,
    this.referenceVersion,
    this.referenceContext,
    this.sourceMetadata,
    this.patternCategory,
    this.skillId = 'classification',
    this.variantFingerprint,
    this.boundaryDistance,
    this.inputUnit,
    this.inputLabels = const [],
    this.numericAnswer = const [],
  });
  Map<String, dynamic> toJson() => {
    'id': id,
    'templateId': templateId,
    'conceptId': conceptId,
    'topic': topic,
    'version': version,
    'title': title,
    'prompt': prompt,
    'context': context,
    'reference': reference,
    'explanation': explanation,
    'level': level,
    'options': options,
    'sources': sources,
    'answer': answer,
    'correctAnswers': correctAnswers,
    'moduleId': moduleId,
    'presentationKind': presentationKind,
    'population': population,
    'referenceId': referenceId,
    'referenceVersion': referenceVersion,
    'referenceContext': referenceContext,
    'sourceMetadata': sourceMetadata,
    'patternCategory': patternCategory,
    'skillId': skillId,
    'variantFingerprint': variantFingerprint,
    'boundaryDistance': boundaryDistance,
    'inputUnit': inputUnit,
    'inputLabels': inputLabels,
    'numericAnswer': numericAnswer,
  };
  factory Question.fromJson(Map<String, dynamic> j) => Question(
    id: j['id'],
    templateId: j['templateId'],
    conceptId: j['conceptId'],
    topic: j['topic'],
    version: j['version'],
    title: j['title'],
    prompt: j['prompt'],
    context: j['context'],
    reference: j['reference'],
    explanation: j['explanation'],
    level: j['level'],
    options: List<String>.from(j['options']),
    sources: List<String>.from(j['sources']),
    answer: j['answer'],
    correctAnswers: List<String>.from(j['correctAnswers'] ?? const []),
    moduleId: j['moduleId'] ?? 'laboratory',
    presentationKind: j['presentationKind'] ?? 'number',
    population: j['population'] ?? 'Adulto',
    referenceId: j['referenceId'],
    referenceVersion: j['referenceVersion'],
    referenceContext: j['referenceContext'],
    sourceMetadata: j['sourceMetadata'] == null
        ? null
        : Map<String, dynamic>.from(j['sourceMetadata'] as Map),
    patternCategory: j['patternCategory'],
    skillId: j['skillId'] ?? 'classification',
    variantFingerprint: j['variantFingerprint'],
    boundaryDistance: (j['boundaryDistance'] as num?)?.toDouble(),
    inputUnit: j['inputUnit'],
    inputLabels: List<String>.from(j['inputLabels'] ?? const []),
    numericAnswer: List<double>.from(
      (j['numericAnswer'] ?? const []).map(
        (value) => (value as num).toDouble(),
      ),
    ),
  );
}

class Attempt {
  final String id, sessionId, mode;
  final String sessionOrigin;
  final Question question;
  final String? selected;
  final int? elapsedMs;
  final bool timedOut;
  final DateTime at;
  final double masteryBefore, masteryAfter;
  final String reason;
  final String? errorTag;
  final String? originAttemptId;
  final String? confidence;
  final String? policyVersion;
  final bool? evaluatedCorrect;
  final DateTime? dueAt;
  final int spacingStep;
  final int? scoreTenths;
  final int scorePoints;
  final double scoreMultiplier;
  final int scoreStreak;
  final double partialCredit;
  final List<String> selectedOptions;
  bool get correct =>
      evaluatedCorrect ?? (!timedOut && selected == question.answer);
  int responseTargetMs(LearningPolicy policy) =>
      questionResponseTargetMs(question, policy);

  bool get slow =>
      correct &&
      elapsedMs != null &&
      elapsedMs! > responseTargetMs(LearningPolicy.defaults);
  bool isSlow(LearningPolicy policy) =>
      question.moduleId != 'pharmacology' &&
      correct &&
      elapsedMs != null &&
      elapsedMs! > responseTargetMs(policy);
  const Attempt({
    required this.id,
    required this.sessionId,
    required this.mode,
    this.sessionOrigin = 'adaptive',
    required this.question,
    required this.selected,
    required this.elapsedMs,
    required this.timedOut,
    required this.at,
    required this.masteryBefore,
    required this.masteryAfter,
    this.reason = 'answer',
    this.errorTag,
    this.originAttemptId,
    this.confidence,
    this.policyVersion,
    this.evaluatedCorrect,
    this.dueAt,
    this.spacingStep = 0,
    this.scoreTenths,
    this.scorePoints = 0,
    this.scoreMultiplier = 1,
    this.scoreStreak = 0,
    this.partialCredit = 0,
    this.selectedOptions = const [],
  });
  Map<String, dynamic> toJson() => {
    'id': id,
    'sessionId': sessionId,
    'mode': mode,
    'sessionOrigin': sessionOrigin,
    'question': question.toJson(),
    'selected': selected,
    'elapsedMs': elapsedMs,
    'timedOut': timedOut,
    'at': at.toIso8601String(),
    'masteryBefore': masteryBefore,
    'masteryAfter': masteryAfter,
    'reason': reason,
    'errorTag': errorTag,
    'originAttemptId': originAttemptId,
    'confidence': confidence,
    'policyVersion': policyVersion,
    'evaluatedCorrect': evaluatedCorrect,
    'dueAt': dueAt?.toIso8601String(),
    'spacingStep': spacingStep,
    'scoreTenths': scoreTenths,
    'scorePoints': scorePoints,
    'scoreMultiplier': scoreMultiplier,
    'scoreStreak': scoreStreak,
    'partialCredit': partialCredit,
    'selectedOptions': selectedOptions,
  };
  factory Attempt.fromJson(Map<String, dynamic> j) => Attempt(
    id: j['id'],
    sessionId: j['sessionId'],
    mode: j['mode'],
    sessionOrigin:
        j['sessionOrigin'] ??
        (j['mode'] == 'manual' || j['mode'] == 'review'
            ? 'manual'
            : 'adaptive'),
    question: Question.fromJson(j['question']),
    selected: j['selected'],
    elapsedMs: j['elapsedMs'],
    timedOut: j['timedOut'],
    at: DateTime.parse(j['at']),
    masteryBefore: (j['masteryBefore'] as num).toDouble(),
    masteryAfter: (j['masteryAfter'] as num).toDouble(),
    reason: j['reason'] ?? ((j['timedOut'] ?? false) ? 'timeout' : 'answer'),
    errorTag: j['errorTag'],
    originAttemptId: j['originAttemptId'],
    confidence: j['confidence'],
    policyVersion: j['policyVersion'],
    evaluatedCorrect: j['evaluatedCorrect'],
    dueAt: j['dueAt'] == null ? null : DateTime.parse(j['dueAt']),
    spacingStep: j['spacingStep'] ?? 0,
    scoreTenths: j['scoreTenths'],
    scorePoints: (j['scorePoints'] as num?)?.toInt() ?? 0,
    scoreMultiplier: (j['scoreMultiplier'] as num?)?.toDouble() ?? 1,
    scoreStreak: (j['scoreStreak'] as num?)?.toInt() ?? 0,
    partialCredit: (j['partialCredit'] as num?)?.toDouble() ?? 0,
    selectedOptions: List<String>.from(j['selectedOptions'] ?? const []),
  );
  Attempt copy({String? confidence}) => Attempt(
    id: id,
    sessionId: sessionId,
    mode: mode,
    sessionOrigin: sessionOrigin,
    question: question,
    selected: selected,
    elapsedMs: elapsedMs,
    timedOut: timedOut,
    at: at,
    masteryBefore: masteryBefore,
    masteryAfter: masteryAfter,
    reason: reason,
    errorTag: errorTag,
    originAttemptId: originAttemptId,
    confidence: confidence ?? this.confidence,
    policyVersion: policyVersion,
    evaluatedCorrect: evaluatedCorrect,
    dueAt: dueAt,
    spacingStep: spacingStep,
    scoreTenths: scoreTenths,
    scorePoints: scorePoints,
    scoreMultiplier: scoreMultiplier,
    scoreStreak: scoreStreak,
    partialCredit: partialCredit,
    selectedOptions: selectedOptions,
  );
}

/// Clasificación conservadora: solo etiqueta una dificultad cuando la
/// presentación permite sostenerla. No intenta adivinar unidades o contexto
/// si la pregunta nunca los evaluó de forma independiente.
String? errorFootprintFor(
  Question question, {
  required String reason,
  required bool correct,
  required bool timedOut,
  required String? selected,
  required int? elapsedMs,
  LearningPolicy policy = LearningPolicy.defaults,
}) {
  if (timedOut) return 'speed';
  if (reason == 'no_recall') return 'retrieval';
  if (question.moduleId == 'pharmacology') {
    if (correct) return null;
    return question.skillId == 'dose_recognition' ||
            question.skillId == 'dose_entry'
        ? 'dose'
        : 'treatment';
  }
  if (correct) {
    return elapsedMs != null &&
            elapsedMs > questionResponseTargetMs(question, policy)
        ? 'speed'
        : null;
  }
  if (question.skillId == 'context_interpretation') return 'context';
  if (question.skillId == 'boundary_discrimination') {
    return 'boundary';
  }
  if (question.presentationKind == 'pattern' ||
      question.skillId == 'relation' ||
      question.skillId == 'report_reading') {
    return 'relation';
  }
  if (question.skillId == 'integration') return 'integration';
  if (question.presentationKind == 'range') return 'retrieval';
  final answerDirection = _directionOf(question.answer);
  final selectedDirection = _directionOf(selected);
  if (answerDirection != null &&
      selectedDirection != null &&
      answerDirection != selectedDirection) {
    return 'direction';
  }
  return 'classification';
}

String? _directionOf(String? value) {
  if (value == null) return null;
  final lower = value.toLowerCase();
  if (lower.contains('bajo') ||
      lower.contains('hipo') ||
      lower.contains('disminuid') ||
      lower.contains('indirecta')) {
    return 'low';
  }
  if (lower.contains('alto') ||
      lower.contains('hiper') ||
      lower.contains('elevad') ||
      lower.contains('aumentad') ||
      lower.contains('directa')) {
    return 'high';
  }
  return null;
}

class ReviewFlag {
  final String id,
      taskId,
      conceptId,
      skillId,
      prompt,
      options,
      consideredAnswer;
  final String? userAnswer, note;
  final String? templateId, correctionRevision;
  final int level;
  final int? elapsedMs;
  final DateTime at;
  final String reason, contentVersion, status;
  const ReviewFlag({
    required this.id,
    required this.taskId,
    required this.conceptId,
    required this.skillId,
    required this.prompt,
    required this.options,
    required this.consideredAnswer,
    required this.userAnswer,
    required this.note,
    this.templateId,
    this.correctionRevision,
    required this.level,
    required this.elapsedMs,
    required this.at,
    required this.reason,
    required this.contentVersion,
    this.status = 'pending',
  });
  Map<String, dynamic> toJson() => {
    'id': id,
    'taskId': taskId,
    'conceptId': conceptId,
    'skillId': skillId,
    'prompt': prompt,
    'options': options,
    'consideredAnswer': consideredAnswer,
    'userAnswer': userAnswer,
    'note': note,
    'templateId': templateId,
    'correctionRevision': correctionRevision,
    'level': level,
    'elapsedMs': elapsedMs,
    'at': at.toIso8601String(),
    'reason': reason,
    'contentVersion': contentVersion,
    'status': status,
  };
  factory ReviewFlag.fromJson(Map<String, dynamic> j) => ReviewFlag(
    id: j['id'],
    taskId: j['taskId'],
    conceptId: j['conceptId'],
    skillId: j['skillId'],
    prompt: j['prompt'],
    options: j['options'],
    consideredAnswer: j['consideredAnswer'],
    userAnswer: j['userAnswer'],
    note: j['note'],
    templateId: j['templateId'],
    correctionRevision: j['correctionRevision'],
    level: j['level'],
    elapsedMs: j['elapsedMs'],
    at: DateTime.parse(j['at']),
    reason: j['reason'],
    contentVersion: j['contentVersion'],
    status: j['status'] ?? 'pending',
  );
  ReviewFlag copy({String? status}) => ReviewFlag(
    id: id,
    taskId: taskId,
    conceptId: conceptId,
    skillId: skillId,
    prompt: prompt,
    options: options,
    consideredAnswer: consideredAnswer,
    userAnswer: userAnswer,
    note: note,
    templateId: templateId,
    correctionRevision: correctionRevision,
    level: level,
    elapsedMs: elapsedMs,
    at: at,
    reason: reason,
    contentVersion: contentVersion,
    status: status ?? this.status,
  );
}

class StudySession {
  final String id, mode;
  final String moduleId;
  final String? topic;
  final List<String> topics;
  final List<String> concepts;
  final int? level;
  final int limit, lives;
  final int? remainingPracticeMs;
  final double zombieFactor;
  final bool completed;
  final Question question;
  final List<Attempt> attempts;
  final List<String> selectedOptions;
  final String phase;
  final String? originSessionId;
  final List<String> reviewQueue;
  final List<String> reviewOriginQueue;
  final String? currentOriginAttemptId;
  final String sessionOrigin;
  final String purpose;
  final String? performanceFilter;
  final String? selectionReason;
  final String? policyVersion;
  final String? scorePolicyVersion;
  final String? scoreQuestionId;
  final DateTime? scoreQuestionStartedAt;
  final DateTime? completedAt;
  final String? completionReason;
  final String? storyWorldId;
  final String? storyStageId;
  final String? storyConfigurationVersion;
  final StoryCombatState? storyCombat;

  /// Highest cumulative clinical-priority group included in this session.
  /// Null is preserved for sessions created before priority groups existed.
  final int? clinicalPriorityLevel;
  const StudySession({
    required this.id,
    required this.mode,
    this.moduleId = 'laboratory',
    this.topic,
    this.topics = const [],
    this.concepts = const [],
    this.level,
    required this.limit,
    this.remainingPracticeMs,
    this.lives = 3,
    this.zombieFactor = 2,
    this.completed = false,
    required this.question,
    this.attempts = const [],
    this.selectedOptions = const [],
    this.phase = 'practice',
    this.originSessionId,
    this.reviewQueue = const [],
    this.reviewOriginQueue = const [],
    this.currentOriginAttemptId,
    this.sessionOrigin = 'adaptive',
    this.purpose = 'practice',
    this.performanceFilter,
    this.selectionReason,
    this.policyVersion,
    this.scorePolicyVersion,
    this.scoreQuestionId,
    this.scoreQuestionStartedAt,
    this.completedAt,
    this.completionReason,
    this.storyWorldId,
    this.storyStageId,
    this.storyConfigurationVersion,
    this.storyCombat,
    this.clinicalPriorityLevel,
  });
  bool get answered =>
      attempts.isNotEmpty && attempts.last.question.id == question.id;
  bool get finished => purpose == 'story'
      ? (storyCombat?.cleared ?? false) || (storyCombat?.defeated ?? false)
      : attempts.length >= limit ||
            remainingPracticeMs == 0 ||
            (mode == 'zombie' && lives <= 0);
  bool get preparing => phase == 'preparation';
  int get correct => attempts.where((a) => a.correct).length;
  int get partial =>
      attempts.where((a) => a.partialCredit > 0 && !a.correct).length;
  int get errors => attempts.length - correct - partial;
  int get streak {
    var n = 0;
    for (final a in attempts.reversed) {
      if (!a.correct) break;
      n++;
    }
    return n;
  }

  int get bestStreak {
    var n = 0, best = 0;
    for (final a in attempts) {
      n = a.correct ? n + 1 : 0;
      best = max(n, best);
    }
    return best;
  }

  int get sessionScore => attempts.fold(0, (sum, a) => sum + a.scorePoints);
  int get currentScoreStreak =>
      attempts.isEmpty ? 0 : attempts.last.scoreStreak;
  bool get scoreEnabled => scorePolicyVersion != null;

  StudySession copy({
    String? moduleId,
    Question? question,
    List<Attempt>? attempts,
    List<String>? selectedOptions,
    int? lives,
    double? zombieFactor,
    bool? completed,
    String? phase,
    String? originSessionId,
    List<String>? reviewQueue,
    List<String>? reviewOriginQueue,
    String? currentOriginAttemptId,
    String? sessionOrigin,
    String? purpose,
    List<String>? topics,
    List<String>? concepts,
    String? performanceFilter,
    String? selectionReason,
    String? policyVersion,
    String? scorePolicyVersion,
    String? scoreQuestionId,
    DateTime? scoreQuestionStartedAt,
    int? remainingPracticeMs,
    DateTime? completedAt,
    String? completionReason,
    String? storyWorldId,
    String? storyStageId,
    String? storyConfigurationVersion,
    StoryCombatState? storyCombat,
    int? clinicalPriorityLevel,
    bool resetScoreQuestion = false,
  }) => StudySession(
    id: id,
    mode: mode,
    moduleId: moduleId ?? this.moduleId,
    topic: topic,
    topics: topics ?? this.topics,
    concepts: concepts ?? this.concepts,
    level: level,
    limit: limit,
    lives: lives ?? this.lives,
    zombieFactor: zombieFactor ?? this.zombieFactor,
    completed: completed ?? this.completed,
    question: question ?? this.question,
    attempts: attempts ?? this.attempts,
    selectedOptions: selectedOptions ?? this.selectedOptions,
    phase: phase ?? this.phase,
    originSessionId: originSessionId ?? this.originSessionId,
    reviewQueue: reviewQueue ?? this.reviewQueue,
    reviewOriginQueue: reviewOriginQueue ?? this.reviewOriginQueue,
    currentOriginAttemptId:
        currentOriginAttemptId ?? this.currentOriginAttemptId,
    sessionOrigin: sessionOrigin ?? this.sessionOrigin,
    purpose: purpose ?? this.purpose,
    performanceFilter: performanceFilter ?? this.performanceFilter,
    selectionReason: selectionReason ?? this.selectionReason,
    policyVersion: policyVersion ?? this.policyVersion,
    scorePolicyVersion: scorePolicyVersion ?? this.scorePolicyVersion,
    scoreQuestionId: resetScoreQuestion
        ? null
        : scoreQuestionId ?? this.scoreQuestionId,
    scoreQuestionStartedAt: resetScoreQuestion
        ? null
        : scoreQuestionStartedAt ?? this.scoreQuestionStartedAt,
    remainingPracticeMs: remainingPracticeMs ?? this.remainingPracticeMs,
    completedAt: completedAt ?? this.completedAt,
    completionReason: completionReason ?? this.completionReason,
    storyWorldId: storyWorldId ?? this.storyWorldId,
    storyStageId: storyStageId ?? this.storyStageId,
    storyConfigurationVersion:
        storyConfigurationVersion ?? this.storyConfigurationVersion,
    storyCombat: storyCombat ?? this.storyCombat,
    clinicalPriorityLevel: clinicalPriorityLevel ?? this.clinicalPriorityLevel,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'mode': mode,
    'moduleId': moduleId,
    'topic': topic,
    'topics': topics,
    'concepts': concepts,
    'level': level,
    'limit': limit,
    'lives': lives,
    'zombieFactor': zombieFactor,
    'completed': completed,
    'question': question.toJson(),
    'attempts': attempts.map((a) => a.toJson()).toList(),
    'selectedOptions': selectedOptions,
    'phase': phase,
    'originSessionId': originSessionId,
    'reviewQueue': reviewQueue,
    'reviewOriginQueue': reviewOriginQueue,
    'currentOriginAttemptId': currentOriginAttemptId,
    'sessionOrigin': sessionOrigin,
    'purpose': purpose,
    'performanceFilter': performanceFilter,
    'selectionReason': selectionReason,
    'policyVersion': policyVersion,
    'scorePolicyVersion': scorePolicyVersion,
    'scoreQuestionId': scoreQuestionId,
    'scoreQuestionStartedAt': scoreQuestionStartedAt?.toIso8601String(),
    'remainingPracticeMs': remainingPracticeMs,
    'completedAt': completedAt?.toIso8601String(),
    'completionReason': completionReason,
    'storyWorldId': storyWorldId,
    'storyStageId': storyStageId,
    'storyConfigurationVersion': storyConfigurationVersion,
    'storyCombat': storyCombat?.toJson(),
    'clinicalPriorityLevel': clinicalPriorityLevel,
  };
  factory StudySession.fromJson(Map<String, dynamic> j) => StudySession(
    id: j['id'],
    mode: j['mode'],
    moduleId: j['moduleId'] ?? 'laboratory',
    topic: j['topic'],
    topics: List<String>.from(j['topics'] ?? const []),
    concepts: List<String>.from(j['concepts'] ?? const []),
    level: j['level'],
    limit: j['limit'],
    lives: j['lives'],
    zombieFactor: (j['zombieFactor'] as num).toDouble(),
    completed: j['completed'],
    remainingPracticeMs: j['remainingPracticeMs'] as int?,
    question: Question.fromJson(j['question']),
    attempts: (j['attempts'] as List).map((a) => Attempt.fromJson(a)).toList(),
    selectedOptions: List<String>.from(j['selectedOptions'] ?? const []),
    phase: j['phase'] ?? 'practice',
    originSessionId: j['originSessionId'],
    reviewQueue: List<String>.from(j['reviewQueue'] ?? const []),
    reviewOriginQueue: List<String>.from(j['reviewOriginQueue'] ?? const []),
    currentOriginAttemptId: j['currentOriginAttemptId'],
    sessionOrigin: j['sessionOrigin'] ?? 'adaptive',
    purpose: j['purpose'] ?? 'practice',
    performanceFilter: j['performanceFilter'],
    selectionReason: j['selectionReason'],
    policyVersion: j['policyVersion'],
    scorePolicyVersion: j['scorePolicyVersion'],
    scoreQuestionId: j['scoreQuestionId'],
    scoreQuestionStartedAt: j['scoreQuestionStartedAt'] == null
        ? null
        : DateTime.parse(j['scoreQuestionStartedAt']),
    completedAt: j['completedAt'] == null
        ? null
        : DateTime.parse(j['completedAt']),
    completionReason: j['completionReason'],
    storyWorldId: j['storyWorldId'],
    storyStageId: j['storyStageId'],
    storyConfigurationVersion: j['storyConfigurationVersion'],
    storyCombat: j['storyCombat'] == null
        ? null
        : StoryCombatState.fromJson(
            Map<String, dynamic>.from(j['storyCombat'] as Map),
          ),
    clinicalPriorityLevel: j['clinicalPriorityLevel'] as int?,
  );
}

class PersonalScoreRecord {
  final String sessionId;
  final int score;
  final DateTime completedAt;
  final int level;
  final String mode;
  final int questionLimit;
  final int answeredCount;
  final String scorePolicyVersion;

  const PersonalScoreRecord({
    required this.sessionId,
    required this.score,
    required this.completedAt,
    required this.level,
    required this.mode,
    required this.questionLimit,
    required this.answeredCount,
    required this.scorePolicyVersion,
  });

  String get categoryKey => '$level|$mode|$questionLimit';
  static int compare(PersonalScoreRecord a, PersonalScoreRecord b) {
    final scoreOrder = b.score.compareTo(a.score);
    if (scoreOrder != 0) return scoreOrder;
    final dateOrder = a.completedAt.compareTo(b.completedAt);
    return dateOrder != 0 ? dateOrder : a.sessionId.compareTo(b.sessionId);
  }
}

double? medianTime(Iterable<Attempt> attempts) {
  final values =
      attempts
          .where((a) => a.correct && a.elapsedMs != null)
          .map((a) => a.elapsedMs!)
          .toList()
        ..sort();
  if (values.isEmpty) return null;
  final mid = values.length ~/ 2;
  return values.length.isOdd
      ? values[mid] / 1000
      : (values[mid - 1] + values[mid]) / 2000;
}

double mastery(
  Iterable<Attempt> attempts, {
  LearningPolicy policy = LearningPolicy.defaults,
}) {
  final recent = attempts.toList().reversed.take(policy.recentWindow).toList();
  return recent.isEmpty
      ? 0
      : recent.where((a) => a.correct).length / recent.length;
}

int recommendedLevel(
  List<Attempt> attempts, {
  String? topic,
  LearningPolicy policy = LearningPolicy.defaults,
}) {
  var level = LearningLevels.interpretation;
  while (level < LearningLevels.normalRangeRecall) {
    final recent = attempts
        .where(
          (a) =>
              a.mode != 'zombie' &&
              a.question.level == level &&
              (topic == null || a.question.topic == topic),
        )
        .toList()
        .reversed
        .take(policy.recentWindow)
        .toList();
    if (recent.length < policy.recentWindow ||
        recent.map((a) => a.sessionId).toSet().length < 2 ||
        mastery(recent, policy: policy) < policy.masteryAccuracyCutoff) {
      break;
    }
    level++;
  }
  return level;
}
