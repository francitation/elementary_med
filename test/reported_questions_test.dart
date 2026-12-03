import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/application/controller.dart';
import 'package:medicina_elemental/data/database.dart';
import 'package:medicina_elemental/domain/bank.dart';
import 'package:medicina_elemental/domain/models.dart';
import 'core_test.dart' show FakeClock, makeAttempt;

void main() {
  test('los reportes anteriores también ocultan la pregunta', () async {
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final template = bank.templates.firstWhere(
      (item) =>
          item['moduleId'] == 'clinical' &&
          item['sourceMetadata']['correctionRevision'] == null,
    );
    final question = bank.instantiate(template, Random(3));
    final database = AppDatabase(NativeDatabase.memory());
    addTearDown(database.close);
    final controller = StudyController(database, bank);
    await controller.load();
    await controller.addReviewFlag(
      question: question,
      reason: 'Contenido médico',
    );
    final legacy = controller.flags.single.toJson()
      ..remove('templateId')
      ..remove('correctionRevision');
    await database.saveFlag(ReviewFlag.fromJson(legacy));
    final reopened = StudyController(database, bank);
    await reopened.load();
    expect(reopened.hiddenQuestionIds, contains(question.templateId));
    expect(
      reopened.selector
          .candidates([], moduleId: 'clinical')
          .any((item) => item['id'] == question.templateId),
      isFalse,
    );
  });

  test(
    'los repasos omiten preguntas reportadas y terminan si se agotan',
    () async {
      final bank = ContentBank(
        File('assets/content/laboratory.json').readAsStringSync(),
        clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
      );
      final templates = bank.templates
          .where((item) => item['moduleId'] == 'clinical')
          .take(2)
          .toList();
      final first = bank.instantiate(templates[0], Random(1));
      final second = bank.instantiate(templates[1], Random(2));
      final firstAttempt = makeAttempt(first, correct: false);
      final secondAttempt = makeAttempt(second, correct: false);
      final database = AppDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final controller = StudyController(database, bank, clock: FakeClock());
      await controller.load();
      await controller.addReviewFlag(
        question: second,
        reason: 'Pregunta ambigua',
      );
      expect(await controller.startReview([secondAttempt]), isFalse);
      expect(
        await controller.startReview([firstAttempt, secondAttempt]),
        isTrue,
      );
      expect(controller.session!.limit, 1);
      expect(controller.session!.question.templateId, first.templateId);
      controller.questionVisible();
      await controller.answer(first.answer);
      expect(await controller.advance(), isTrue);
      expect(controller.session!.completed, isTrue);
    },
  );

  test(
    'reportes persisten, ocultan y permiten volver a practicar al resolver',
    () async {
      final clinical =
          jsonDecode(File('assets/content/clinical.json').readAsStringSync())
              as Map<String, dynamic>;
      ContentBank makeBank() => ContentBank(
        File('assets/content/laboratory.json').readAsStringSync(),
        clinicalJson: jsonEncode(clinical),
      );
      final directory = Directory('build/test-databases')
        ..createSync(recursive: true);
      final file = File(
        '${directory.path}/reports-${DateTime.now().microsecondsSinceEpoch}.sqlite',
      );
      var database = AppDatabase(NativeDatabase(file));
      addTearDown(() => database.close());
      final bank = makeBank();
      final question = bank.instantiate(
        bank.templates.firstWhere((t) => t['moduleId'] == 'clinical'),
        Random(1),
      );
      final controller = StudyController(database, bank);
      await controller.load();
      await controller.addReviewFlag(
        question: question,
        reason: 'Respuesta incorrecta',
      );
      await controller.addReviewFlag(
        question: question,
        reason: 'Contenido médico',
      );
      expect(controller.hiddenQuestionIds, contains(question.templateId));
      expect(
        controller.selector
            .candidates([], moduleId: 'clinical')
            .any((item) => item['id'] == question.templateId),
        isFalse,
      );
      await database.close();
      database = AppDatabase(NativeDatabase(file));
      final restored = StudyController(database, bank);
      await restored.load();
      expect(restored.hiddenQuestionIds, contains(question.templateId));
      await restored.updateReviewFlagStatus(restored.flags.first, 'resolved');
      expect(restored.hiddenQuestionIds, contains(question.templateId));
      await restored.updateReviewFlagStatus(restored.flags.last, 'resolved');
      expect(restored.hiddenQuestionIds, isNot(contains(question.templateId)));
      expect(
        restored.selector
            .candidates([], moduleId: 'clinical')
            .any((item) => item['id'] == question.templateId),
        isTrue,
      );

      await restored.addReviewFlag(
        question: question,
        reason: 'Contenido médico',
      );
      final newFlagId = restored.flags.last.id;
      final templates = clinical['templates'] as List;
      final updated = templates.cast<Map<String, dynamic>>().firstWhere(
        (item) => item['id'] == question.templateId,
      );
      updated['explanation'] = '${updated['explanation']} Corregida.';
      final unrelatedUpdate = StudyController(database, makeBank());
      await unrelatedUpdate.load();
      expect(unrelatedUpdate.hiddenQuestionIds, contains(question.templateId));
      (updated['sourceMetadata']
              as Map<String, dynamic>)['correctionRevision'] =
          'corregida-v1';
      final afterUpdate = StudyController(database, makeBank());
      await afterUpdate.load();
      expect(
        afterUpdate.hiddenQuestionIds,
        isNot(contains(question.templateId)),
      );
      expect(
        afterUpdate.flags.firstWhere((flag) => flag.id == newFlagId).status,
        'resolved',
      );
      expect(
        (await database.flags())
            .firstWhere((flag) => flag.id == newFlagId)
            .status,
        'resolved',
      );
      final correctedQuestion = makeBank().instantiate(updated, Random(2));
      await afterUpdate.addReviewFlag(
        question: correctedQuestion,
        reason: 'UX / Otro',
      );
      (updated['sourceMetadata']
              as Map<String, dynamic>)['correctionRevision'] =
          'corregida-v2';
      final uxUpdate = StudyController(database, makeBank());
      await uxUpdate.load();
      expect(uxUpdate.hiddenQuestionIds, contains(question.templateId));
    },
  );
}
