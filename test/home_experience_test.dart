import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/domain/story_mode.dart';
import 'package:medicina_elemental/domain/models.dart';
import 'package:medicina_elemental/ui/home_experience.dart';

void main() {
  test('meta diaria cuenta preguntas únicas y acumula atrasos', () {
    Attempt attempt(String id, DateTime date, {String origin = 'adaptive'}) {
      final question = Question(
        id: 'presentacion-$id',
        templateId: id,
        conceptId: id,
        topic: 'pediatria',
        version: '1',
        title: '',
        prompt: '',
        context: '',
        reference: '',
        explanation: '',
        level: 1,
        options: const [],
        sources: const [],
        answer: '',
        moduleId: 'clinical',
      );
      return Attempt(
        id: '$id-${date.toIso8601String()}',
        sessionId: 'sesion',
        mode: 'quick',
        sessionOrigin: origin,
        question: question,
        selected: '',
        elapsedMs: 1,
        timedOut: false,
        at: date,
        masteryBefore: 0,
        masteryAfter: 0,
      );
    }

    final day = DateTime(2026, 11, 24, 12);
    expect(clinicalDailyGoal([], day).remaining, 530);
    final history = [
      attempt('a', day),
      attempt('a', day.add(const Duration(minutes: 1))),
      attempt('b', day, origin: 'story'),
    ];
    expect(clinicalDailyGoal(history, day).today, 1);
    expect(clinicalDailyGoal(history, day).remaining, 529);
    final nextDay = clinicalDailyGoal(history, DateTime(2026, 11, 25, 12));
    expect(nextDay.today, 0);
    expect(nextDay.remaining, 1059);

    final priorDay = DateTime(2026, 11, 23, 12);
    final priorHistory = [
      for (var i = 0; i < 251; i++) attempt('previous-$i', priorDay),
      for (var i = 0; i < 22; i++) attempt('today-$i', day),
    ];
    final current = clinicalDailyGoal(priorHistory, day);
    expect(current.today, 22);
    expect(current.total, 273);
    expect(current.remaining, 508);
  });
  test('campaign ring counts completed stages, not medical accuracy', () {
    expect(campaignProgressPercent(const {}), 0);
    expect(
      campaignProgressPercent({
        StoryWorldCatalog.world1.stages.first.id: const StoryStageProgress(
          worldId: 'world_1_outskirts',
          stageId: 'w1_stage_01',
          bestStars: 1,
        ),
        StoryWorldCatalog.world1.stages[1].id: const StoryStageProgress(
          worldId: 'world_1_outskirts',
          stageId: 'w1_stage_02',
          bestStars: 0,
        ),
      }),
      10,
    );
    expect(
      campaignProgressPercent({
        for (final stage in StoryWorldCatalog.world1.stages)
          stage.id: StoryStageProgress(
            worldId: StoryWorldCatalog.world1.id,
            stageId: stage.id,
            bestStars: 3,
          ),
      }),
      100,
    );
  });
}
