import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/domain/models.dart';

void main() {
  test('ordena puntaje descendente y empates por fecha antigua', () {
    final older = PersonalScoreRecord(
      sessionId: 'a', score: 100, completedAt: DateTime.utc(2026, 1, 1),
      level: 2, mode: 'study', questionLimit: 10, answeredCount: 10,
      scorePolicyVersion: 'v1',
    );
    final newer = PersonalScoreRecord(
      sessionId: 'b', score: 100, completedAt: DateTime.utc(2026, 1, 2),
      level: 2, mode: 'study', questionLimit: 10, answeredCount: 10,
      scorePolicyVersion: 'v1',
    );
    final higher = PersonalScoreRecord(
      sessionId: 'c', score: 101, completedAt: DateTime.utc(2026, 1, 3),
      level: 2, mode: 'study', questionLimit: 10, answeredCount: 10,
      scorePolicyVersion: 'v1',
    );
    final values = [newer, higher, older]..sort(PersonalScoreRecord.compare);
    expect(values.map((v) => v.sessionId), ['c', 'a', 'b']);
  });

  test('categoría separa nivel, modalidad y tamaño', () {
    final a = PersonalScoreRecord(
      sessionId: 'a', score: 1, completedAt: DateTime.utc(2026), level: 1,
      mode: 'study', questionLimit: 10, answeredCount: 10,
      scorePolicyVersion: 'v1',
    );
    final b = PersonalScoreRecord(
      sessionId: 'b', score: 1, completedAt: DateTime.utc(2026), level: 2,
      mode: 'study', questionLimit: 10, answeredCount: 10,
      scorePolicyVersion: 'v1',
    );
    expect(a.categoryKey, isNot(b.categoryKey));
  });
}
