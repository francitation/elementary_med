import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/domain/session_scoring.dart';

void main() {
  test('matches the exponential base examples without a streak bonus', () {
    for (final entry in <int, int>{
      500: 89,
      1000: 79,
      2000: 63,
      3000: 50,
      5000: 31,
      8000: 16,
      10000: 10,
    }.entries) {
      expect(
        SessionScoring.calculate(
          correct: true,
          elapsedMs: entry.key,
          previousStreak: 0,
        ).points,
        entry.value,
      );
    }
  });

  test('applies the current answer streak and caps its multiplier', () {
    expect(
      SessionScoring.calculate(
        correct: true,
        elapsedMs: 700,
        previousStreak: 3,
      ).streakMultiplier,
      1.10,
    );
    expect(
      SessionScoring.calculate(
        correct: true,
        elapsedMs: 700,
        previousStreak: 8,
      ).streakMultiplier,
      1.30,
    );
  });

  test('incorrect answers score zero and reset streak', () {
    final result = SessionScoring.calculate(
      correct: false,
      elapsedMs: 500,
      previousStreak: 7,
    );
    expect(result.points, 0);
    expect(result.streak, 0);
  });

  test('eligibility excludes N0, adaptive and error review', () {
    expect(
      SessionScoring.eligible(level: 0, mode: 'study', purpose: 'practice'),
      isFalse,
    );
    expect(
      SessionScoring.eligible(level: null, mode: 'study', purpose: 'practice'),
      isFalse,
    );
    expect(
      SessionScoring.eligible(
        level: 2,
        mode: 'review',
        purpose: 'error_review',
      ),
      isFalse,
    );
    expect(
      SessionScoring.eligible(
        level: 2,
        mode: 'manual',
        purpose: 'manual_review',
      ),
      isTrue,
    );
  });
}
