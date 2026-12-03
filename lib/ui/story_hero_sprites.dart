/// Supplied 512x192 atlas: 8 idle, 4 raise, 8 fire frames (64x64).
/// Lowering uses the raise sequence backwards; empty cells are never sampled.
class StoryHeroSprites {
  static const asset = 'assets/story/story-hero-actions-v1.png';
  static const columns = 8;
  static const rows = 3;
  static const attackDuration = Duration(milliseconds: 1120);
  static const attackFrames = [
    8,
    9,
    10,
    11,
    16,
    17,
    18,
    19,
    20,
    21,
    22,
    23,
    11,
    10,
    9,
    8,
  ];

  static int attackStep(double progress) =>
      (progress.clamp(0.0, 1.0) * attackFrames.length).floor().clamp(0, 15);
  static int attackFrame(double progress) => attackFrames[attackStep(progress)];
  static int idleFrame(double progress) =>
      (progress.clamp(0.0, 1.0) * 8).floor().clamp(0, 7);
  static int effectFrame(double progress) {
    final step = attackStep(progress);
    return step < 4 ? -1 : (step - 4).clamp(0, 7);
  }
}
