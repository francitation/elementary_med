/// Reglas operativas del aprendizaje adaptativo.
///
/// Son defaults de producto, no umbrales clínicos ni una certificación de
/// competencia. Mantenerlas en un objeto versionado permite calibrarlas con
/// datos del piloto sin repartir números mágicos por toda la app.
class LearningPolicy {
  final String version;
  final int recentWindow;
  final double learningAccuracyCutoff;
  final double masteryAccuracyCutoff;
  final double automatedAccuracyCutoff;
  final double automatedWithinTarget;
  final int minMasteryAttempts;
  final int minMasteryVariants;
  final int minMasterySessions;
  final int retentionGapDays;
  final List<int> spacingDays;
  final int correctionGapMin;
  final int correctionGapMax;
  final int recheckGapMin;
  final int recheckGapMax;
  final Map<int, int> responseTargetMs;
  final double newItemWeight;
  final double wrongWeight;
  final double noRecallWeight;
  final double timeoutWeight;
  final double highConfidenceErrorWeight;
  final double accuracyWeight;
  final double slowWeight;
  final double dueWeight;
  final double sparseWeight;
  final double ageWeight;

  const LearningPolicy({
    required this.version,
    required this.recentWindow,
    required this.learningAccuracyCutoff,
    required this.masteryAccuracyCutoff,
    required this.automatedAccuracyCutoff,
    required this.automatedWithinTarget,
    required this.minMasteryAttempts,
    required this.minMasteryVariants,
    required this.minMasterySessions,
    required this.retentionGapDays,
    required this.spacingDays,
    required this.correctionGapMin,
    required this.correctionGapMax,
    required this.recheckGapMin,
    required this.recheckGapMax,
    required this.responseTargetMs,
    required this.newItemWeight,
    required this.wrongWeight,
    required this.noRecallWeight,
    required this.timeoutWeight,
    required this.highConfidenceErrorWeight,
    required this.accuracyWeight,
    required this.slowWeight,
    required this.dueWeight,
    required this.sparseWeight,
    required this.ageWeight,
  });

  static const defaults = LearningPolicy(
    version: '2026-09-23.level-order-1',
    recentWindow: 20,
    learningAccuracyCutoff: .80,
    masteryAccuracyCutoff: .90,
    automatedAccuracyCutoff: .95,
    automatedWithinTarget: .80,
    minMasteryAttempts: 10,
    minMasteryVariants: 3,
    minMasterySessions: 2,
    retentionGapDays: 7,
    spacingDays: [1, 3, 7, 14, 30],
    correctionGapMin: 2,
    correctionGapMax: 4,
    recheckGapMin: 8,
    recheckGapMax: 12,
    responseTargetMs: {1: 5000, 2: 6000, 3: 4000, 4: 8000, 5: 10000, 6: 12000},
    newItemWeight: 3,
    wrongWeight: 5,
    noRecallWeight: 2,
    timeoutWeight: 1,
    highConfidenceErrorWeight: 6,
    accuracyWeight: 4,
    slowWeight: 3,
    dueWeight: 4,
    sparseWeight: 2,
    ageWeight: 1,
  );

  int targetMsFor(int level) => responseTargetMs[level] ?? 10000;

  /// Serialización de la política local. Los valores son parámetros de
  /// producto, por lo que deben poder auditarse y restaurarse sin depender de
  /// la versión actual del código.
  Map<String, dynamic> toJson() => {
    'version': version,
    'recentWindow': recentWindow,
    'learningAccuracyCutoff': learningAccuracyCutoff,
    'masteryAccuracyCutoff': masteryAccuracyCutoff,
    'automatedAccuracyCutoff': automatedAccuracyCutoff,
    'automatedWithinTarget': automatedWithinTarget,
    'minMasteryAttempts': minMasteryAttempts,
    'minMasteryVariants': minMasteryVariants,
    'minMasterySessions': minMasterySessions,
    'retentionGapDays': retentionGapDays,
    'spacingDays': spacingDays,
    'correctionGapMin': correctionGapMin,
    'correctionGapMax': correctionGapMax,
    'recheckGapMin': recheckGapMin,
    'recheckGapMax': recheckGapMax,
    'responseTargetMs': {
      for (final entry in responseTargetMs.entries)
        entry.key.toString(): entry.value,
    },
    'newItemWeight': newItemWeight,
    'wrongWeight': wrongWeight,
    'noRecallWeight': noRecallWeight,
    'timeoutWeight': timeoutWeight,
    'highConfidenceErrorWeight': highConfidenceErrorWeight,
    'accuracyWeight': accuracyWeight,
    'slowWeight': slowWeight,
    'dueWeight': dueWeight,
    'sparseWeight': sparseWeight,
    'ageWeight': ageWeight,
  };

