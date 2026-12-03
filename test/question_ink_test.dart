import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/ui/question_ink.dart';

void main() {
  testWidgets('pen draws, palm is ignored, and finger selects and scrolls', (
    tester,
  ) async {
    final ink = QuestionInk()..toggleTools();
    final scroll = ScrollController();
    var selections = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                InkRegion(
                  ink: ink,
                  region: 'prompt',
                  child: const SizedBox(
                    width: 300,
                    height: 140,
                    child: Text('Caso clínico'),
                  ),
                ),
                InkRegion(
                  ink: ink,
                  region: 'option-1',
                  child: SizedBox(
                    width: 300,
                    height: 100,
                    child: OutlinedButton(
                      onPressed: () => selections++,
                      child: const Text('Alternativa B'),
                    ),
                  ),
                ),
                const SizedBox(height: 900),
              ],
            ),
          ),
        ),
      ),
    );

    final prompt = tester.getTopLeft(find.text('Caso clínico'));
    final pen = await tester.startGesture(
      prompt + const Offset(20, 24),
      kind: PointerDeviceKind.stylus,
    );
    await pen.moveBy(const Offset(100, 0));
    await tester.tap(find.text('Alternativa B'), pointer: 200);
    await pen.up();
    expect(ink.strokesFor('prompt').single.points, hasLength(2));
    expect(selections, 0);

    final option = tester.getCenter(find.text('Alternativa B'));
    final circle = await tester.startGesture(
      option,
      kind: PointerDeviceKind.stylus,
    );
    await circle.moveBy(const Offset(20, -15));
    await circle.moveBy(const Offset(20, 15));
    await circle.moveBy(const Offset(-40, 0));
    await circle.up();
    expect(ink.strokesFor('option-1'), hasLength(1));
    expect(selections, 0);

    await tester.tap(find.text('Alternativa B'));
    expect(selections, 1);
    await tester.drag(find.text('Alternativa B'), const Offset(0, -130));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));
    expect(ink.strokesFor('option-1'), hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    ink.dispose();
    scroll.dispose();
  });

  test('erase, undo, redo and cancellation', () {
    final ink = QuestionInk()..toggleTools();
    const canvas = Size(200, 100);
    const point = Offset(80, 40);
    ink.start(
      const PointerDownEvent(
        pointer: 1,
        kind: PointerDeviceKind.stylus,
        position: point,
      ),
      'prompt',
      canvas,
    );
    ink.end(1, cancelled: true);
    expect(ink.strokesFor('prompt'), isEmpty);
    ink.start(
      const PointerDownEvent(
        pointer: 2,
        kind: PointerDeviceKind.stylus,
        position: point,
      ),
      'prompt',
      canvas,
    );
    ink.move(
      const PointerMoveEvent(pointer: 2, position: Offset(120, 40)),
      'prompt',
      canvas,
    );
    ink.end(2);

    expect(ink.strokesFor('prompt').single.points, [
      const Offset(.4, .4),
      const Offset(.6, .4),
    ]);
    ink.start(
      const PointerDownEvent(
        pointer: 3,
        kind: PointerDeviceKind.invertedStylus,
        position: Offset(100, 40),
      ),
      'prompt',
      canvas,
    );
    ink.end(3);
    expect(ink.strokesFor('prompt'), isEmpty);
    ink.undo();
    expect(ink.strokesFor('prompt'), hasLength(1));
    ink.redo();
    expect(ink.strokesFor('prompt'), isEmpty);
    ink.dispose();
  });
}
