import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/main.dart';

void main() {
  testWidgets('la carga se adapta a una pantalla pequeña y a texto grande', (tester) async {
    tester.view.physicalSize = const Size(360, 320);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: StartupLoadingView())));
    await tester.pump();
    expect(find.byKey(const Key('startup-logo')), findsOneWidget);
    expect(find.text('Cuanto más trabajo, más suerte parezco tener (Thomas Jefferson)'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
    for (final phrase in [
      'Hola, hola! dijo Guevara',
      'Vamos por parte dijo Felipito',
      'Siempre parece imposible hasta que se hace (Nelson Mandela)',
      'Mmmmm',
      'Si hiciésemos todas las cosas de las que somos capaces, nos asombraríamos (Thomas Edison)',
    ]) {
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text(phrase), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