  factory LearningPolicy.fromJson(Map<String, dynamic> json) {
    final defaults = LearningPolicy.defaults;
    final targets = <int, int>{};
    final rawTargets = json['responseTargetMs'];
    if (rawTargets is Map) {
      for (final entry in rawTargets.entries) {
        final key = int.tryParse(entry.key.toString());
        final value = (entry.value as num?)?.toInt();
        if (key != null && value != null && value > 0) targets[key] = value;
      }
    }
    double decimal(String key, double fallback) =>
        (json[key] as num?)?.toDouble() ?? fallback;
    int integer(String key, int fallback) =>
        (json[key] as num?)?.toInt() ?? fallback;
    final spacing = (json['spacingDays'] as List?)
        ?.whereType<num>()
        .map((value) => value.toInt())
        .where((value) => value > 0)
        .toList();
    final mergedTargets = <int, int>{...defaults.responseTargetMs, ...targets};
    return defaults.copyWith(
      version: json['version'] as String? ?? defaults.version,
      recentWindow: integer('recentWindow', defaults.recentWindow),
      learningAccuracyCutoff: decimal(
        'learningAccuracyCutoff',
        defaults.learningAccuracyCutoff,
      ),
      masteryAccuracyCutoff: decimal(
        'masteryAccuracyCutoff',
        defaults.masteryAccuracyCutoff,
      ),
      automatedAccuracyCutoff: decimal(
        'automatedAccuracyCutoff',
        defaults.automatedAccuracyCutoff,
      ),
      automatedWithinTarget: decimal(
        'automatedWithinTarget',
        defaults.automatedWithinTarget,
      ),
      minMasteryAttempts: integer(
        'minMasteryAttempts',
        defaults.minMasteryAttempts,
      ),
      minMasteryVariants: integer(
        'minMasteryVariants',
        defaults.minMasteryVariants,
      ),
      minMasterySessions: integer(
        'minMasterySessions',
        defaults.minMasterySessions,
      ),
      retentionGapDays: integer('retentionGapDays', defaults.retentionGapDays),
      spacingDays: spacing == null || spacing.isEmpty
          ? defaults.spacingDays
          : spacing,
      correctionGapMin: integer('correctionGapMin', defaults.correctionGapMin),
      correctionGapMax: integer('correctionGapMax', defaults.correctionGapMax),
      recheckGapMin: integer('recheckGapMin', defaults.recheckGapMin),
      recheckGapMax: integer('recheckGapMax', defaults.recheckGapMax),
      responseTargetMs: mergedTargets,
      newItemWeight: decimal('newItemWeight', defaults.newItemWeight),
      wrongWeight: decimal('wrongWeight', defaults.wrongWeight),
      noRecallWeight: decimal('noRecallWeight', defaults.noRecallWeight),
      timeoutWeight: decimal('timeoutWeight', defaults.timeoutWeight),
      highConfidenceErrorWeight: decimal(
        'highConfidenceErrorWeight',
        defaults.highConfidenceErrorWeight,
      ),
      accuracyWeight: decimal('accuracyWeight', defaults.accuracyWeight),
      slowWeight: decimal('slowWeight', defaults.slowWeight),
      dueWeight: decimal('dueWeight', defaults.dueWeight),
      sparseWeight: decimal('sparseWeight', defaults.sparseWeight),
      ageWeight: decimal('ageWeight', defaults.ageWeight),
    );
  }

  int spacingDaysFor(int step) {
    if (spacingDays.isEmpty) return 1;
    return spacingDays[step.clamp(0, spacingDays.length - 1)];
  }

  LearningPolicy copyWith({
    String? version,
    int? recentWindow,
    double? learningAccuracyCutoff,
    double? masteryAccuracyCutoff,
    double? automatedAccuracyCutoff,
    double? automatedWithinTarget,
    int? minMasteryAttempts,
    int? minMasteryVariants,
    int? minMasterySessions,
    int? retentionGapDays,
    List<int>? spacingDays,
    int? correctionGapMin,
    int? correctionGapMax,
    int? recheckGapMin,
    int? recheckGapMax,
    Map<int, int>? responseTargetMs,
    double? newItemWeight,
    double? wrongWeight,
    double? noRecallWeight,
    double? timeoutWeight,
    double? highConfidenceErrorWeight,
    double? accuracyWeight,
    double? slowWeight,
    double? dueWeight,
    double? sparseWeight,
    double? ageWeight,
  }) => LearningPolicy(
    version: version ?? this.version,
    recentWindow: recentWindow ?? this.recentWindow,
    learningAccuracyCutoff:
        learningAccuracyCutoff ?? this.learningAccuracyCutoff,
    masteryAccuracyCutoff: masteryAccuracyCutoff ?? this.masteryAccuracyCutoff,
    automatedAccuracyCutoff:
        automatedAccuracyCutoff ?? this.automatedAccuracyCutoff,
    automatedWithinTarget: automatedWithinTarget ?? this.automatedWithinTarget,
    minMasteryAttempts: minMasteryAttempts ?? this.minMasteryAttempts,
    minMasteryVariants: minMasteryVariants ?? this.minMasteryVariants,
    minMasterySessions: minMasterySessions ?? this.minMasterySessions,
    retentionGapDays: retentionGapDays ?? this.retentionGapDays,
    spacingDays: spacingDays ?? this.spacingDays,
    correctionGapMin: correctionGapMin ?? this.correctionGapMin,
    correctionGapMax: correctionGapMax ?? this.correctionGapMax,
    recheckGapMin: recheckGapMin ?? this.recheckGapMin,
    recheckGapMax: recheckGapMax ?? this.recheckGapMax,
    responseTargetMs: responseTargetMs ?? this.responseTargetMs,
    newItemWeight: newItemWeight ?? this.newItemWeight,
    wrongWeight: wrongWeight ?? this.wrongWeight,
    noRecallWeight: noRecallWeight ?? this.noRecallWeight,
    timeoutWeight: timeoutWeight ?? this.timeoutWeight,
    highConfidenceErrorWeight:
        highConfidenceErrorWeight ?? this.highConfidenceErrorWeight,
    accuracyWeight: accuracyWeight ?? this.accuracyWeight,
    slowWeight: slowWeight ?? this.slowWeight,
    dueWeight: dueWeight ?? this.dueWeight,
    sparseWeight: sparseWeight ?? this.sparseWeight,
    ageWeight: ageWeight ?? this.ageWeight,
  );
}
