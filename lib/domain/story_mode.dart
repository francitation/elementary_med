import 'dart:math';

class StoryWorldDefinition {
  final String id;
  final String title;
  final String subtitle;
  final String backgroundAsset;
  final String configurationVersion;
  final List<StoryStageDefinition> stages;

  const StoryWorldDefinition({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.backgroundAsset,
    required this.configurationVersion,
    required this.stages,
  });
}

class StoryStageDefinition {
  final String id;
  final int number;
  final String title;
  final String description;
  final List<String> concepts;
  final int waveSize;
  final int travelDurationMs;
  final int spawnIntervalMs;
  final int responseTargetMs;
  final int maxVisibleEnemies;
  final bool playable;
  final int openingDistinctConceptCount;

  const StoryStageDefinition({
    required this.id,
    required this.number,
    required this.title,
    required this.description,
    required this.concepts,
    required this.waveSize,
    required this.travelDurationMs,
    required this.spawnIntervalMs,
    required this.responseTargetMs,
    required this.maxVisibleEnemies,
    this.playable = false,
    this.openingDistinctConceptCount = 0,
  });

  Set<String>? nextOpeningConcepts(Iterable<String> seenConcepts) {
    if (openingDistinctConceptCount <= 0) return null;
    final seen = seenConcepts.toSet().intersection(concepts.toSet());
    if (seen.length >= openingDistinctConceptCount) return null;
    final remaining = concepts.where((concept) => !seen.contains(concept));
    return remaining.isEmpty ? null : remaining.toSet();
  }

  int starsFor({
    required bool waveCleared,
    required int remainingLives,
    required int correct,
    required int answered,
    required int fastCorrect,
  }) {
    if (!waveCleared || remainingLives <= 0 || answered == 0) return 0;
    final accuracy = correct / answered;
    if (accuracy < .70) return 0;
    if (accuracy < .90) return 1;
    return fastCorrect / correct >= .80 ? 3 : 2;
  }
}

class StoryStageProgress {
  final String worldId;
  final String stageId;
  final int bestStars;
  final DateTime? firstCompletedAt;

  const StoryStageProgress({
    required this.worldId,
    required this.stageId,
    required this.bestStars,
    this.firstCompletedAt,
  });

  Map<String, dynamic> toJson() => {
    'worldId': worldId,
    'stageId': stageId,
    'bestStars': bestStars,
    'firstCompletedAt': firstCompletedAt?.toUtc().toIso8601String(),
  };

  factory StoryStageProgress.fromJson(Map<String, dynamic> json) =>
      StoryStageProgress(
        worldId: json['worldId'] as String,
        stageId: json['stageId'] as String,
        bestStars: (json['bestStars'] as num?)?.toInt() ?? 0,
        firstCompletedAt: json['firstCompletedAt'] == null
            ? null
            : DateTime.parse(json['firstCompletedAt'] as String).toUtc(),
      );

  StoryStageProgress merge(int stars, DateTime completedAt) =>
      StoryStageProgress(
        worldId: worldId,
        stageId: stageId,
        bestStars: max(bestStars, stars),
        firstCompletedAt: firstCompletedAt ?? completedAt.toUtc(),
      );
}

class StoryZombie {
  final int id;
  final double progress;
  final bool hitLocked;

  const StoryZombie({
    required this.id,
    required this.progress,
    this.hitLocked = false,
  });

  StoryZombie copy({double? progress, bool? hitLocked}) => StoryZombie(
    id: id,
    progress: progress ?? this.progress,
    hitLocked: hitLocked ?? this.hitLocked,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'progress': progress,
    'hitLocked': hitLocked,
  };

  factory StoryZombie.fromJson(Map<String, dynamic> json) => StoryZombie(
    id: (json['id'] as num).toInt(),
    progress: (json['progress'] as num).toDouble(),
    hitLocked: json['hitLocked'] as bool? ?? false,
  );
}

class StoryAttackEvent {
  final String attemptId;
  final int targetZombieId;
  final double targetProgress;

  const StoryAttackEvent({
    required this.attemptId,
    required this.targetZombieId,
    required this.targetProgress,
  });
}

class StoryCombatState {
  final List<StoryZombie> zombies;
  final int pendingSpawns;
  final int lives;
  final int maxVisibleEnemies;
  final int travelDurationMs;
  final int spawnIntervalMs;
  final int spawnClockMs;
  final int nextZombieId;
  final int impacts;

  const StoryCombatState({
    required this.zombies,
    required this.pendingSpawns,
    required this.lives,
    required this.maxVisibleEnemies,
    required this.travelDurationMs,
    required this.spawnIntervalMs,
    this.spawnClockMs = 0,
    this.nextZombieId = 2,
    this.impacts = 0,
  });

