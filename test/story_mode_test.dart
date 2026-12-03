import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/domain/bank.dart';
import 'package:medicina_elemental/domain/reference_catalog.dart';
import 'package:medicina_elemental/domain/story_mode.dart';

void main() {
  final stage = StoryWorldCatalog.world1.stages.first;

  test('campaign exposes all ten playable stages with progressive content', () {
    expect(StoryWorldCatalog.world1.stages, hasLength(10));
    expect(
      StoryWorldCatalog.world1.stages.where((item) => item.playable),
      hasLength(10),
    );
    expect(stage.concepts, containsAll(['lab:na', 'lab:k']));
    expect(stage.concepts, ['lab:na', 'lab:k', 'lab:glu', 'lab:cr', 'lab:hb']);
    expect(StoryWorldCatalog.world1.stages[1].concepts, hasLength(8));
    expect(StoryWorldCatalog.world1.stages[2].concepts, hasLength(12));
    final stages = StoryWorldCatalog.world1.stages;
    for (var i = 1; i < stages.length; i++) {
      expect(
        stages[i].concepts.toSet(),
        containsAll(stages[i - 1].concepts),
        reason: 'Etapa ${i + 1} debe ampliar la mezcla anterior.',
      );
      expect(
        stages[i].concepts.length,
        greaterThan(stages[i - 1].concepts.length),
        reason: 'Etapa ${i + 1} debe añadir al menos un concepto.',
      );
    }
    expect(stages.last.concepts, contains('reference:gas_oxygen_saturation'));
    expect(stages[6].concepts, contains('reference:gas_ph'));
    expect(stages[8].concepts, contains('reference:coagulation_aptt'));
    expect(stages.last.responseTargetMs, lessThan(stages[8].responseTargetMs));
    expect(stage.openingDistinctConceptCount, 5);
  });

  test('stage one keeps an adaptive distinct-concept opening when resumed', () {
    expect(stage.nextOpeningConcepts(const []), stage.concepts.toSet());
    expect(stage.nextOpeningConcepts(['lab:na', 'lab:k']), {
      'lab:glu',
      'lab:cr',
      'lab:hb',
    });
    expect(stage.nextOpeningConcepts(stage.concepts), isNull);
  });

  test('every campaign concept has a playable N1 question template', () {
    final references = ReferenceCatalog.fromJson(
      jsonDecode(
        File('assets/content/laboratory_pagana.json').readAsStringSync(),
      ),
    );
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      referenceCatalog: references,
    );
    final templates = bank.templates;

    for (final stage in StoryWorldCatalog.world1.stages) {
      for (final concept in stage.concepts) {
        final available = templates.any((template) {
          final templateConcept = switch (template['kind']) {
            'reference' => template['concept'] as String?,
            'clinical_pattern' => 'pattern:${template['category']}',
            _ => 'lab:${template['analyte']}',
          };
          return templateConcept == concept && template['level'] == 1;
        });
        expect(
          available,
          isTrue,
          reason: '${stage.title} no tiene pregunta N1 para $concept.',
        );
      }
    }
  });

  test('wave starts with two zombies and the scheduled remainder', () {
    final combat = StoryCombatState.start(stage);
    expect(combat.zombies, hasLength(2));
    expect(combat.pendingSpawns, stage.waveSize - 2);
    expect(combat.lives, 3);
    expect(combat.cleared, isFalse);
  });

  test('correct removes nearest enemy; error adds a queued enemy', () {
    final initial = StoryCombatState.start(stage);
    final missed = initial.answer(correct: false);
    expect(missed.pendingSpawns, initial.pendingSpawns);
    expect(missed.zombies, hasLength(3));

    final hit = initial.answer(correct: true);
    expect(hit.zombies, hasLength(2));
    expect(hit.zombies.map((zombie) => zombie.id), containsAll([1, 2]));
    expect(hit.pendingSpawns, initial.pendingSpawns - 1);
    expect(initial.nearestTarget?.id, 0);
  });

  test(
    'rapid correct answers keep a visible zombie while the queue remains',
    () {
      var combat = StoryCombatState.start(stage);

      combat = combat.answer(correct: true);
      expect(combat.zombies, hasLength(2));

      // Rapid answers consume the queue to keep two targets on screen.
      combat = combat.answer(correct: true);
      expect(combat.zombies, hasLength(2));
      expect(combat.pendingSpawns, stage.waveSize - 4);
      expect(combat.cleared, isFalse);
    },
  );

  test(
    'spawn cadence and visible-enemy cap are independent of answer speed',
    () {
      final initial = StoryCombatState.start(stage);
      final firstSpawn = initial.tick(stage.spawnIntervalMs);
      expect(firstSpawn.zombies, hasLength(3));
      expect(firstSpawn.pendingSpawns, initial.pendingSpawns - 1);
      final full = firstSpawn.tick(stage.spawnIntervalMs);
      expect(full.zombies.length, stage.maxVisibleEnemies);
      expect(full.pendingSpawns, greaterThan(0));
      final slotOpened = full.answer(correct: true);
      expect(slotOpened.zombies.length, stage.maxVisibleEnemies - 1);
      expect(slotOpened.pendingSpawns, full.pendingSpawns);
      final scheduledSpawn = slotOpened.tick(stage.spawnIntervalMs);
      expect(scheduledSpawn.zombies.length, stage.maxVisibleEnemies);
      expect(scheduledSpawn.pendingSpawns, full.pendingSpawns - 1);
    },
  );

  test(
    'impact costs one life, returns zombie to the far edge, then locks it',
    () {
      final initial = StoryCombatState.start(stage).copy(
        zombies: [
          const StoryZombie(id: 0, progress: .99),
          const StoryZombie(id: 1, progress: 0),
        ],
      );
      final impact = initial.tick(1000);
      expect(impact.lives, 2);
      expect(impact.impacts, 1);
      expect(impact.zombies.first.progress, 0);
      expect(impact.zombies.first.hitLocked, isTrue);
      expect(impact.tick(50000).zombies.first.progress, 0);
      expect(impact.answer(correct: true).zombies.first.hitLocked, isFalse);
    },
  );

  test(
    'zero lives defeats the wave and victory requires every queued zombie',
    () {
      final defeated = StoryCombatState.start(stage)
          .copy(lives: 1)
          .copy(
            zombies: [
              const StoryZombie(id: 0, progress: .99),
              const StoryZombie(id: 1, progress: 0),
            ],
          )
          .tick(1000);
      expect(defeated.defeated, isTrue);
      expect(defeated.cleared, isFalse);

      final almostClear = StoryCombatState.start(
        stage,
      ).copy(zombies: const [], pendingSpawns: 1);
      expect(almostClear.cleared, isFalse);
      expect(almostClear.copy(pendingSpawns: 0).cleared, isTrue);
    },
  );

  test(
    'stars enforce wave, survival, accuracy and unrounded fluency criteria',
    () {
      int stars({
        bool cleared = true,
        int lives = 1,
        int correct = 7,
        int answered = 10,
        int fast = 0,
      }) => stage.starsFor(
        waveCleared: cleared,
        remainingLives: lives,
        correct: correct,
        answered: answered,
        fastCorrect: fast,
      );

      expect(stars(cleared: false, correct: 10, answered: 10), 0);
      expect(stars(lives: 0, correct: 10, answered: 10), 0);
      expect(stars(), 1); // Exactly 70% accuracy.
      expect(stars(correct: 9, answered: 10, fast: 7), 2);
      expect(stars(correct: 9, answered: 10, fast: 8), 3);
      expect(stars(correct: 899, answered: 1000, fast: 800), 1);
    },
  );

  test(
    'stage progress keeps the best star result and first completion date',
    () {
      final first = DateTime.utc(2026, 9, 30);
      final later = DateTime.utc(2026, 10, 1);
      const initial = StoryStageProgress(
        worldId: 'world',
        stageId: 'stage',
        bestStars: 0,
      );
      final achieved = initial.merge(2, first).merge(1, later);
      expect(achieved.bestStars, 2);
      expect(achieved.firstCompletedAt, first);
      expect(
        StoryStageProgress.fromJson(achieved.toJson()).toJson(),
        achieved.toJson(),
      );
    },
  );
}
