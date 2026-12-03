import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:medicina_elemental/main.dart' as app;
import 'package:medicina_elemental/application/controller.dart';
import 'package:medicina_elemental/ui/shell.dart';

void main(){
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android: sesión real con SQLite y resumen',(tester)async{
    app.main();await tester.pumpAndSettle();
    final container=ProviderScope.containerOf(tester.element(find.byType(AppShell)));
    final c=container.read(studyProvider);
    if(c.session!=null&&!c.session!.completed)await c.finish();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('quick-start')));await tester.pumpAndSettle();
    for(var i=0;i<10;i++){
      final answer=c.session!.question.answer;
      await tester.ensureVisible(find.text(answer));await tester.tap(find.text(answer));
      await tester.pumpAndSettle();await tester.pump(const Duration(milliseconds:1200));await tester.pumpAndSettle();
    }
    expect(find.text('Tu sesión'),findsOneWidget);
    expect(c.session!.correct,10);
    expect((await c.repository.history()).length,greaterThanOrEqualTo(10));
  });
}