  factory StoryCombatState.start(StoryStageDefinition stage) =>
      StoryCombatState(
        zombies: const [
          StoryZombie(id: 0, progress: .12),
          StoryZombie(id: 1, progress: 0),
        ],
        pendingSpawns: stage.waveSize - 2,
        lives: 3,
        maxVisibleEnemies: stage.maxVisibleEnemies,
        travelDurationMs: stage.travelDurationMs,
        spawnIntervalMs: stage.spawnIntervalMs,
      );

  bool get cleared => pendingSpawns == 0 && zombies.isEmpty;
  bool get defeated => lives <= 0;

  StoryZombie? get nearestTarget {
    if (zombies.isEmpty) return null;
    return zombies.reduce((a, b) => a.progress >= b.progress ? a : b);
  }

  StoryCombatState tick(int deltaMs) {
    if (deltaMs <= 0 || cleared || defeated) return this;
    var nextZombies = zombies
        .map(
          (z) => z.hitLocked
              ? z
              : z.copy(progress: z.progress + deltaMs / travelDurationMs),
        )
        .toList();
    var nextLives = lives;
    var nextImpacts = impacts;
    nextZombies = nextZombies.map((z) {
      if (z.progress < 1 || z.hitLocked) return z;
      nextLives = max(0, nextLives - 1);
      nextImpacts++;
      return z.copy(progress: 0, hitLocked: true);
    }).toList();

    var pending = pendingSpawns;
    var spawnClock = spawnClockMs + deltaMs;
    var nextId = nextZombieId;
    while (pending > 0 && spawnClock >= spawnIntervalMs) {
      spawnClock -= spawnIntervalMs;
      if (nextZombies.length < maxVisibleEnemies) {
        nextZombies.add(StoryZombie(id: nextId++, progress: 0));
        pending--;
      }
    }
    return copy(
      zombies: nextZombies,
      pendingSpawns: pending,
      lives: nextLives,
      spawnClockMs: spawnClock,
      nextZombieId: nextId,
      impacts: nextImpacts,
    );
  }

  StoryCombatState answer({required bool correct}) {
    if (cleared || defeated) return this;
    final unlocked = zombies.map((z) => z.copy(hitLocked: false)).toList();
    var pending = pendingSpawns;
    var nextId = nextZombieId;
    if (correct) {
      final target = nearestTarget;
      if (target != null) {
        unlocked.removeWhere((zombie) => zombie.id == target.id);
      }
      // Keep two targets visible during the wave, consuming queued enemies
      // before the regular spawn clock can surface them.
      while (unlocked.length < 2 && pending > 0) {
        unlocked.add(StoryZombie(id: nextId++, progress: 0));
        pending--;
      }
    } else {
      if (unlocked.length < maxVisibleEnemies) {
        unlocked.add(StoryZombie(id: nextId++, progress: 0));
      } else {
        pending++;
      }
    }
    return copy(
      zombies: unlocked,
      pendingSpawns: pending,
      nextZombieId: nextId,
    );
  }

  StoryCombatState copy({
    List<StoryZombie>? zombies,
    int? pendingSpawns,
    int? lives,
    int? spawnClockMs,
    int? nextZombieId,
    int? impacts,
  }) => StoryCombatState(
    zombies: zombies ?? this.zombies,
    pendingSpawns: pendingSpawns ?? this.pendingSpawns,
    lives: lives ?? this.lives,
    maxVisibleEnemies: maxVisibleEnemies,
    travelDurationMs: travelDurationMs,
    spawnIntervalMs: spawnIntervalMs,
    spawnClockMs: spawnClockMs ?? this.spawnClockMs,
    nextZombieId: nextZombieId ?? this.nextZombieId,
    impacts: impacts ?? this.impacts,
  );

  Map<String, dynamic> toJson() => {
    'zombies': zombies.map((z) => z.toJson()).toList(),
    'pendingSpawns': pendingSpawns,
    'lives': lives,
    'maxVisibleEnemies': maxVisibleEnemies,
    'travelDurationMs': travelDurationMs,
    'spawnIntervalMs': spawnIntervalMs,
    'spawnClockMs': spawnClockMs,
    'nextZombieId': nextZombieId,
    'impacts': impacts,
  };

