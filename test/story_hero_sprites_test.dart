import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/ui/story_hero_sprites.dart';

void main() {
  test('raise, fire and lower use only populated atlas cells', () {
    expect(StoryHeroSprites.attackFrames.take(4), [8, 9, 10, 11]);
    expect(StoryHeroSprites.attackFrames.skip(4).take(8),
        [16, 17, 18, 19, 20, 21, 22, 23]);
    expect(StoryHeroSprites.attackFrames.skip(12), [11, 10, 9, 8]);
    for (var i = 0; i <= 100; i++) {
      final frame = StoryHeroSprites.attackFrame(i / 100);
      expect(frame >= 12 && frame <= 15, isFalse);
    }
  });
  test('endpoints and idle stay within bounds', () {
    expect(StoryHeroSprites.attackFrame(0), 8);
    expect(StoryHeroSprites.attackFrame(1), 8);
    expect(StoryHeroSprites.idleFrame(0), 0);
    expect(StoryHeroSprites.idleFrame(1), 7);
    expect(StoryHeroSprites.effectFrame(0), -1);
    expect(StoryHeroSprites.effectFrame(.25), 0);
    expect(StoryHeroSprites.effectFrame(1), 7);
  });
}
