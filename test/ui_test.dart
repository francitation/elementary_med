import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medicina_elemental/application/controller.dart';
import 'package:medicina_elemental/domain/bank.dart';
import 'package:medicina_elemental/domain/models.dart';
import 'package:medicina_elemental/domain/pharmacology_rationales.dart';
import 'package:medicina_elemental/main.dart';
import 'package:medicina_elemental/ui/practice.dart';
import 'package:medicina_elemental/ui/home_experience.dart'
    show PracticeHubScreen;
import 'package:medicina_elemental/ui/shell.dart'
    show
        ClinicalAreaScreen,
        ClinicalScreen,
        LaboratoryScreen,
        LearningReportsScreen,
        LearningSettingsScreen,
        PersonalScoresScreen,
        PharmacologyScreen,
        ProgressScreen,
        ReviewFlagsScreen;
import 'package:medicina_elemental/ui/level_progress.dart';
import 'package:medicina_elemental/ui/theme.dart';
import 'package:medicina_elemental/ui/zombie_lane.dart';
import 'package:medicina_elemental/ui/story_screens.dart';
import 'package:medicina_elemental/ui/story_hero_sprites.dart';
import 'package:medicina_elemental/domain/story_mode.dart';
import 'package:drift/native.dart';
import 'package:medicina_elemental/data/database.dart';
import 'core_test.dart' show testBank, MemoryRepository, FakeClock, makeAttempt;

class DelayedCheckpointRepository extends MemoryRepository {
  Completer<void>? gate;

  @override
  Future<void> save(
    StudySession session, {
    Attempt? attempt,
    String? levelMilestonesPayload,
    String? storyProgressPayload,
  }) async {
    if (gate case final pending?) await pending.future;
    await super.save(
      session,
      attempt: attempt,
      levelMilestonesPayload: levelMilestonesPayload,
      storyProgressPayload: storyProgressPayload,
    );
  }
}