  factory StoryCombatState.fromJson(Map<String, dynamic> json) =>
      StoryCombatState(
        zombies: (json['zombies'] as List)
            .map(
              (item) =>
                  StoryZombie.fromJson(Map<String, dynamic>.from(item as Map)),
            )
            .toList(),
        pendingSpawns: (json['pendingSpawns'] as num).toInt(),
        lives: (json['lives'] as num).toInt(),
        maxVisibleEnemies: (json['maxVisibleEnemies'] as num).toInt(),
        travelDurationMs: (json['travelDurationMs'] as num).toInt(),
        spawnIntervalMs: (json['spawnIntervalMs'] as num).toInt(),
        spawnClockMs: (json['spawnClockMs'] as num?)?.toInt() ?? 0,
        nextZombieId: (json['nextZombieId'] as num?)?.toInt() ?? 2,
        impacts: (json['impacts'] as num?)?.toInt() ?? 0,
      );
}

class StoryWorldCatalog {
  /// Keep the distinct-concept opening intact for sessions created by the MVP.
  static const legacyWorld1MvpVersion = '2026-09-30.world1-mvp2';

  static const world1 = StoryWorldDefinition(
    id: 'world_1_outskirts',
    title: 'Mundo 1',
    subtitle: 'Las Afueras',
    backgroundAsset: 'assets/story/world1-outskirts-map.png',
    configurationVersion: '2026-10-01.world1-full1',
    stages: [
      StoryStageDefinition(
        id: 'w1_stage_01',
        number: 1,
        title: 'Primer contacto',
        description: 'Reconoce cinco valores frecuentes de laboratorio.',
        concepts: ['lab:na', 'lab:k', 'lab:glu', 'lab:cr', 'lab:hb'],
        waveSize: 6,
        travelDurationMs: 30000,
        spawnIntervalMs: 8000,
        responseTargetMs: 10000,
        maxVisibleEnemies: 4,
        playable: true,
        openingDistinctConceptCount: 5,
      ),
      StoryStageDefinition(
        id: 'w1_stage_02',
        number: 2,
        title: 'Una nueva señal',
        description: 'Electrolitos, glucosa, creatinina y hemoglobina.',
        concepts: [
          'lab:na',
          'lab:k',
          'lab:glu',
          'lab:cr',
          'lab:hb',
          'lab:cl',
          'lab:ca',
          'lab:mg',
        ],
        waveSize: 8,
        travelDurationMs: 28000,
        spawnIntervalMs: 8000,
        responseTargetMs: 9000,
        maxVisibleEnemies: 4,
        playable: true,
      ),
      StoryStageDefinition(
        id: 'w1_stage_03',
        number: 3,
        title: 'Cruce del arroyo',
        description: 'Mezcla de electrolitos, función renal y hemograma.',
        concepts: [
          'lab:na',
          'lab:k',
          'lab:glu',
          'lab:cr',
          'lab:hb',
          'lab:cl',
          'lab:ca',
          'lab:mg',
          'lab:bun',
          'lab:hct',
          'lab:wbc',
          'lab:plt',
        ],
        waveSize: 10,
        travelDurationMs: 26000,
        spawnIntervalMs: 8000,
        responseTargetMs: 8000,
        maxVisibleEnemies: 4,
        playable: true,
      ),
      StoryStageDefinition(
        id: 'w1_stage_04',
        number: 4,
        title: 'Un nuevo hallazgo',
        description:
            'Mezcla de laboratorio y primera ampliación del hemograma.',
        concepts: [
          'lab:na',
          'lab:k',
          'lab:glu',
          'lab:cr',
          'lab:hb',
          'lab:cl',
          'lab:ca',
          'lab:mg',
          'lab:bun',
          'lab:hct',
          'lab:wbc',
          'lab:plt',
          'lab:mcv',
        ],
        waveSize: 10,
        travelDurationMs: 24000,
        spawnIntervalMs: 7500,
        responseTargetMs: 7000,
        maxVisibleEnemies: 5,
        playable: true,
      ),
      StoryStageDefinition(
        id: 'w1_stage_05',
        number: 5,
        title: 'Rumbo renal',
        description: 'Amplía la mezcla con ácido úrico y función renal.',
        concepts: [
          'lab:na',
          'lab:k',
          'lab:glu',
          'lab:cr',
          'lab:hb',
          'lab:cl',
          'lab:ca',
          'lab:mg',
          'lab:bun',
          'lab:hct',
          'lab:wbc',
          'lab:plt',
          'lab:mcv',
          'reference:renal_uric_acid',
        ],
        waveSize: 10,
        travelDurationMs: 24000,
        spawnIntervalMs: 7000,
        responseTargetMs: 7000,
        maxVisibleEnemies: 5,
        playable: true,
      ),
      StoryStageDefinition(
        id: 'w1_stage_06',
        number: 6,
        title: 'Sendero mineral',
        description: 'Añade fósforo a la mezcla de electrolitos y hemograma.',
        concepts: [
          'lab:na',
          'lab:k',
          'lab:glu',
          'lab:cr',
          'lab:hb',
          'lab:cl',
          'lab:ca',
          'lab:mg',
          'lab:bun',
          'lab:hct',
          'lab:wbc',
          'lab:plt',
          'lab:mcv',
          'reference:renal_uric_acid',
          'lab:p',
        ],
        waveSize: 12,
        travelDurationMs: 22000,
        spawnIntervalMs: 6500,
        responseTargetMs: 6000,
        maxVisibleEnemies: 5,
        playable: true,
      ),
      StoryStageDefinition(
        id: 'w1_stage_07',
        number: 7,
        title: 'Aire fresco',
        description: 'Integra los básicos con parámetros de gasometría.',
        concepts: [
          'lab:na',
          'lab:k',
          'lab:glu',
          'lab:cr',
          'lab:hb',
          'lab:cl',
          'lab:ca',
          'lab:mg',
          'lab:bun',
          'lab:hct',
          'lab:wbc',
          'lab:plt',
          'lab:mcv',
          'reference:renal_uric_acid',
          'lab:p',
          'reference:gas_ph',
          'reference:gas_pco2',
          'reference:gas_pao2',
          'reference:gas_hco3',
        ],
        waveSize: 12,
        travelDurationMs: 20000,
        spawnIntervalMs: 6000,
        responseTargetMs: 6000,
        maxVisibleEnemies: 5,
        playable: true,
      ),
      StoryStageDefinition(
        id: 'w1_stage_08',
        number: 8,
        title: 'Claro hepático',
        description: 'Añade enzimas hepáticas y bilirrubina a la mezcla.',
        concepts: [
          'lab:na',
          'lab:k',
          'lab:glu',
          'lab:cr',
          'lab:hb',
          'lab:cl',
          'lab:ca',
          'lab:mg',
          'lab:bun',
          'lab:hct',
          'lab:wbc',
          'lab:plt',
          'lab:mcv',
          'reference:renal_uric_acid',
          'lab:p',
          'reference:gas_ph',
          'reference:gas_pco2',
          'reference:gas_pao2',
          'reference:gas_hco3',
          'lab:ast',
          'lab:alt',
          'lab:bili',
        ],
        waveSize: 12,
        travelDurationMs: 19000,
        spawnIntervalMs: 5500,
        responseTargetMs: 5000,
        maxVisibleEnemies: 5,
        playable: true,
      ),
      StoryStageDefinition(
        id: 'w1_stage_09',
        number: 9,
        title: 'Puente de coagulación',
        description: 'Suma pruebas de coagulación con referencia disponible.',
        concepts: [
          'lab:na',
          'lab:k',
          'lab:glu',
          'lab:cr',
          'lab:hb',
          'lab:cl',
          'lab:ca',
          'lab:mg',
          'lab:bun',
          'lab:hct',
          'lab:wbc',
          'lab:plt',
          'lab:mcv',
          'reference:renal_uric_acid',
          'lab:p',
          'reference:gas_ph',
          'reference:gas_pco2',
          'reference:gas_pao2',
          'reference:gas_hco3',
          'lab:ast',
          'lab:alt',
          'lab:bili',
          'reference:coagulation_aptt',
          'reference:coagulation_ptt',
          'reference:coagulation_fibrinogen',
        ],
        waveSize: 12,
        travelDurationMs: 18000,
        spawnIntervalMs: 5000,
        responseTargetMs: 5000,
        maxVisibleEnemies: 5,
        playable: true,
      ),
      StoryStageDefinition(
        id: 'w1_stage_10',
        number: 10,
        title: 'La última oleada',
        description: 'La mezcla completa del mundo, con la mayor presión.',
        concepts: [
          'lab:na',
          'lab:k',
          'lab:glu',
          'lab:cr',
          'lab:hb',
          'lab:cl',
          'lab:ca',
          'lab:mg',
          'lab:bun',
          'lab:hct',
          'lab:wbc',
          'lab:plt',
          'lab:mcv',
          'reference:renal_uric_acid',
          'lab:p',
          'reference:gas_ph',
          'reference:gas_pco2',
          'reference:gas_pao2',
          'reference:gas_hco3',
          'lab:ast',
          'lab:alt',
          'lab:bili',
          'reference:coagulation_aptt',
          'reference:coagulation_ptt',
          'reference:coagulation_fibrinogen',
          'reference:gas_oxygen_saturation',
        ],
        waveSize: 14,
        travelDurationMs: 18000,
        spawnIntervalMs: 5000,
        responseTargetMs: 4500,
        maxVisibleEnemies: 5,
        playable: true,
      ),
    ],
  );
}
