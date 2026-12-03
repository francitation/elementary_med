import 'dart:io';
import 'package:medicina_elemental/ui/story_hero_sprites.dart';

void main() {
  final bytes = File(StoryHeroSprites.asset).readAsBytesSync();
  int dimension(int offset) => bytes.sublist(offset, offset + 4).fold(0, (a, b) => a * 256 + b);
  if (dimension(16) != 512 || dimension(20) != 192) {
    throw StateError('Expected 512x192 atlas');
  }
  for (var i = 0; i <= 1000; i++) {
    final frame = StoryHeroSprites.attackFrame(i / 1000);
    if (!(frame >= 8 && frame <= 11 || frame >= 16 && frame <= 23)) {
      throw StateError('Invalid attack frame $frame');
    }
    final idle = StoryHeroSprites.idleFrame(i / 1000);
    if (idle < 0 || idle > 7) throw StateError('Invalid idle frame');
  }
  if (StoryHeroSprites.effectFrame(0) != -1 ||
      StoryHeroSprites.effectFrame(.25) != 0 ||
      StoryHeroSprites.attackFrame(1) != 8) {
    throw StateError('Incorrect phase boundary');
  }
  stdout.writeln('PASS: atlas dimensions, 1001 animation samples, idle and effect boundaries.');
}
