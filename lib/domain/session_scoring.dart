import 'dart:math' as math;

/// Immutable result of scoring one response.
class QuestionScore {
  final int tenths;
  final int points;
  final double streakMultiplier;
  final int streak;

  const QuestionScore({
    required this.tenths,
    required this.points,
    required this.streakMultiplier,
    required this.streak,
  });

  double get seconds => tenths / 10;
}

class SessionScoring {
  const SessionScoring._();

  static bool eligible({
    required int? level,
    required String mode,
    required String purpose,
  }) =>
      level != null &&
      level >= 1 &&
      level <= 6 &&
      mode != 'review' &&
      purpose != 'error_review';

  static QuestionScore calculate({
    required bool correct,
    required int elapsedMs,
    required int previousStreak,
  }) {
    final tenths = math.max(0, (elapsedMs / 100).round());
    final streak = correct ? previousStreak + 1 : 0;
    if (!correct) {
      return QuestionScore(
        tenths: tenths,
        points: 0,
        streakMultiplier: 1,
        streak: 0,
      );
    }
    final multiplier = 1 + .05 * math.min(math.max(streak - 2, 0), 6);
    final base = 100 * math.pow(2, -(tenths / 10) / 3);
    return QuestionScore(
      tenths: tenths,
      points: math.max(1, (base * multiplier).round()),
      streakMultiplier: multiplier,
      streak: streak,
    );
  }
}
