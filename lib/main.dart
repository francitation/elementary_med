import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'application/controller.dart';
import 'application/content_loader.dart';
import 'application/report_alerts.dart';
import 'data/database.dart';
import 'ui/shell.dart';
import 'ui/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const Bootstrap());
}

class Bootstrap extends StatefulWidget {
  const Bootstrap({super.key});
  @override
  State<Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<Bootstrap> {
  late Future<StudyController> _future = _load();
  AppDatabase? _db;

  Future<void> _recoverLegacyDatabaseIfNeeded() async {
    final directory = await getApplicationSupportDirectory();
    final stablePath = '${directory.path}/medicina_elemental.sqlite';
    final legacyPath = '${directory.path}/medicina_preview.sqlite';
    final stable = File(stablePath);
    final legacy = File(legacyPath);
    // Recover only when the stable destination does not exist. If both files
    // exist, preserve both and avoid an implicit, irreversible merge.
    if (await stable.exists() || !await legacy.exists()) return;
    await legacy.copy(stablePath);
    for (final suffix in ['-wal', '-shm']) {
      final sidecar = File('$legacyPath$suffix');
      if (await sidecar.exists()) {
        await sidecar.copy('$stablePath$suffix');
      }
    }
  }

  Future<StudyController> _load() async {
    await _db?.close();
    await _recoverLegacyDatabaseIfNeeded();
    const previewContent = bool.fromEnvironment(
      'PREVIEW_CONTENT',
      defaultValue: false,
    );
    final assets = await Future.wait([
      rootBundle.loadString('assets/content/laboratory.json'),
      rootBundle.loadString('assets/content/laboratory_pagana.json'),
      rootBundle.loadString('assets/content/pharmacology.json'),
      rootBundle.loadString('assets/content/clinical_index.json'),
    ]);
    final bank = await loadContentBankInBackground(
      laboratoryJson: assets[0],
      referenceJson: assets[1],
      pharmacologyJson: assets[2],
      clinicalIndexJson: assets[3],
      includeDrafts: previewContent,
    );
    final database = AppDatabase()
      ..onLearningReportReady = (id) => unawaited(showLearningReportAlert(id));
    _db = database;
    final controller = StudyController(database, bank);
    await controller.load();
    return controller;
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<StudyController>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.hasData) {
        return ProviderScope(
          overrides: [studyProvider.overrideWith((ref) => snapshot.data!)],
          child: const MedicinaApp(),
        );
      }
      return MaterialApp(
        theme: appTheme(),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.xl),
              child: snapshot.hasError
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.storage_rounded,
                          size: 48,
                          color: accentCyan,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'No pudimos abrir tu progreso. No se ha borrado ningún dato.',
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: () => setState(() => _future = _load()),
                          child: const Text('Reintentar'),
                        ),
                      ],
                    )
                  : const StartupLoadingView(),
            ),
          ),
        ),
      );
    },
  );
}

class StartupLoadingView extends StatefulWidget {
  const StartupLoadingView({super.key});

  @override
  State<StartupLoadingView> createState() => _StartupLoadingViewState();
}

class _StartupLoadingViewState extends State<StartupLoadingView> {
  static const phrases = [
    'Cuanto más trabajo, más suerte parezco tener (Thomas Jefferson)',
    'Hola, hola! dijo Guevara',
    'Vamos por parte dijo Felipito',
    'Siempre parece imposible hasta que se hace (Nelson Mandela)',
    'Mmmmm',
    'Si hiciésemos todas las cosas de las que somos capaces, nos asombraríamos (Thomas Edison)',
  ];
  int currentPhrase = 0;
  Timer? phraseTimer;

  @override
  void initState() {
    super.initState();
    phraseTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) {
        setState(() => currentPhrase = (currentPhrase + 1) % phrases.length);
      }
    });
  }

  @override
  void dispose() {
    phraseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Elementary med. Cargando.',
    child: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ExcludeSemantics(
            child: Image.asset(
              'assets/branding/elementary_flow_mark.png',
              key: const Key('startup-logo'),
              width: 160,
              height: 160,
              fit: BoxFit.contain,
              cacheWidth: 320,
            ),
          ),
          const SizedBox(height: 20),
          Text.rich(
            TextSpan(
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: nightText,
              ),
              children: const [
                TextSpan(text: 'Elementary'),
                TextSpan(
                  text: '•med',
                  style: TextStyle(color: accentCyan),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 250),
            child: Text(
              phrases[currentPhrase],
              key: ValueKey(currentPhrase),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),
          const SizedBox(
            width: 28,
            height: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
        ],
      ),
    ),
  );
}

class MedicinaApp extends ConsumerStatefulWidget {
  const MedicinaApp({super.key});

  @override
  ConsumerState<MedicinaApp> createState() => _MedicinaAppState();
}

class _MedicinaAppState extends ConsumerState<MedicinaApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  bool _openingReports = false;

  @override
  void initState() {
    super.initState();
    reportAlertsChannel.setMethodCallHandler((call) async {
      if (call.method == 'open') await _openFromAlert();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_openFromAlert());
    });
  }

  Future<void> _openFromAlert() async {
    final shouldOpen = await reportAlertFlag('consumeOpen');
    final navigator = _navigator.currentState;
    if (!mounted || !shouldOpen || navigator == null || _openingReports) return;
    _openingReports = true;
    try {
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => const LearningReportsScreen()),
      );
    } finally {
      _openingReports = false;
    }
  }

  @override
  void dispose() {
    reportAlertsChannel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(pomodoroProvider, (previous, next) {
      if (previous?.noticeId == next.noticeId || next.noticeMessage == null) {
        return;
      }
      _messenger.currentState
        ?..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(next.noticeMessage!),
            duration: const Duration(seconds: 12),
            behavior: SnackBarBehavior.floating,
            action: next.noticeAction == 'break'
                ? SnackBarAction(
                    label: 'Descansar',
                    onPressed: () => unawaited(next.startBreak()),
                  )
                : next.noticeAction == 'study'
                ? SnackBarAction(
                    label: 'Otro bloque',
                    onPressed: () => unawaited(next.startNextStudy()),
                  )
                : null,
          ),
        );
      next.clearNotice();
    });
    return MaterialApp(
      navigatorKey: _navigator,
      scaffoldMessengerKey: _messenger,
      title: 'Elementary',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const AppShell(),
    );
  }
}