Future<void> capture(
  WidgetTester tester,
  String name, {
  Finder? surface,
}) async {
  final boundary = tester.firstRenderObject<RenderRepaintBoundary>(
    surface ?? find.byType(RepaintBoundary),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory('build/qa').create(recursive: true);
    await File('build/qa/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> tapAppBack(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.arrow_back).last);
  await tester.pumpAndSettle();
}

void useReducedMotionForSettlingHomeTests(WidgetTester tester) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

void main() {
  setUpAll(() async {
    final loader = FontLoader('Elemental');
    for (final weight in ['regular', 'medium', 'bold', 'black']) {
      loader.addFont(rootBundle.load('assets/fonts/roboto-$weight.ttf'));
    }
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    await StorySprite.precacheAsset(StoryZombieSprites.asset);
  });
  test('night palette semantic colors meet WCAG AA contrast', () {
    double contrast(Color foreground, Color background) {
      final a = foreground.computeLuminance();
      final b = background.computeLuminance();
      return (a > b ? a + .05 : b + .05) / (a > b ? b + .05 : a + .05);
    }

    expect(contrast(nightText, nightCanvas), greaterThanOrEqualTo(7));
    expect(contrast(nightMuted, nightCanvas), greaterThanOrEqualTo(4.5));
    expect(contrast(errorCoral, nightSurface), greaterThanOrEqualTo(4.5));
    expect(contrast(FlowColors.abyss, accentCyan), greaterThanOrEqualTo(4.5));
    expect(
      contrast(FlowColors.danger, nightSurface),
      greaterThanOrEqualTo(4.5),
    );
    expect(contrast(FlowColors.ice, nightSurface), greaterThanOrEqualTo(7));
    for (final accent in [flowBlue, accentCyan, sun]) {
      expect(contrast(nightCanvas, accent), greaterThanOrEqualTo(4.5));
    }
    expect(contrast(successBright, nightSurface), greaterThanOrEqualTo(4.5));
    expect(contrast(warningAmber, nightSurface), greaterThanOrEqualTo(4.5));
  });
  test('story sprite atlas metadata preserves frames, scale, and ground', () {
    expect(StoryZombieSprites.columns, 4);
    expect(StoryZombieSprites.rows, 4);
    expect(StoryZombieSprites.lanes, 5);
    expect(List.generate(5, StoryZombieSprites.laneForId).toSet(), {
      0,
      1,
      2,
      3,
      4,
    });
    expect(
      StoryZombieSprites.bottomForId(id: 0, ground: 100, bodyHeight: 100),
      150,
    );
    expect(
      StoryZombieSprites.bottomForId(id: 1, ground: 100, bodyHeight: 100),
      100,
    );
    expect(
      StoryZombieSprites.frameForProgress(
        variant: 0,
        id: 0,
        progress: 0,
        trackWidth: 300,
        bodyHeight: 100,
      ),
      0,
    );
    expect(
      StoryZombieSprites.frameForProgress(
        variant: 0,
        id: 0,
        progress: .01,
        trackWidth: 300,
        bodyHeight: 100,
      ),
      1,
    );
    expect(
      StoryZombieSprites.frameForProgress(
        variant: 3,
        id: 4,
        progress: 1,
        trackWidth: 300,
        bodyHeight: 100,
      ),
      12,
    );
    final geometry = StoryCombatGeometry(const Size(360, 240));
    expect(geometry.ground / geometry.height, closeTo(.22, .001));
    expect(
      geometry.heroHeight / geometry.zombieHeight,
      inInclusiveRange(.9, 1.1),
    );
  });
  testWidgets(
    '360px phone: start, incorrect feedback, pause, saved resume and summary',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = StudyController(
        MemoryRepository(),
        ContentBank(
          File('assets/content/laboratory.json').readAsStringSync(),
          pharmacologyJson: File(
            'assets/content/pharmacology.json',
          ).readAsStringSync(),
          includeDrafts: true,
        ),
        clock: FakeClock(),
      );
      await tester.runAsync(() async {
        await StorySprite.precacheAsset(StoryHeroSprites.asset);
      });
      useReducedMotionForSettlingHomeTests(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => c)],
          child: const MedicinaApp(),
        ),
      );
      await tester.pumpAndSettle();
      await capture(tester, 'home-phone');
      expect(tester.takeException(), isNull);
      expect(find.text('Activa lo que ya sabes'), findsNothing);
      expect(find.byKey(const Key('quick-start')), findsNothing);
      expect(find.text('Avance de Práctica'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      await tester.scrollUntilVisible(
        find.byKey(const Key('home-start-story')),
        300,
      );
      await tester.ensureVisible(find.byKey(const Key('home-start-story')));
      await tester.pumpAndSettle();
      expect(find.text('Comenzar historia'), findsOneWidget);
      await tester.tap(find.byKey(const Key('home-start-story')));
      await tester.pumpAndSettle();
      expect(find.text('Mundo 1 · Las Afueras'), findsOneWidget);
      await tapAppBack(tester);
      final historyBeforeExplore = c.history.toList();
      final campaignBeforeExplore = Map.of(c.storyProgress);
      await tester.tap(find.byKey(const Key('home-explore')));
      await tester.pumpAndSettle();
      expect(find.text('Explorar'), findsOneWidget);
      expect(find.text('Laboratorio'), findsOneWidget);
      await capture(tester, 'flow-theory-phone');
      await tester.tap(find.text('Laboratorio'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'contenido inexistente');
      await tester.pumpAndSettle();
      expect(find.text('No encontramos coincidencias'), findsOneWidget);
      await tester.tap(find.text('Limpiar búsqueda'));
      await tester.pumpAndSettle();
      expect(find.text('No encontramos coincidencias'), findsNothing);
      expect(find.byType(ExpansionTile), findsWidgets);
      await tester.tap(find.byType(ExpansionTile).hitTestable().first);
      await tester.pumpAndSettle();
      await capture(tester, 'flow-explore-laboratory-phone');
      await tester.tap(find.text('Fármacos'));
      await tester.pumpAndSettle();
      final pharmacologySearch = find.descendant(
        of: find.byKey(const Key('explore-pharmacology-search')),
        matching: find.byType(TextField),
      );
      await tester.enterText(pharmacologySearch, 'a');
      await tester.pumpAndSettle();
      expect(find.byType(ExpansionTile), findsWidgets);
      final drugTile = find.byType(ExpansionTile).hitTestable().first;
      await tester.tap(drugTile);
      await tester.pumpAndSettle();
      await capture(tester, 'flow-explore-pharmacology-phone');
      await tester.tap(drugTile);
      await tester.pumpAndSettle();
      final pharmacologyList = find.byKey(
        const Key('explore-pharmacology-list'),
      );
      await tester.drag(pharmacologyList, const Offset(0, -420));
      await tester.pumpAndSettle();
      final savedDrugOffset = tester
          .widget<ListView>(pharmacologyList)
          .controller!
          .offset;
      expect(savedDrugOffset, greaterThan(0));
      await tester.tap(find.text('Laboratorio'));
      await tester.pumpAndSettle();
      final laboratorySearch = find.descendant(
        of: find.byKey(const Key('explore-laboratory-search')),
        matching: find.byType(TextField),
      );
      await tester.enterText(laboratorySearch, 'calcio');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fármacos'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(pharmacologySearch).controller!.text,
        'a',
      );
      expect(
        tester.widget<ListView>(pharmacologyList).controller!.offset,
        closeTo(savedDrugOffset, 1),
      );
      await tapAppBack(tester);
      await tester.pumpAndSettle();
      expect(find.byType(TabBar), findsNothing);
      await tester.tap(find.byKey(const Key('home-explore')));
      await tester.pumpAndSettle();
      expect(tester.widget<TabBar>(find.byType(TabBar)).controller!.index, 0);
      await tester.tap(find.text('Fármacos'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(
              find.descendant(
                of: find.byKey(const Key('explore-pharmacology-search')),
                matching: find.byType(TextField),
              ),
            )
            .controller!
            .text,
        'a',
      );
      expect(
        tester
            .widget<ListView>(
              find.byKey(const Key('explore-pharmacology-list')),
            )
            .controller!
            .offset,
        closeTo(savedDrugOffset, 1),
      );
      await tester.tap(find.text('Teoría médica'));
      await tester.pumpAndSettle();
      expect(find.text('Razonamiento clínico'), findsOneWidget);
      final respiratory = find.text('Respiratorio');
      await tester.scrollUntilVisible(
        respiratory.hitTestable(),
        180,
        scrollable: find.descendant(
          of: find.byKey(const PageStorageKey('explore-medical-theory')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(respiratory);
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'La clindamicina tiene actividad',
          findRichText: true,
        ),
        findsOneWidget,
      );
      await tester.tap(respiratory);
      await tester.pumpAndSettle();
      final infectious = find.text('Infeccioso');
      await tester.ensureVisible(infectious);
      await tester.tap(infectious);
      await tester.pumpAndSettle();
      expect(find.text('Tuberculosis · Patrón meníngeo'), findsOneWidget);
      await tester.tap(infectious);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Endocrino'));
      await tester.pumpAndSettle();
      expect(
        find.text('Diabetes tipo 1 · Glicemia de ayuno e insulina basal'),
        findsOneWidget,
      );
      expect(c.session, isNull);
      expect(c.history, historyBeforeExplore);
      expect(c.storyProgress, campaignBeforeExplore);
      await tapAppBack(tester);
      await tester.drag(
        find.byKey(const Key('home-scroll')),
        const Offset(0, 900),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('home-practice')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fármacos'));
      await tester.pumpAndSettle();
      expect(
        find.text('Urgencias · Adultos · nombres genéricos'),
        findsOneWidget,
      );
      await capture(tester, 'flow-practice-pharmacology-phone');
      await tapAppBack(tester);
      await tapAppBack(tester);
      await tester.tap(find.byKey(const Key('home-practice')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Laboratorio'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Comenzar sesión'),
        500,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Comenzar sesión'));
      // La práctica actualiza el reloj mientras hay una pregunta activa, por
      // lo que pumpAndSettle nunca puede quedar inactivo en esta pantalla.
      await tester.pump(const Duration(milliseconds: 250));
      // La pantalla inicia el reloj en un callback posterior al primer frame.
      await tester.pump(const Duration(milliseconds: 50));
      await capture(tester, 'practice-phone');
      expect(tester.takeException(), isNull);
      final question = c.session!.question;
      if (question.presentationKind == 'range') {
        final fields = find.byType(TextField);
        final checkButton = tester.getRect(find.text('Comprobar intervalo'));
        expect(checkButton.bottom, lessThanOrEqualTo(640));
        await tester.enterText(fields.at(0), '0');
        await tester.enterText(fields.at(1), '0');
        await tester.tap(find.text('Comprobar intervalo'));
      } else {
        expect(c.canAnswer, isTrue, reason: 'session should be answerable');
        for (var i = 0; i < question.options.length; i++) {
          final option = find.byKey(ValueKey('answer-$i'));
          expect(option, findsOneWidget);
          expect(
            tester.widget<OutlinedButton>(option).onPressed,
            isNotNull,
            reason: 'answer $i should be enabled',
          );
          if (i == 0) {
            expect(tester.getRect(option).bottom, lessThanOrEqualTo(640));
          }
        }
        final wrong = question.options.firstWhere((a) => a != question.answer);
        await tester.ensureVisible(find.text(wrong));
        await tester.tap(find.text(wrong));
      }
      // Renderiza el feedback sin esperar a que el reloj periódico de la
      // sesión quede inactivo.
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('Vamos a afianzarlo'), findsOneWidget);
      expect(c.history.length, 1);
      await tester.ensureVisible(find.text('Continuar'));
      await tester.tap(find.text('Continuar'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byTooltip('Pausar sesión'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Guardar para después'));
      await capture(tester, 'flow-practice-pause-phone');
      await tester.tap(find.text('Guardar para después'));
      await tester.pumpAndSettle();
      await tapAppBack(tester);
      await tapAppBack(tester);
      expect(find.byKey(const Key('home-practice-action')), findsOneWidget);
      expect(find.text('Continuar práctica'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('home-practice-action')));
      await tester.tap(find.byKey(const Key('home-practice-action')));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byTooltip('Pausar sesión'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Terminar y ver resumen'));
      await tester.tap(find.text('Terminar y ver resumen'));
      await tester.pumpAndSettle();
      expect(find.text('Tu sesión'), findsOneWidget);
      expect(
        Theme.of(tester.element(find.text('Tu sesión'))).colorScheme.primary,
        accentViolet,
      );
      await capture(tester, 'summary-phone');
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'learning settings are reachable and update the controller policy',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = StudyController(MemoryRepository(), testBank());
      useReducedMotionForSettlingHomeTests(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => c)],
          child: const MedicinaApp(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open-settings')));
      await tester.pumpAndSettle();
      expect(find.text('Configuración de aprendizaje'), findsOneWidget);
      expect(find.text('90%'), findsWidgets);
      await capture(tester, 'flow-settings-phone');
      await tester.tap(find.text('85%').first);
      await tester.fling(find.byType(ListView), const Offset(0, -600), 1000);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar configuración'));
      await tester.pumpAndSettle();
      expect(c.policy.masteryAccuracyCutoff, .85);
      // Still on the settings screen (its app bar title).
      expect(find.text('Ajustes'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('una partida de Historia pendiente no bloquea Laboratorio', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = StudyController(
      MemoryRepository(),
      testBank(),
      clock: FakeClock(),
    );
    expect(
      await c.tryStartStoryStage(StoryWorldCatalog.world1.stages.first),
      isTrue,
    );
    final story = c.session!;
    useReducedMotionForSettlingHomeTests(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => c)],
        child: MaterialApp(
          theme: navigationTheme(),
          home: const Scaffold(body: LaboratoryScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final start = find.text('Comenzar sesión');
    await tester.scrollUntilVisible(
      start,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('Tienes una sesión pendiente'), findsOneWidget);
    await capture(
      tester,
      'flow-pending-dialog-phone',
      surface: find
          .ancestor(
            of: find.byType(AlertDialog),
            matching: find.byType(RepaintBoundary),
          )
          .last,
    );
    await tester.tap(find.byKey(const Key('pending-session-close')));
    // The practice screen keeps its clock running, so it never settles.
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.session!.id, isNot(story.id));
    expect(c.session!.purpose, isNot('story'));
    expect(c.session!.moduleId, 'laboratory');
    expect(tester.takeException(), isNull);
  });

  testWidgets('un informe con diez sesiones muestra cifras y fechas legibles', (
    tester,
  ) async {
    late AppDatabase db;
    await tester.runAsync(() async {
      db = AppDatabase(NativeDatabase.memory());
      final content = ContentBank(
        '{"version":"test","templates":[],"sources":[]}',
        clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
      );
      final q = content.instantiate(content.clinicalTemplates.first, Random(2));
      for (var i = 0; i < 10; i++) {
        final at = DateTime.utc(2026, 1, 1).add(Duration(days: i));
        final a = makeAttempt(q, correct: i.isEven, session: 'c$i', at: at);
        await db.save(
          StudySession(
            id: 'c$i',
            mode: 'study',
            moduleId: 'clinical',
            limit: 1,
            completed: true,
            completedAt: at,
            completionReason: 'natural',
            question: q,
            attempts: [a],
          ),
          attempt: a,
        );
      }
    });
    addTearDown(() => tester.runAsync(db.close));
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          studyProvider.overrideWith(
            (ref) => StudyController(db, testBank(), clock: FakeClock()),
          ),
        ],
        child: MaterialApp(
          theme: navigationTheme(),
          home: const LearningReportsScreen(),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.text('50%'), findsOneWidget);
    expect(find.text('10'), findsWidgets);
    expect(find.text('5 correctas'), findsOneWidget);
    expect(find.textContaining('T00:00'), findsNothing);
    expect(
      find.textContaining(RegExp(r'^Sesiones del \d\d/\d\d/\d{4} al ')),
      findsOneWidget,
    );
    await capture(tester, 'report-filled');
  });
  testWidgets('las pantallas caben con texto al 200 %, apaisado y tablet', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    useReducedMotionForSettlingHomeTests(tester);
    tester.view.devicePixelRatio = 1;

    final c = StudyController(
      MemoryRepository(),
      testBank(),
      clock: FakeClock(),
    );
    await c.addReviewFlag(
      question: (await c.start() ? c.session!.question : null)!,
      reason: 'Respuesta discutible',
    );
    c.questionVisible();
    await c.answer(c.session!.question.answer);
    await c.finish();
    final practice = c.session!;
    c.personalScores = [
      PersonalScoreRecord(
        sessionId: 's',
        score: 1840,
        completedAt: DateTime(2026, 12, 1),
        level: 2,
        mode: 'quick',
        questionLimit: 10,
        answeredCount: 10,
        scorePolicyVersion: 'v1',
      ),
    ];
    final story = StudyController(
      MemoryRepository(),
      testBank(),
      clock: FakeClock(),
    );
    await story.tryStartStoryStage(StoryWorldCatalog.world1.stages.first);
    await tester.runAsync(
      () => StorySprite.precacheAsset(StoryHeroSprites.asset),
    );

    // One scope per controller: a new scope would dispose it.
    final groups = <(StudyController, Map<String, Widget>)>[
      (
        c,
        {
          'laboratorio': const Scaffold(body: LaboratoryScreen()),
          'clínica': const Scaffold(body: ClinicalAreaScreen()),
          'fármacos': const Scaffold(body: PharmacologyScreen()),
          'ajustes': const LearningSettingsScreen(),
          'practicar': const PracticeHubScreen(),
          'progreso': const Scaffold(body: ProgressScreen()),
          'puntajes': const PersonalScoresScreen(),
          'observaciones': const ReviewFlagsScreen(),
          'resumen': SummaryScreen(session: practice),
        },
      ),
      (story, {'historia': StoryResultScreen(session: story.session!)}),
    ];
    for (final (controller, screens) in groups) {
      final overrides = [studyProvider.overrideWith((ref) => controller)];
      for (final (size, scale) in [
        (const Size(360, 740), 2.0),
        (const Size(740, 360), 1.0),
        (const Size(1024, 768), 1.0),
      ]) {
        tester.view.physicalSize = size;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        for (final MapEntry(key: name, value: screen) in screens.entries) {
          await tester.pumpWidget(
            ProviderScope(
              overrides: overrides,
              child: MaterialApp(
                key: ValueKey('$name-$size-$scale'),
                theme: navigationTheme(),
                home: screen,
              ),
            ),
          );
          await tester.pump(const Duration(seconds: 1));
          expect(
            tester.takeException(),
            isNull,
            reason: '$name at $size, text x$scale',
          );
        }
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('un caso clínico largo deja todas las respuestas a la vista', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    useReducedMotionForSettlingHomeTests(tester);
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    // The case from a phone report: five options, two of them two lines long.
    final question = bank.instantiate(
      bank.clinicalTemplates.firstWhere(
        (item) => (item['prompt'] as String).contains(
          'recién nacido prematuro solicita',
        ),
      ),
      Random(0),
    );
    for (final size in const [Size(360, 640), Size(360, 740), Size(412, 915)]) {
      tester.view.physicalSize = size;
      // A new scope disposes its controller, so each size gets its own.
      final c = StudyController(MemoryRepository(), bank, clock: FakeClock());
      c.session = StudySession(
        id: 's-largo',
        mode: 'quick',
        moduleId: 'clinical',
        limit: 336,
        remainingPracticeMs: 600000,
        question: question,
        performanceFilter: 'unpracticed',
      );
      c.questionVisible();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            theme: navigationTheme(),
            home: const RepaintBoundary(child: PracticeScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: '$size');
      for (final option in question.options) {
        expect(
          tester.getRect(find.text(option)).bottom,
          lessThanOrEqualTo(size.height),
          reason: '«$option» queda fuera de la pantalla en $size',
        );
      }
      expect(find.text('TAREA 1'), findsOneWidget);
      if (size.height == 740) await capture(tester, 'clinical-long-case-phone');
      // After answering, the explanation and «Continuar» must be reachable too.
      await tester.tap(find.text(question.options.first));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull, reason: 'respondida $size');
      expect(
        tester.getRect(find.text('Continuar')).bottom,
        lessThanOrEqualTo(size.height),
        reason: 'Continuar fuera de la pantalla en $size',
      );
      if (size.height == 740) {
        await capture(tester, 'clinical-long-case-answered-phone');
      }
      await tester.pumpWidget(const SizedBox());
    }

    // Four options with one long dose: two columns would make every tile
    // that tall, so they stack in one column and fit a small phone.
    tester.view.physicalSize = const Size(360, 640);
    final pharmBank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      pharmacologyJson: File(
        'assets/content/pharmacology.json',
      ).readAsStringSync(),
    );
    final dose = pharmBank.instantiate(
      pharmBank.templates.firstWhere(
        (item) => item['id'] == 'dose_procainamide_stable_wide_qrs',
      ),
      Random(0),
    );
    final c = StudyController(
      MemoryRepository(),
      pharmBank,
      clock: FakeClock(),
    );
    c.session = StudySession(
      id: 's-dosis',
      mode: 'quick',
      moduleId: 'pharmacology',
      limit: 10,
      question: dose,
    );
    c.questionVisible();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => c)],
        child: MaterialApp(
          theme: navigationTheme(),
          home: const PracticeScreen(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    for (final option in dose.options) {
      expect(
        tester.getRect(find.text(option)).bottom,
        lessThanOrEqualTo(640),
        reason: '«$option» queda fuera en 360x640',
      );
    }
  });

  testWidgets('observaciones y puntajes caben en un teléfono de 360 px', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = StudyController(
      MemoryRepository(),
      testBank(),
      clock: FakeClock(),
    );
    await c.start();
    c.questionVisible();
    await c.addReviewFlag(
      question: c.session!.question,
      reason: 'Respuesta discutible',
      note: 'Revisar la guía vigente.',
    );
    c.personalScores = [
      for (var i = 0; i < 4; i++)
        PersonalScoreRecord(
          sessionId: 's$i',
          score: 1840 - i * 215,
          completedAt: DateTime(2026, 12, 1 + i, 21, 5),
          level: 2,
          mode: 'quick',
          questionLimit: 10,
          answeredCount: 10,
          scorePolicyVersion: 'v1',
        ),
    ];
    Future<void> show(Widget screen, String name) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => c)],
          child: MaterialApp(theme: navigationTheme(), home: screen),
        ),
      );
      await tester.pumpAndSettle();
      await capture(tester, name);
      expect(tester.takeException(), isNull);
    }

    await show(const ReviewFlagsScreen(), 'flow-review-flags-phone');
    expect(find.text('Respuesta discutible'), findsOneWidget);
    expect(find.text('Pendientes · 1'), findsOneWidget);
    await show(const PersonalScoresScreen(), 'flow-personal-scores-phone');
    expect(find.text('1.840 pts', findRichText: true), findsOneWidget);
  });

  testWidgets('transición de Inicio a Práctica con movimiento activo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudyController(MemoryRepository(), testBank());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: const RepaintBoundary(
          key: Key('flow-transition-capture'),
          child: MedicinaApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-practice')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 110));
    final title = find.text('Practicar');
    final slide = find.ancestor(
      of: title,
      matching: find.byType(SlideTransition),
    );
    expect(slide, findsWidgets);
    expect(
      tester.widget<SlideTransition>(slide.first).position.value.dy,
      greaterThan(0),
    );
    await capture(
      tester,
      'flow-practice-transition-midpoint',
      surface: find.byKey(const Key('flow-transition-capture')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Clínica').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tapAppBack(tester);
    expect(
      find.byKey(const Key('home-practice')).hitTestable(),
      findsOneWidget,
    );
  });
  test('el índice distribuido permite cargar todos los bancos clínicos', () {
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalIndexJson: File(
        'assets/content/clinical_index.json',
      ).readAsStringSync(),
    );
    expect(bank.clinicalAreas, isNotEmpty);
    for (final area in bank.clinicalAreas) {
      final id = area['id'] as String;
      final source = File(area['asset'] as String).readAsStringSync();
      bank.installClinicalChunk(id, jsonDecode(source) as Map<String, dynamic>);
      expect(bank.loadedClinicalCategories, contains(id));
    }
  });
  testWidgets('captura el selector de Clínica en tablet y teléfono', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = StudyController(
      MemoryRepository(),
      ContentBank(
        File('assets/content/laboratory.json').readAsStringSync(),
        clinicalIndexJson: File(
          'assets/content/clinical_index.json',
        ).readAsStringSync(),
      ),
    );
    for (final (size, name) in [
      (const Size(1024, 768), 'flow-clinica-selector-tablet'),
      (const Size(360, 640), 'flow-clinica-selector-phone'),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => controller)],
          child: MaterialApp(
            theme: appTheme(),
            home: Scaffold(
              appBar: AppBar(title: const Text('Clínica')),
              body: const ClinicalAreaScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Repaso por ensayos'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, name);
    }
  });
  testWidgets('tablet layout and home cards fit available space', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = StudyController(MemoryRepository(), testBank());
    useReducedMotionForSettlingHomeTests(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => c)],
        child: const MedicinaApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byKey(const Key('home-history')), findsOneWidget);
    await capture(tester, 'home-tablet');
    await tester.tap(find.byKey(const Key('home-practice')));
    await tester.pumpAndSettle();
    await capture(tester, 'flow-practice-hub-tablet');
    await tester.tap(find.text('Laboratorio'));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué quieres practicar?'), findsOneWidget);
    await capture(tester, 'flow-practice-laboratory-tablet');
    await tester.scrollUntilVisible(
      find.byType(LevelProgressBar),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byType(LevelProgressBar), findsOneWidget);
    await tester.tap(find.byType(LevelProgressBar));
    await tester.pumpAndSettle();
    expect(find.text('Tu progreso de aprendizaje'), findsOneWidget);
    expect(find.textContaining('N1 ·'), findsWidgets);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tapAppBack(tester);
    await tapAppBack(tester);
    await tester.tap(find.byKey(const Key('open-settings')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Progreso detallado'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await capture(tester, 'progress-tablet');
  });
  testWidgets('home layout adapts to landscape without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(740, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = StudyController(MemoryRepository(), testBank());
    useReducedMotionForSettlingHomeTests(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => c)],
        child: const MedicinaApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-progress-ring')), findsOneWidget);
    expect(find.byKey(const Key('home-practice')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('home-explore')), 220);
    expect(find.byKey(const Key('home-explore')), findsOneWidget);
    final startStory = find.byKey(const Key('home-start-story'));
    await tester.scrollUntilVisible(
      startStory,
      220,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('home-scroll')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.ensureVisible(startStory);
    await tester.pump();
    await tester.ensureVisible(startStory);
    await tester.pumpAndSettle();
    expect(tester.getRect(startStory).bottom, lessThanOrEqualTo(360));
    expect(tester.takeException(), isNull);
    await capture(tester, 'home-landscape');
  });
  testWidgets(
    'home keeps ambient motion still when reduced motion is enabled',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final c = StudyController(MemoryRepository(), testBank());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => c)],
          child: const MedicinaApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home-progress-ring')), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.binding.hasScheduledFrame, isFalse);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('home scrolls without clipping at enlarged text size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final c = StudyController(MemoryRepository(), testBank());
    useReducedMotionForSettlingHomeTests(tester);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => c)],
        child: const MedicinaApp(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('home-progress-ring')),
      200,
    );
    expect(find.text('Avance de Práctica'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.byKey(const Key('home-history')), 300);
    await tester.pumpAndSettle();
    expect(find.text('Historia'), findsOneWidget);
    expect(find.byKey(const Key('home-history')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('home entrance and particle wave animate while visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = StudyController(MemoryRepository(), testBank());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => c)],
        child: const MedicinaApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.byKey(const Key('home-progress-ring')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('home-history')), 300);
    expect(find.byKey(const Key('home-history')), findsOneWidget);
    // Home's imagery is now drawn (helix, glyphs, Story sprite), not raster.
    expect(find.byType(StorySprite), findsWidgets);
    expect(
      tester.getSize(find.byType(StorySprite).first).height,
      greaterThan(0),
    );
    expect(tester.binding.hasScheduledFrame, isTrue);
    await capture(tester, 'home-animated-phone');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
  testWidgets('pharmacology correct feedback stays until Continue is tapped', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      pharmacologyJson: File(
        'assets/content/pharmacology.json',
      ).readAsStringSync(),
      includeDrafts: true,
    );
    final c = StudyController(MemoryRepository(), bank, clock: FakeClock());
    await c.start(level: 1, moduleId: 'pharmacology');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => c)],
        child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
      ),
    );
    await tester.pump();

    final question = c.session!.question;
    if (question.presentationKind == 'multi_select') {
      await c.answerMultiple(question.correctAnswers.toSet());
    } else {
      await c.answer(question.answer);
    }
    await tester.pump();
    expect(c.session!.attempts.last.correct, isTrue);
    final explanation =
        pharmacologyRationaleFor(
          question.conceptId,
          questionExplanation: question.explanation,
        ) ??
        question.explanation;
    expect(find.text(explanation), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(c.session!.question.id, question.id);
    expect(c.session!.answered, isTrue);
    expect(find.text(explanation), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await tester.pump();
    expect(c.session!.question.id, isNot(question.id));
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('celebra cuando una pregunta clínica se aprende', (tester) async {
    const audioChannel = MethodChannel('elementary/practice_audio');
    final sounds = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      audioChannel,
      (call) async {
        sounds.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        audioChannel,
        null,
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final controller = StudyController(
      MemoryRepository(),
      bank,
      clock: FakeClock(),
    );
    await controller.start(moduleId: 'clinical');
    final question = controller.session!.question;
    final before = DateTime.now().subtract(const Duration(hours: 2));
    for (var i = 0; i < 2; i++) {
      controller.history.add(
        Attempt(
          id: 'previous-$i',
          sessionId: 'previous-$i',
          mode: 'quick',
          question: question,
          selected: question.answer,
          elapsedMs: 1000,
          timedOut: false,
          at: before.add(Duration(minutes: i)),
          masteryBefore: 0,
          masteryAfter: 0,
        ),
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
      ),
    );
    await tester.pump();
    await controller.answer(question.answer);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('¡Pregunta aprendida!'), findsOneWidget);
    expect(sounds.where((method) => method == 'mastery'), hasLength(1));
    await tester.pump(const Duration(milliseconds: 100));
    expect(sounds.where((method) => method == 'mastery'), hasLength(1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('el sonido acompaña la consolidación clínica', (tester) async {
    const channel = MethodChannel('elementary/practice_audio');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final controller = StudyController(
      MemoryRepository(),
      bank,
      clock: FakeClock(),
    );
    await controller.start(moduleId: 'clinical');
    final question = controller.session!.question;
    final before = DateTime.now().subtract(const Duration(hours: 30));
    for (var i = 0; i < 3; i++) {
      controller.history.add(
        Attempt(
          id: 'old-$i',
          sessionId: 'old-$i',
          mode: 'quick',
          question: question,
          selected: question.answer,
          elapsedMs: 1000,
          timedOut: false,
          at: before.add(Duration(hours: i)),
          masteryBefore: 0,
          masteryAfter: 0,
        ),
      );
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
      ),
    );
    await tester.pump();
    await controller.answer(question.answer);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('¡Pregunta consolidada!'), findsOneWidget);
    expect(calls.where((method) => method == 'mastery'), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('las rachas reproducen las tres fanfarrias en orden', (
    tester,
  ) async {
    const channel = MethodChannel('elementary/practice_audio');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final controller = StudyController(
      MemoryRepository(),
      bank,
      clock: FakeClock(),
    );
    await controller.start(moduleId: 'clinical');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
      ),
    );
    await tester.pump();
    for (var i = 0; i < 9; i++) {
      await controller.answer(controller.session!.question.answer);
      await tester.pump();
      if (i < 8) {
        await controller.advance();
        await tester.pump();
      }
    }
    expect(calls.where((call) => call.startsWith('fanfare_')).toList(), [
      'fanfare_f',
      'fanfare_g',
      'fanfare_a',
    ]);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('al completar la sesión suena una sola vez', (tester) async {
    const channel = MethodChannel('elementary/practice_audio');
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final controller = StudyController(
      MemoryRepository(),
      bank,
      clock: FakeClock(),
    );
    await controller.start(moduleId: 'clinical', sessionLimit: 1);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
      ),
    );
    await tester.pump();
    await controller.answer(controller.session!.question.answer);
    await tester.pump();
    await controller.advance();
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.text('Tu sesión'), findsOneWidget);
    expect(calls.where((call) => call == 'session_complete'), hasLength(1));
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('diez minutos solo ofrece preguntas sin practicar', (
    tester,
  ) async {
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final controller = StudyController(
      MemoryRepository(),
      bank,
      clock: FakeClock(),
    );
    final practicedTemplate = bank.templates.firstWhere(
      (item) =>
          item['moduleId'] == 'clinical' && item['clinicalTheme'] == 'asma',
    );
    final practiced = bank.instantiate(practicedTemplate, Random(3));
    controller.history.add(
      Attempt(
        id: 'practiced',
        sessionId: 'old',
        mode: 'quick',
        question: practiced,
        selected: practiced.answer,
        elapsedMs: 1000,
        timedOut: false,
        at: DateTime.now(),
        masteryBefore: 0,
        masteryAfter: 0,
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: MaterialApp(theme: appTheme(), home: const ClinicalScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final folder = find.byKey(
      const PageStorageKey('clinical-folder-respiratorio'),
    );
    await tester.ensureVisible(folder);
    await tester.tap(folder);
    await tester.pumpAndSettle();
    final obstructive = find.byKey(
      const PageStorageKey('clinical-folder-obstructivas_y_funcion_pulmonar'),
    );
    if (obstructive.evaluate().isNotEmpty) {
      await tester.ensureVisible(obstructive);
      await tester.tap(obstructive);
      await tester.pumpAndSettle();
    }
    final theme = find.byKey(const Key('clinical-theme-asma'));
    await tester.ensureVisible(theme);
    await tester.tap(theme);
    await tester.pumpAndSettle();
    final type = find.byKey(const Key('clinical-session-timed_unpracticed'));
    await tester.ensureVisible(type);
    await tester.pumpAndSettle();
    await tester.tap(type);
    await tester.pumpAndSettle();
    final start = find.byKey(const Key('clinical-start'));
    await tester.ensureVisible(start);
    await tester.pumpAndSettle();
    await tester.tap(start);
    await tester.pump(const Duration(milliseconds: 300));
    final session = controller.session!;
    expect(session.performanceFilter, 'unpracticed');
    expect(session.remainingPracticeMs, 600000);
    expect(session.limit, greaterThan(10));
    expect(session.question.templateId, isNot(practiced.templateId));
    expect(
      StudySession.fromJson(session.toJson()).performanceFilter,
      'unpracticed',
    );
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Clínica habilita alternativas al mostrar cada pregunta', (
    tester,
  ) async {
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final controller = StudyController(
      MemoryRepository(),
      bank,
      clock: FakeClock(),
    );
    await controller.start(moduleId: 'clinical', sessionLimit: 2);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.canAnswer, isTrue);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const Key('answer-0')))
          .onPressed,
      isNotNull,
    );
    final first = controller.session!.question;
    await controller.answer(first.answer);
    await tester.pump();
    await controller.advance();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(controller.session!.question.id, isNot(first.id));
    expect(controller.canAnswer, isTrue);
    expect(
      tester
          .widget<OutlinedButton>(find.byKey(const Key('answer-0')))
          .onPressed,
      isNotNull,
    );
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'guardar el tiempo no desplaza alternativas ni retrocede el reloj',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      final bank = ContentBank(
        File('assets/content/laboratory.json').readAsStringSync(),
        clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
      );
      final repository = DelayedCheckpointRepository();
      final controller = StudyController(repository, bank, clock: FakeClock());
      await controller.start(moduleId: 'clinical', practiceDurationMs: 600000);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => controller)],
          child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
        ),
      );
      await tester.pump();
      controller.questionVisible();
      final answer = find.byKey(const ValueKey('answer-0'));
      final baseline = tester.getRect(answer);
      repository.gate = Completer<void>();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5100)),
      );
      final before = controller.practiceRemainingMs!;
      controller.checkTimeout();
      expect(controller.isTimerCheckpoint, isTrue);
      expect(controller.practiceRemainingMs, lessThanOrEqualTo(before));
      await tester.pump();
      expect(find.text('Guardando…'), findsNothing);
      expect(tester.getRect(answer), baseline);
      repository.gate!.complete();
      await tester.pump();
      await tester.pump();
      expect(controller.isTimerCheckpoint, isFalse);
      expect(tester.getRect(answer), baseline);
      await tester.pumpWidget(const SizedBox());
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    },
  );
  testWidgets('activar lápiz mantiene las alternativas inmóviles', (
    tester,
  ) async {
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    for (final size in [const Size(1200, 800), const Size(800, 1200)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      final controller = StudyController(
        MemoryRepository(),
        bank,
        clock: FakeClock(),
      );
      await controller.start(moduleId: 'clinical');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => controller)],
          child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      final option = find.byKey(const ValueKey('answer-0'));
      final scroll = tester
          .widget<SingleChildScrollView>(
            find.byKey(const ValueKey('practice-question-scroll')),
          )
          .controller!;
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
      final baseline = tester.getRect(option);
      final answerRects = <Finder, Rect>{
        for (var i = 0; i < controller.session!.question.options.length; i++)
          find.byKey(ValueKey('answer-$i')): tester.getRect(
            find.byKey(ValueKey('answer-$i')),
          ),
      };
      void checkAnswers() {
        for (final entry in answerRects.entries) {
          expect(
            tester.getRect(entry.key),
            entry.value,
            reason: 'answer moved while using the pen, size $size',
          );
        }
      }

      final offset = scroll.offset;
      await tester.tap(find.byTooltip('Herramientas de anotación'));
      for (final time in [0, 16, 50, 200, 500]) {
        await tester.pump(Duration(milliseconds: time));
        expect(
          tester.getRect(option),
          baseline,
          reason: 'size $size at $time ms',
        );
        expect(scroll.offset, offset, reason: 'scroll size $size at $time ms');
      }
      // Reproduce pen hover and drawing over an answer, not just the toolbar.
      final pen = await tester.createGesture(kind: ui.PointerDeviceKind.stylus);
      await pen.addPointer(location: tester.getCenter(option));
      await pen.moveTo(tester.getCenter(option));
      await tester.pump(const Duration(milliseconds: 16));
      checkAnswers();
      await pen.down(tester.getCenter(option));
      for (final delta in [const Offset(12, 3), const Offset(24, 6)]) {
        await pen.moveTo(tester.getCenter(option) + delta);
        await tester.pump(const Duration(milliseconds: 16));
        checkAnswers();
        expect(scroll.offset, offset);
      }
      await pen.up();
      await tester.pump(const Duration(milliseconds: 200));
      checkAnswers();
      expect(controller.session!.answered, isFalse);
      await pen.removePointer();
      await tester.tap(find.byTooltip('Herramientas de anotación'));
      await tester.pump();
      expect(tester.getRect(option), baseline);
      expect(scroll.offset, offset);
      await tester.pumpWidget(const SizedBox());
    }
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
  testWidgets('las carpetas clínicas se abren contraídas', (tester) async {
    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final controller = StudyController(
      MemoryRepository(),
      bank,
      clock: FakeClock(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: MaterialApp(
          theme: appTheme(),
          home: Scaffold(
            appBar: AppBar(title: const Text('Clínica')),
            body: const ClinicalScreen(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('clinical-theme-asma')), findsNothing);
    await tester.tap(
      find.byKey(const PageStorageKey('clinical-folder-respiratorio')),
    );
    await tester.pumpAndSettle();
    final obstructive = find.byKey(
      const PageStorageKey('clinical-folder-obstructivas_y_funcion_pulmonar'),
    );
    if (obstructive.evaluate().isNotEmpty) {
      await tester.ensureVisible(obstructive);
      await tester.tap(obstructive);
      await tester.pumpAndSettle();
    }
    expect(find.byKey(const Key('clinical-theme-asma')), findsOneWidget);
    final asma = find.byKey(const Key('clinical-theme-asma'));
    await tester.ensureVisible(asma);
    await tester.tap(asma);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('clinical-start')).hitTestable(),
      findsOneWidget,
    );
    await capture(tester, 'flow-clinica-configurar-tablet');
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('Urología se selecciona dentro de Cirugía', (tester) async {
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final controller = StudyController(
      MemoryRepository(),
      bank,
      clock: FakeClock(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: MaterialApp(theme: appTheme(), home: const ClinicalScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final surgery = find.byKey(const PageStorageKey('clinical-folder-cirugia'));
    await tester.ensureVisible(surgery);
    await tester.pumpAndSettle();
    await tester.tap(surgery);
    await tester.pumpAndSettle();
    final urology = find.byKey(
      const PageStorageKey('clinical-folder-urologia'),
    );
    await tester.ensureVisible(urology);
    await tester.pumpAndSettle();
    expect(urology, findsOneWidget);
    expect(
      find.byKey(const Key('clinical-theme-urologia_hematuria')),
      findsNothing,
    );
    await tester.tap(urology);
    await tester.pumpAndSettle();
    final topic = find.byKey(const Key('clinical-theme-urologia_hematuria'));
    await tester.ensureVisible(topic);
    await tester.pumpAndSettle();
    await tester.tap(topic);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(topic).value, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('CL-2782 muestra la tabla de prueba diagnóstica', (tester) async {
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final template = bank.clinicalTemplates.firstWhere(
      (item) => item['sourceMetadata']['shortCode'] == 'CL-2782',
    );
    final controller = StudyController(
      MemoryRepository(),
      bank,
      clock: FakeClock(),
    );
    await controller.start(
      moduleId: 'clinical',
      concepts: {template['conceptId'] as String},
    );
    final question = controller.session!.question;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
      ),
    );
    await tester.pump();
    final prompt = find.byKey(ValueKey(('prompt', question.id)));
    final table = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName ==
              'assets/content/clinical_images/cl-2782-tabla.png',
    );
    expect(table, findsOneWidget);
    expect(tester.getTopLeft(prompt).dy, lessThan(tester.getTopLeft(table).dy));
    await capture(tester, 'flow-clinical-question');
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('CL-220 muestra la impedanciometría dentro del enunciado', (
    tester,
  ) async {
    final bank = ContentBank(
      File('assets/content/laboratory.json').readAsStringSync(),
      clinicalJson: File('assets/content/clinical.json').readAsStringSync(),
    );
    final template = bank.clinicalTemplates.firstWhere(
      (item) => item['sourceMetadata']['shortCode'] == 'CL-220',
    );
    final controller = StudyController(
      MemoryRepository(),
      bank,
      clock: FakeClock(),
    );
    await controller.start(
      moduleId: 'clinical',
      concepts: {template['conceptId'] as String},
    );
    final question = controller.session!.question;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => controller)],
        child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
      ),
    );
    await tester.pump();
    final before = find.byKey(ValueKey(('prompt', question.id)));
    final after = find.byKey(ValueKey(('prompt-after-image', question.id)));
    final image = find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName ==
              'assets/content/clinical_images/cl-220-impedanciometria.png',
    );
    expect(before, findsOneWidget);
    expect(image, findsOneWidget);
    expect(after, findsOneWidget);
    expect(tester.getTopLeft(before).dy, lessThan(tester.getTopLeft(image).dy));
    expect(tester.getTopLeft(image).dy, lessThan(tester.getTopLeft(after).dy));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'large text and landscape render long patterns without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final c = StudyController(
        MemoryRepository(),
        testBank(),
        clock: FakeClock(),
      );
      await c.start(level: 4);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            theme: appTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.8)),
              child: child!,
            ),
            home: const PracticeScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const ValueKey('answer-3')));
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      tester.view.physicalSize = const Size(740, 360);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'zombie renders, pauses on background and requires explicit resume',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final clock = FakeClock();
      final c = StudyController(MemoryRepository(), testBank(), clock: clock);
      await c.start(mode: 'zombie');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => c)],
          child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 50));
      expect(
        tester.widget<ZombieLane>(find.byType(ZombieLane)).compact,
        isTrue,
      );
      final question = c.session!.question;
      if (question.presentationKind != 'range') {
        for (var i = 0; i < question.options.length; i++) {
          final option = find.byKey(ValueKey('answer-$i'));
          expect(option, findsOneWidget);
          expect(tester.getRect(option).bottom, lessThanOrEqualTo(640));
        }
      }
      clock.ms = 3000;
      await tester.pump(const Duration(milliseconds: 60));
      await capture(tester, 'zombie-phone');
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpAndSettle();
      expect(c.paused, true);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      // Flutter's lifecycle dispatcher requires an inactive transition
      // between a background pause and the next resumed state.
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(c.paused, true);
      expect(find.text('Seguir practicando'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('story battle fits its question and answers on a 360x640 phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = StudyController(
      MemoryRepository(),
      testBank(),
      clock: FakeClock(),
    );
    await c.tryStartStoryStage(StoryWorldCatalog.world1.stages.first);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.runAsync(() async {
      await StorySprite.precacheAsset(StoryHeroSprites.asset);
      await StorySprite.precacheAsset(StoryHeroSprites.asset);
      await StorySprite.precacheAsset(StoryZombieSprites.asset);
      await precacheImage(
        const AssetImage('assets/story/world1-combat-arena-v2.png'),
        tester.element(find.byType(SizedBox).first),
      );
      await precacheImage(
        const AssetImage('assets/story/world1-combat-foreground-v1.png'),
        tester.element(find.byType(SizedBox).first),
      );
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => c)],
        child: MaterialApp(theme: appTheme(), home: const PracticeScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    expect(find.byType(StoryCombatLane), findsOneWidget);
    expect(
      find.byKey(ValueKey('story-prompt-${c.session!.question.id}')),
      findsOneWidget,
    );
    expect(c.session!.concepts, hasLength(5));
    expect(c.storyPreparing, true);
    expect(c.canAnswer, false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    await capture(tester, 'story-mask-preparation-phone');
    int firstZombieFrame() => tester
        .widgetList<StorySprite>(find.byType(StorySprite))
        .firstWhere((sprite) => sprite.asset == StoryZombieSprites.asset)
        .frame;
    int preparationMaskFrame() => tester
        .widgetList<StorySprite>(find.byType(StorySprite))
        .firstWhere((sprite) => sprite.asset == StoryHeroSprites.asset)
        .frame;

    final preparingWalkFrame = firstZombieFrame();
    await tester.pump(const Duration(milliseconds: 450));
    expect(firstZombieFrame(), preparingWalkFrame);
    final laneState = tester.state(find.byType(StoryCombatLane));
    final beforePause = preparationMaskFrame();
    final questionId = c.session!.question.id;
    final zombies = c.session!.storyCombat;
    c.pause();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.state(find.byType(StoryCombatLane)), same(laneState));
    expect(preparationMaskFrame(), beforePause);
    c.resume();
    await tester.pump();
    expect(preparationMaskFrame(), beforePause);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump();
    expect(c.storyPreparing, false);
    expect(c.canAnswer, true);
    expect(c.session!.question.id, questionId);
    await capture(tester, 'story-prepared-phone');
    final initialWalkFrame = firstZombieFrame();
    final progressedCombat = c.session!.storyCombat!.tick(1000);
    c.session = c.session!.copy(
      storyCombat: progressedCombat,
      lives: progressedCombat.lives,
    );
    c.notifyListeners();
    await tester.pump();
    expect(firstZombieFrame(), isNot(initialWalkFrame));
    expect(c.session!.storyCombat!.lives, zombies!.lives);
    c.pause();
    await tester.pump();
    c.resume();
    await tester.pump();
    expect(c.storyPreparing, true);
    expect(c.canAnswer, false);
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pump();
    expect(c.storyPreparing, false);
    for (var i = 0; i < c.session!.question.options.length; i++) {
      final option = find.byKey(ValueKey('answer-$i'));
      expect(option, findsOneWidget);
      expect(tester.getRect(option).bottom, lessThanOrEqualTo(640));
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'story map keeps heroine on current stage while browsing and resizing',
    (tester) async {
      final c = StudyController(
        MemoryRepository(),
        testBank(),
        clock: FakeClock(),
      );
      final stages = StoryWorldCatalog.world1.stages;
      c.storyProgress[stages.first.id] = StoryStageProgress(
        worldId: StoryWorldCatalog.world1.id,
        stageId: stages.first.id,
        bestStars: 3,
      );
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.runAsync(() async {
        await precacheImage(
          AssetImage(StoryWorldCatalog.world1.backgroundAsset),
          tester.element(find.byType(SizedBox).first),
        );
        await StorySprite.precacheAsset(StoryHeroSprites.asset);
      });
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      for (final size in [
        const Size(360, 640),
        const Size(640, 360),
        const Size(900, 700),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          ProviderScope(
            overrides: [studyProvider.overrideWith((ref) => c)],
            child: MaterialApp(theme: appTheme(), home: const StoryMapScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          Theme.of(tester.element(find.text('Jugar'))).colorScheme.primary,
          sun,
        );
        final hero = find.byKey(const ValueKey('story-map-hero'));
        final original = tester.getTopLeft(hero);
        await tester.tap(find.byKey(const ValueKey('story-stage-2')));
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(hero), original);
        await capture(tester, 'story-map-${size.width.toInt()}');
        expect(tester.takeException(), isNull);
      }
      // Enlarged text keeps the map scrollable and its stage control reachable.
      tester.view.physicalSize = const Size(360, 640);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => c)],
          child: MaterialApp(
            theme: appTheme(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.6)),
              child: child!,
            ),
            home: const StoryMapScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Jugar'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('story results retain the gold campaign accent', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final c = StudyController(
      MemoryRepository(),
      testBank(),
      clock: FakeClock(),
    );
    await c.tryStartStoryStage(StoryWorldCatalog.world1.stages.first);
    await tester.runAsync(() async {
      await StorySprite.precacheAsset(StoryHeroSprites.asset);
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [studyProvider.overrideWith((ref) => c)],
        child: MaterialApp(
          theme: appTheme(),
          home: StoryResultScreen(session: c.session!),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await capture(tester, 'story-result-phone');
    expect(find.text('Resultado de etapa'), findsOneWidget);
    expect(
      Theme.of(
        tester.element(find.text('Resultado de etapa')),
      ).colorScheme.primary,
      sun,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
  test(
    'map geometry keeps nodes and heroine tied to landscape coordinates',
    () {
      for (final viewport in [
        const Size(360, 420),
        const Size(640, 150),
        const Size(900, 600),
      ]) {
        final geometry = StoryMapGeometry(viewport);
        expect(geometry.size.width / geometry.size.height, 3);
        for (var stage = 1; stage <= 10; stage++) {
          final node = geometry.node(stage);
          final feet = geometry.heroFeet(stage);
          expect(feet.dx, lessThan(node.dx - 26));
          if (stage > 1) {
            expect(
              feet.dx - 26.4,
              greaterThan(geometry.node(stage - 1).dx + 26),
            );
          }
          expect(feet.dy, greaterThan(88));
          expect(node.dx + 30, lessThan(geometry.size.width));
        }
      }
      expect(storyTimeLabel(4500), '4,5');
      expect(storyTimeLabel(10000), '10');
    },
  );
  testWidgets(
    'reduced motion skips mask preparation once and only after resume',
    (tester) async {
      await tester.runAsync(() async {
        await StorySprite.precacheAsset(StoryHeroSprites.asset);
      });
      var completed = 0;
      Widget lane(bool paused) => MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: SizedBox(
            width: 360,
            height: 240,
            child: StoryCombatLane(
              state: StoryCombatState.start(
                StoryWorldCatalog.world1.stages.first,
              ),
              attackEvents: const [],
              onAttackFinished: (_) {},
              preparing: true,
              paused: paused,
              onPreparationFinished: () => completed++,
            ),
          ),
        ),
      );
      await tester.pumpWidget(lane(true));
      await tester.pump();
      expect(completed, 0);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is StorySprite && widget.asset == StoryHeroSprites.asset,
        ),
        findsOneWidget,
      );
      await tester.pumpWidget(lane(false));
      await tester.pump();
      expect(completed, 1);
      await tester.pumpWidget(lane(false));
      await tester.pump();
      expect(completed, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('story firing atlas plays all eight aligned frames', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await StorySprite.precacheAsset(StoryHeroSprites.asset);
    });
    final stage = StoryWorldCatalog.world1.stages.first;
    final finished = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 360,
          height: 260,
          child: RepaintBoundary(
            child: StoryCombatLane(
              state: StoryCombatState.start(stage).copy(zombies: const []),
              attackEvents: const [
                StoryAttackEvent(
                  attemptId: 'shot-1',
                  targetZombieId: 0,
                  targetProgress: .12,
                ),
              ],
              onAttackFinished: finished.add,
            ),
          ),
        ),
      ),
    );
    await tester.pump(Duration.zero);
    final observedFrames = <int>{};
    var targetVisibleAtStart = false;
    var impactAppeared = false;
    for (var elapsed = 0; elapsed <= 1085; elapsed += 35) {
      final hero = tester.widget<StorySprite>(
        find.byWidgetPredicate(
          (widget) =>
              widget is StorySprite && widget.asset == StoryHeroSprites.asset,
        ),
      );
      final frame = hero.frame;
      final isNewFrame = observedFrames.add(frame);
      expect(find.byType(StoryCombatLane), findsOneWidget);
      final target = find.byWidgetPredicate(
        (widget) =>
            widget is StorySprite && widget.asset == StoryZombieSprites.asset,
      );
      targetVisibleAtStart |= target.evaluate().isNotEmpty;
      impactAppeared |= find
          .byKey(const ValueKey('story-impact'))
          .evaluate()
          .isNotEmpty;
      if (isNewFrame) {
        await capture(tester, 'story-shot-frame-$frame');
      }
      if (elapsed < 1085) await tester.pump(const Duration(milliseconds: 35));
    }
    expect(observedFrames, StoryHeroSprites.attackFrames.toSet());
    expect(targetVisibleAtStart, isTrue);
    expect(impactAppeared, isTrue);
    await tester.pump(const Duration(milliseconds: 150));
    expect(finished, ['shot-1']);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('four visible story enemies occupy the dirt-path lanes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 260);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final combat = StoryCombatState.start(StoryWorldCatalog.world1.stages.first)
        .copy(
          zombies: [
            for (var id = 0; id < 4; id++)
              StoryZombie(id: id, progress: (3 - id) * .24),
          ],
        );
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.runAsync(() async {
      await StorySprite.precacheAsset(StoryHeroSprites.asset);
      await StorySprite.precacheAsset(StoryZombieSprites.asset);
      final context = tester.element(find.byType(SizedBox).first);
      await precacheImage(
        const AssetImage('assets/story/world1-combat-arena-v2.png'),
        context,
      );
      await precacheImage(
        const AssetImage('assets/story/world1-combat-foreground-v1.png'),
        context,
      );
    });
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          width: 360,
          height: 260,
          child: RepaintBoundary(
            child: SizedBox.expand(
              child: StoryCombatLane(
                state: combat,
                attackEvents: const [],
                onAttackFinished: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final zombies = find.byWidgetPredicate(
      (widget) =>
          widget is StorySprite && widget.asset == StoryZombieSprites.asset,
    );
    expect(zombies, findsNWidgets(4));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is StorySprite && widget.asset == StoryHeroSprites.asset,
      ),
      findsOneWidget,
    );
    final rects = [for (var i = 0; i < 4; i++) tester.getRect(zombies.at(i))];
    expect(rects.map((rect) => rect.bottom).toSet(), hasLength(4));
    expect(rects.every((rect) => rect.bottom <= 260), isTrue);
    expect(rects.every((rect) => rect.left >= 0), isTrue);
    expect(tester.takeException(), isNull);
    await capture(tester, 'story-four-enemy-lanes-phone');
    await tester.pumpWidget(const SizedBox());
  });
}
