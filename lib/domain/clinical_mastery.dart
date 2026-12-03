import 'models.dart';

enum ClinicalMastery { unpracticed, learning, learned, consolidated }

ClinicalMastery? clinicalMasteryTransition(
  Iterable<Attempt> history,
  Attempt attempt,
) {
  if (attempt.question.moduleId != 'clinical' || !attempt.correct) return null;
  final relevant = history
      .where(
        (entry) => entry.question.templateId == attempt.question.templateId,
      )
      .toList();
  if (!relevant.any((entry) => entry.id == attempt.id)) return null;
  final before = clinicalMasteryByQuestion(
    relevant.where((entry) => entry.id != attempt.id),
  )[attempt.question.templateId];
  final after = clinicalMasteryByQuestion(
    relevant,
  )[attempt.question.templateId];
  if (before == after) return null;
  if (after == ClinicalMastery.learned ||
      after == ClinicalMastery.consolidated) {
    return after;
  }
  return null;
}

Map<String, ClinicalMastery> clinicalMasteryByQuestion(
  Iterable<Attempt> history,
) {
  final attempts =
      history
          .where((attempt) => attempt.question.moduleId == 'clinical')
          .toList()
        ..sort((a, b) => a.at.compareTo(b.at));
  final questions = <String, _QuestionMastery>{};
  for (final attempt in attempts) {
    final mastery = questions.putIfAbsent(
      attempt.question.templateId,
      _QuestionMastery.new,
    );
    mastery.record(attempt);
  }
  return {for (final entry in questions.entries) entry.key: entry.value.state};
}

class _QuestionMastery {
  final creditedSessions = <String>{};
  int streak = 0;
  DateTime? learnedAt;
  ClinicalMastery state = ClinicalMastery.learning;

  void record(Attempt attempt) {
    if (!attempt.correct || attempt.reason == 'no_recall' || attempt.timedOut) {
      streak = 0;
      learnedAt = null;
      state = ClinicalMastery.learning;
      return;
    }
    if (attempt.sessionOrigin != 'adaptive' ||
        !creditedSessions.add(attempt.sessionId)) {
      return;
    }
    streak++;
    if (streak == 3) {
      learnedAt = attempt.at;
      state = ClinicalMastery.learned;
    } else if (learnedAt != null &&
        attempt.at.difference(learnedAt!) >= const Duration(hours: 24)) {
      state = ClinicalMastery.consolidated;
    }
  }
}
