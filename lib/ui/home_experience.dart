import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';

import '../application/controller.dart';
import '../data/database.dart';
import '../domain/models.dart';
import '../domain/clinical_mastery.dart';
import '../domain/practice_reflections.dart';
import '../domain/story_mode.dart';
import 'shell.dart'
    show
        LearningSettingsScreen,
        LearningReportsScreen,
        LaboratoryScreen,
        PharmacologyScreen,
        ClinicalAreaScreen,
        openSession;
import 'story_screens.dart';
import 'theme.dart';
import 'question_ink.dart';
import 'pomodoro_controls.dart';

int completedCampaignStages(Map<String, StoryStageProgress> progress) =>
    StoryWorldCatalog.world1.stages
        .where(
          (stage) => stage.playable && (progress[stage.id]?.bestStars ?? 0) > 0,
        )
        .length;

int campaignProgressPercent(Map<String, StoryStageProgress> progress) {
  final playable = StoryWorldCatalog.world1.stages
      .where((s) => s.playable)
      .length;
  if (playable == 0) return 0;
  return (completedCampaignStages(progress) * 100 / playable).round();
}

({int today, int remaining, int total}) clinicalDailyGoal(
  Iterable<Attempt> history,
  DateTime now,
) {
  final today = DateTime.utc(now.year, now.month, now.day);
  final start = DateTime.utc(2026, 11, 24);
  final end = DateTime.utc(2026, 12, 10);
  final firstSeen = <String, DateTime>{};
  for (final attempt in history) {
    if (attempt.question.moduleId != 'clinical' ||
        attempt.sessionOrigin == 'story') {
      continue;
    }
    final local = attempt.at.toLocal();
    final day = DateTime.utc(local.year, local.month, local.day);
    if (day.isAfter(today)) continue;
    final id = attempt.question.templateId;
    final previous = firstSeen[id];
    if (previous == null || day.isBefore(previous)) firstSeen[id] = day;
  }
  final todayCount = firstSeen.values.where((day) => day == today).length;
  final reviewedSinceStart = firstSeen.values
      .where((day) => !day.isBefore(start))
      .length;
  final totalDays = end.difference(start).inDays + 1;
  final elapsedDays = (today.difference(start).inDays + 1).clamp(0, totalDays);
  final scheduled = (530 * elapsedDays).clamp(0, 9000);
  return (
    today: todayCount,
    remaining: (scheduled - reviewedSinceStart).clamp(0, 9000),
    total: firstSeen.length,
  );
}

int practiceProgressPercent(StudyController controller) {
  final ids = controller.bank.clinicalEligibleQuestionIds;
  if (ids.isEmpty) return 0;
  final mastery = clinicalMasteryByQuestion(controller.history);
  final learned = ids.where((id) {
    final state = mastery[id];
    return state == ClinicalMastery.learned ||
        state == ClinicalMastery.consolidated;
  }).length;
  return learned * 100 ~/ ids.length;
}

/// Temporary UI context kept by the Home route while Explore is opened and
/// closed. This is view state only; it never enters study progress storage.
class ExploreBrowseState {
  final theoryInk = QuestionInk();
  String laboratoryQuery = '';
  String pharmacologyQuery = '';
  double laboratoryOffset = 0;
  double pharmacologyOffset = 0;

  void dispose() => theoryInk.dispose();
}

class ElementaryHomeScreen extends ConsumerStatefulWidget {
  final ExploreBrowseState exploreBrowseState;
  const ElementaryHomeScreen({super.key, required this.exploreBrowseState});

  @override
  ConsumerState<ElementaryHomeScreen> createState() =>
      _ElementaryHomeScreenState();
}

class _ElementaryHomeScreenState extends ConsumerState<ElementaryHomeScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  late final AnimationController _progress = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );
  double _progressFrom = 0;
  double _progressTo = 0;
  bool _reduceMotion = false;
  bool _openingRoute = false;
  bool _progressWasAnimating = false;
  bool _homeAssetsPrecached = false;
  Stream<int>? _reportProgress;
  Timer? _dayChangeTimer;

  @override
  void initState() {
    super.initState();
    final repository = ref.read(studyProvider).repository;
    if (repository is AppDatabase) {
      _reportProgress = repository.watchLearningReportProgress();
    }
    WidgetsBinding.instance.addObserver(this);
    _scheduleDayChange();
    _entrance.forward();
  }

  void _scheduleDayChange() {
    _dayChangeTimer?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _dayChangeTimer = Timer(tomorrow.difference(now), () {
      if (!mounted) return;
      setState(() {});
      _scheduleDayChange();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_homeAssetsPrecached) {
      _homeAssetsPrecached = true;
      unawaited(
        precacheImage(
          const AssetImage('assets/home/explore-book-v1-512.png'),
          context,
        ).then<void>((_) {}, onError: (Object error, StackTrace stack) {}),
      );
      unawaited(
        precacheImage(
          const AssetImage('assets/home/practice-cards-v1-512.png'),
          context,
        ).then<void>((_) {}, onError: (Object error, StackTrace stack) {}),
      );
      unawaited(
        StorySprite.precacheAsset(
          StoryZombieSprites.asset,
        ).then<void>((_) {}, onError: (Object error, StackTrace stack) {}),
      );
    }
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce != _reduceMotion) {
      _reduceMotion = reduce;
      if (reduce) {
        _entrance.value = 1;
        _progress.value = 1;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      _scheduleDayChange();
    }
    if (state == AppLifecycleState.resumed && !_reduceMotion) {
      if (_progressWasAnimating) _progress.forward();
    } else {
      _progressWasAnimating = _progress.isAnimating;
      _progress.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _dayChangeTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _entrance.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final c = ref.watch(studyProvider);
    final active = c.session != null && !c.session!.completed;
    final percent = practiceProgressPercent(c);
    ref.listen<int>(studyProvider.select(practiceProgressPercent), (
      previous,
      next,
    ) {
      if (previous == null || previous == next) return;
      _progressFrom = previous / 100;
      _progressTo = next / 100;
      _progress.forward(from: 0);
    });
    final width = MediaQuery.sizeOf(context).width;
    final compact = MediaQuery.sizeOf(context).height < 760;
    final heroStage = StoryWorldCatalog.world1.stages.firstWhere(
      (stage) =>
          stage.playable && (c.storyProgress[stage.id]?.bestStars ?? 0) == 0,
      orElse: () =>
          StoryWorldCatalog.world1.stages.lastWhere((s) => s.playable),
    );

    final activeStory = active && c.session!.purpose == 'story';
    final activePractice = active && !activeStory;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final brandFontSize = textScale > 1.6
        ? 17.0
        : textScale > 1.25
        ? 21.0
        : width < 400
        ? 27.0
        : 29.0;
    final ringSize = compact
        ? (textScale > 1.6
              ? 270.0
              : textScale > 1.25
              ? 236.0
              : 204.0)
        : (textScale > 1.6
              ? 276.0
              : textScale > 1.25
              ? 252.0
              : 228.0);
    final exploreEntrance = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(.2, .78, curve: Curves.easeOutCubic),
    );
    final practiceEntrance = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(.28, .84, curve: Curves.easeOutCubic),
    );
    final historyEntrance = CurvedAnimation(
      parent: _entrance,
      curve: const Interval(.38, .96, curve: Curves.easeOutCubic),
    );

    Future<void> resumeSession() async {
      if (_openingRoute || c.busy || !active) return;
      _openingRoute = true;
      unawaited(HapticFeedback.selectionClick());
      try {
        await openSession(context, c);
      } finally {
        _openingRoute = false;
      }
    }

    return Scaffold(
      backgroundColor: nightCanvas,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            left: -120,
            top: -110,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [flowBlue.withValues(alpha: .24), Colors.transparent],
                ),
              ),
            ),
          ),
          Positioned(
            right: -150,
            top: 240,
            child: Container(
              width: 300,
              height: 300,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  colors: [
                    warningAmber.withValues(alpha: .13),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 760 && textScale <= 1.3;
                final practice = _PracticeHeroCard(
                  key: const Key('home-practice'),
                  entrance: practiceEntrance,
                  goal: clinicalDailyGoal(c.history, DateTime.now()),
                  resumeLabel: activePractice ? 'Continuar práctica' : null,
                  resumeDetail: activePractice
                      ? _resumeDescription(c.session!)
                      : null,
                  onResume: activePractice ? resumeSession : null,
                  onTap: () => _push(context, const PracticeHubScreen()),
                );
                final progress = Center(
                  child: SizedBox(
                    height: ringSize,
                    width: ringSize,
                    child: AnimatedBuilder(
                      animation: Listenable.merge([_entrance, _progress]),
                      builder: (context, _) {
                        final fill = _reduceMotion
                            ? percent / 100
                            : _progress.isAnimating
                            ? _progressFrom +
                                  (_progressTo - _progressFrom) *
                                      Curves.easeOutCubic.transform(
                                        _progress.value,
                                      )
                            : percent / 100 * _entrance.value;
                        return _CampaignProgressRing(
                          percent: percent,
                          fill: fill,
                          reveal: _reduceMotion ? 1 : _entrance.value,
                          phase: 0,
                        );
                      },
                    ),
                  ),
                );
                return Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: wide ? 940 : 560),
                    child: ListView(
                      key: const Key('home-scroll'),
                      padding: EdgeInsets.fromLTRB(
                        16,
                        compact ? 6 : 14,
                        16,
                        compact ? 12 : 28,
                      ),
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text.rich(
                                TextSpan(
                                  style: TextStyle(
                                    fontFamily: 'Elemental',
                                    fontSize: brandFontSize,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -.7,
                                    color: Colors.white,
                                  ),
                                  children: [
                                    TextSpan(text: 'Elementary'),
                                    TextSpan(
                                      text: ' Flow',
                                      style: TextStyle(color: accentCyan),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const PomodoroControlButton(),
                            IconButton(
                              key: const Key('open-settings'),
                              tooltip: 'Configuración de aprendizaje',
                              onPressed: () => _push(
                                context,
                                const LearningSettingsScreen(),
                              ),
                              icon: const Icon(
                                Icons.settings_outlined,
                                color: Color(0xFFD1D8E8),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: compact ? 8 : 14),

                        practice,
                        if (_reportProgress != null)
                          StreamBuilder<int>(
                            stream: _reportProgress,
                            builder: (context, snapshot) {
                              final completed = snapshot.data;
                              if (completed == null) {
                                return const SizedBox.shrink();
                              }
                              final remaining = 10 - completed;
                              return TextButton.icon(
                                onPressed: () => _push(
                                  context,
                                  const LearningReportsScreen(),
                                ),
                                icon: const Icon(Icons.summarize_outlined),
                                label: Text(
                                  remaining == 1
                                      ? 'Próximo informe · falta 1 sesión'
                                      : 'Próximo informe · faltan $remaining sesiones',
                                ),
                              );
                            },
                          ),
                        const SizedBox(height: AppSpace.md),
                        progress,
                        SizedBox(height: compact ? 8 : 16),
                        _HomeActionCard(
                          key: const Key('home-explore'),
                          title: 'Explorar',
                          description: 'Consulta y estudia',
                          icon: Icons.menu_book_rounded,
                          accent: frenchBlue,
                          image: 'assets/home/explore-book-v1-512.png',
                          entrance: exploreEntrance,
                          onTap: () => _push(
                            context,
                            _ExploreLibraryScreen(
                              browseState: widget.exploreBrowseState,
                            ),
                          ),
                        ),
                        SizedBox(height: compact ? 8 : 16),
                        _HistoryActionCard(
                          key: const Key('home-history'),
                          entrance: historyEntrance,
                          textScale: textScale,
                          resumeLabel: activeStory ? 'Continuar' : null,
                          resumeDetail: activeStory
                              ? _resumeDescription(c.session!)
                              : 'Mundo 1 · ${heroStage.title}',
                          onResume: activeStory ? resumeSession : null,
                          onTap: () => _push(context, const StoryMapScreen()),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static String _resumeDescription(StudySession session) {
    if (session.purpose == 'story') {
      final stage = StoryWorldCatalog.world1.stages
          .where((s) => s.id == session.storyStageId)
          .firstOrNull;
      return 'Historia · ${stage?.title ?? 'partida guardada'}';
    }
    final module = switch (session.moduleId) {
      'pharmacology' => 'Fármacos',
      'clinical' => 'Clínica',
      _ => 'Laboratorio',
    };
    return '$module · pregunta ${session.attempts.length + 1} de ${session.limit}';
  }

  void _push(BuildContext context, Widget page) {
    if (_openingRoute) return;
    _openingRoute = true;
    unawaited(HapticFeedback.selectionClick());
    Navigator.of(context).push(flowRoute(context, (_) => page)).whenComplete(
      () {
        _openingRoute = false;
      },
    );
  }
}

class _CampaignProgressRing extends StatelessWidget {
  final int percent;
  final double fill;
  final double reveal, phase;
  const _CampaignProgressRing({
    required this.percent,
    required this.fill,
    required this.reveal,
    required this.phase,
  });

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const Key('home-progress-ring'),
    painter: _ProgressPainter(fill, reveal, phase),
    child: Center(
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: MediaQuery.textScalerOf(context).scale(1) > 1.6
                  ? 72
                  : 122,
              width: 190,
              child: CustomPaint(painter: _ParticleWavePainter(phase)),
            ),
            const SizedBox(height: 2),
            const Text(
              'Avance de Práctica',
              style: TextStyle(
                color: nightText,
                fontWeight: FontWeight.w600,
                fontSize: 16,
              ),
            ),
            Text(
              '$percent%',
              style: const TextStyle(
                color: sun,
                fontWeight: FontWeight.w900,
                fontSize: 42,
                height: 1.1,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ProgressPainter extends CustomPainter {
  final double progress, reveal, phase;
  const _ProgressPainter(this.progress, this.reveal, this.phase);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = math.min(size.width, size.height) / 2 - 11;
    final base = Paint()
      ..color = nightBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;
    canvas.drawCircle(center, radius, base);
    final animatedProgress = progress * Curves.easeOutCubic.transform(reveal);
    final sweep = math.pi * 2 * animatedProgress;
    final ring = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      ring,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = sun.withValues(alpha: .18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 25
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      ring,
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = sun
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round,
    );
    final animatedAngle = -math.pi / 2 + math.pi * 2 * animatedProgress;
    final knob =
        center +
        Offset(math.cos(animatedAngle), math.sin(animatedAngle)) * radius;
    canvas.drawCircle(
      knob,
      7,
      Paint()..color = progress == 0 ? nightMuted : sun,
    );
    if (progress > 0) {
      canvas.drawCircle(
        knob,
        11,
        Paint()
          ..color = sun.withValues(
            alpha: .1 + .1 * math.sin(phase * math.pi * 2),
          ),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.reveal != reveal ||
      oldDelegate.phase != phase;
}

class _ParticleWavePainter extends CustomPainter {
  final double phase;
  const _ParticleWavePainter(this.phase);

  @override
  void paint(Canvas canvas, Size size) {
    final pedestal = Rect.fromLTWH(
      size.width * .17,
      size.height * .71,
      size.width * .66,
      size.height * .23,
    );
    final glow = Paint()
      ..color = accentCyan.withValues(
        alpha: .025 + .025 * math.sin(phase * math.pi * 2).abs(),
      )
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16);
    canvas.drawOval(
      Rect.fromLTWH(
        pedestal.left - 8,
        pedestal.bottom - 4,
        pedestal.width + 16,
        size.height * .12,
      ),
      glow,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pedestal, const Radius.circular(18)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF25334D), Color(0xFF101A30), Color(0xFF30214C)],
        ).createShader(pedestal),
    );
    canvas.drawLine(
      Offset(pedestal.left + 8, pedestal.bottom - 5),
      Offset(pedestal.right - 8, pedestal.bottom - 5),
      Paint()
        ..shader = const LinearGradient(
          colors: [accentCyan, accentViolet, accentViolet],
        ).createShader(pedestal)
        ..strokeWidth = 3,
    );
    const colors = [sun, warningAmber, flowBlue, frenchBlue];
    const columns = 40;
    for (var i = 0; i < 320; i++) {
      final column = i % columns;
      final row = i ~/ columns;
      final normalized = column / (columns - 1);
      final depth = row / 7;
      final x = (.05 + normalized * .9) * size.width;
      final particlePhase = phase * math.pi * 2 + depth * .18;
      final wave =
          .48 +
          .29 * math.sin(normalized * math.pi * 2.1 + particlePhase) +
          .11 * math.sin(normalized * 8.5 + particlePhase * .55) +
          (depth - .5) * .2;
      final y = wave * size.height * .66;
      final color = colors[((normalized * 3).floor()).clamp(0, 2)];
      canvas.drawCircle(
        Offset(x, y),
        .7 + depth * 1.35,
        Paint()
          ..color = color.withValues(alpha: .24 + depth * .72)
          ..maskFilter = depth > .82
              ? const MaskFilter.blur(BlurStyle.normal, 1)
              : null,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ParticleWavePainter oldDelegate) =>
      oldDelegate.phase != phase;
}

class _PracticeHeroCard extends StatefulWidget {
  final Animation<double> entrance;
  final String? resumeLabel, resumeDetail;
  final VoidCallback? onResume;
  final VoidCallback onTap;
  final ({int today, int remaining, int total}) goal;

  const _PracticeHeroCard({
    super.key,
    required this.entrance,
    required this.goal,
    this.resumeLabel,
    this.resumeDetail,
    this.onResume,
    required this.onTap,
  });

  @override
  State<_PracticeHeroCard> createState() => _PracticeHeroCardState();
}

class _PracticeHeroCardState extends State<_PracticeHeroCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.entrance,
    builder: (context, _) => Opacity(
      opacity: widget.entrance.value,
      child: Transform.translate(
        offset: Offset(0, (1 - widget.entrance.value) * 8),
        child: AnimatedScale(
          scale: MediaQuery.disableAnimationsOf(context) || !_pressed
              ? 1
              : .987,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 130),
          curve: Curves.easeOutCubic,
          child: Material(
            color: nightSurface,
            borderRadius: BorderRadius.circular(26),
            child: InkWell(
              key: const Key('home-practice-card-tap'),
              onTap: widget.onTap,
              onHighlightChanged: (value) => setState(() => _pressed = value),
              borderRadius: BorderRadius.circular(26),
              child: Container(
                constraints: const BoxConstraints(minHeight: 210),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: accentViolet.withValues(alpha: .82),
                    width: 1.4,
                  ),
                  gradient: RadialGradient(
                    center: Alignment(
                      -1.1 + widget.entrance.value * .72,
                      -1.35,
                    ),
                    radius: 1.75,
                    colors: const [
                      Color(0xFF456BA5),
                      flowHeroLight,
                      Color(0xFF0B2046),
                      nightSurface,
                    ],
                    stops: const [0, .34, .72, 1],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: flowBlue.withValues(alpha: .34),
                      blurRadius: 32,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 102,
                      height: 120,
                      child: Image.asset(
                        'assets/home/practice-cards-v1-512.png',
                        fit: BoxFit.contain,
                        semanticLabel: 'Tarjetas de práctica',
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.quiz_rounded,
                          color: accentViolet,
                          size: 66,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Práctica',
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 24,
                                ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Clínica, Laboratorio y Fármacos',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: .8),
                              fontSize: 13,
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${widget.goal.today} revisadas hoy',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Faltan ${widget.goal.remaining} para la meta de hoy',
                            style: const TextStyle(color: nightMuted),
                          ),
                          Text(
                            '${widget.goal.total} de 9.000 preguntas revisadas',
                            style: const TextStyle(
                              color: nightMuted,
                              fontSize: 12,
                            ),
                          ),
                          if ((widget.resumeDetail ?? '').isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              widget.resumeDetail!,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: .66),
                                fontSize: 11,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 48),
                              child: FilledButton.icon(
                                key: const Key('home-practice-action'),
                                onPressed: widget.onResume ?? widget.onTap,
                                icon: Icon(
                                  widget.onResume == null
                                      ? Icons.arrow_forward_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 19,
                                ),
                                label: Text(
                                  widget.resumeLabel ?? 'Elegir tema',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: flowBlue,
                                  foregroundColor: nightCanvas,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _HomeActionCard extends StatefulWidget {
  final String title, description;
  final IconData icon;
  final Color accent;
  final String image;
  final Animation<double> entrance;
  final VoidCallback onTap;
  const _HomeActionCard({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.image,
    required this.entrance,
    required this.onTap,
  });

  @override
  State<_HomeActionCard> createState() => _HomeActionCardState();
}

class _HomeActionCardState extends State<_HomeActionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.entrance,
    builder: (context, _) => Opacity(
      opacity: widget.entrance.value,
      child: Transform.translate(
        offset: Offset(0, (1 - widget.entrance.value) * 8),
        child: AnimatedScale(
          scale: MediaQuery.disableAnimationsOf(context) || !_pressed
              ? 1
              : .985,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : Duration(milliseconds: _pressed ? 90 : 140),
          curve: Curves.easeOutCubic,
          child: Material(
            color: nightSurface,
            borderRadius: BorderRadius.circular(22),
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (value) => setState(() => _pressed = value),
              borderRadius: BorderRadius.circular(22),
              child: Container(
                constraints: const BoxConstraints(minHeight: 172),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(
                    color: widget.accent.withValues(alpha: .48),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: const [Color(0xFF234B80), nightSurface],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.accent.withValues(alpha: .08),
                      blurRadius: 22,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      height: 86,
                      child: Center(
                        child: Image.asset(
                          widget.image,
                          fit: BoxFit.contain,
                          semanticLabel: widget.title == 'Explorar'
                              ? 'Libro de estudio'
                              : 'Tarjetas de práctica',
                          errorBuilder: (_, _, _) =>
                              Icon(widget.icon, size: 46, color: widget.accent),
                        ),
                      ),
                    ),
                    Text(
                      widget.title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.description,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .76),
                        fontSize: 12,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _HistoryActionCard extends StatefulWidget {
  final VoidCallback onTap;
  final Animation<double> entrance;
  final double textScale;
  final String? resumeLabel, resumeDetail;
  final VoidCallback? onResume;
  const _HistoryActionCard({
    super.key,
    required this.onTap,
    required this.entrance,
    required this.textScale,
    this.resumeLabel,
    this.resumeDetail,
    this.onResume,
  });

  @override
  State<_HistoryActionCard> createState() => _HistoryActionCardState();
}

class _HistoryActionCardState extends State<_HistoryActionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.entrance,
    builder: (context, _) => Opacity(
      opacity: widget.entrance.value,
      child: Transform.translate(
        offset: Offset(0, (1 - widget.entrance.value) * 8),
        child: AnimatedScale(
          scale: MediaQuery.disableAnimationsOf(context) || !_pressed
              ? 1
              : .985,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : Duration(milliseconds: _pressed ? 90 : 140),
          curve: Curves.easeOutCubic,
          child: Material(
            color: nightSurface,
            borderRadius: BorderRadius.circular(26),
            child: InkWell(
              onTap: widget.onTap,
              onHighlightChanged: (value) => setState(() => _pressed = value),
              borderRadius: BorderRadius.circular(26),
              child: Container(
                constraints: BoxConstraints(
                  minHeight: widget.textScale > 1.4 ? 192 : 140,
                ),
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: accentCyan.withValues(alpha: .42)),
                  gradient: const LinearGradient(
                    colors: [nightSurface, flowHistorySurface],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: accentViolet.withValues(alpha: .1),
                      blurRadius: 28,
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 116,
                      height: 116,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: 92,
                            height: 96,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(40),
                              gradient: const LinearGradient(
                                begin: Alignment.bottomLeft,
                                end: Alignment.topRight,
                                colors: [accentViolet, accentCyan],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: accentViolet.withValues(alpha: .26),
                                  blurRadius: 28,
                                ),
                              ],
                            ),
                          ),
                          const StorySprite(
                            asset: StoryZombieSprites.asset,
                            columns: StoryZombieSprites.columns,
                            rows: StoryZombieSprites.rows,
                            frame: 0,
                            size: 104,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Historia',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 27,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            widget.resumeDetail ?? 'Avanza en la campaña',
                            style: const TextStyle(
                              color: Color(0xFFD4D9EA),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 48),
                            child: SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                key: Key(
                                  widget.onResume == null
                                      ? 'home-start-story'
                                      : 'home-continue-story',
                                ),
                                onPressed: widget.onResume ?? widget.onTap,
                                icon: Icon(
                                  widget.onResume == null
                                      ? Icons.arrow_forward_rounded
                                      : Icons.play_arrow_rounded,
                                  size: 19,
                                ),
                                label: Text(
                                  widget.resumeLabel ?? 'Comenzar historia',
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: accentCyan,
                                  foregroundColor: nightCanvas,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ExploreLibraryScreen extends StatefulWidget {
  final ExploreBrowseState browseState;
  const _ExploreLibraryScreen({required this.browseState});

  @override
  State<_ExploreLibraryScreen> createState() => _ExploreLibraryScreenState();
}

class _ExploreLibraryScreenState extends State<_ExploreLibraryScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  QuestionInk get _theoryInk => widget.browseState.theoryInk;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, initialIndex: 0, vsync: this)
      ..addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (_tabController.index != 0) _theoryInk.cancelActiveStroke();
    setState(() {});
  }

  @override
  void dispose() {
    _theoryInk.cancelActiveStroke();
    _tabController
      ..removeListener(_onTabChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: navigationTheme(),
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Explorar'),
        actions: [
          const PomodoroControlButton(),
          if (_tabController.index == 0)
            IconButton(
              tooltip: 'Herramientas de anotación',
              onPressed: () {
                _theoryInk.cancelActiveStroke();
                setState(_theoryInk.toggleTools);
              },
              icon: Icon(
                _theoryInk.expanded
                    ? Icons.edit_off_outlined
                    : Icons.edit_outlined,
                color: _theoryInk.expanded ? accentCyan : null,
              ),
            ),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'Teoría médica'),
            Tab(text: 'Laboratorio'),
            Tab(text: 'Fármacos'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          Column(
            children: [
              if (_theoryInk.expanded) InkToolbar(ink: _theoryInk),
              Expanded(child: _MedicalTheoryBrowser(ink: _theoryInk)),
            ],
          ),
          _LaboratoryReferenceBrowser(browseState: widget.browseState),
          _PharmacologyReferenceBrowser(browseState: widget.browseState),
        ],
      ),
    ),
  );
}

class _MedicalTheoryBrowser extends StatelessWidget {
  const _MedicalTheoryBrowser({required this.ink});
  final QuestionInk ink;

  @override
  Widget build(BuildContext context) => ListView(
    key: const PageStorageKey('explore-medical-theory'),
    padding: const EdgeInsets.all(AppSpace.lg),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FlowReadingSurface(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.auto_stories_outlined, color: flowBlue),
                    const SizedBox(height: AppSpace.md),
                    Text(
                      'Razonamiento clínico',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpace.xs),
                    const Text(
                      'Informes hasta el 2 de diciembre de 2026',
                      style: AppType.context,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              for (final area in practiceReflections.entries)
                _ExploreExpandableCard(
                  key: PageStorageKey(area.key),
                  title: area.key,
                  titleColor: frenchBlue,
                  horizontalPadding: 12,
                  subtitle: area.value.isEmpty
                      ? 'Sin intentos en este informe'
                      : '${area.value.length} explicaciones',
                  children: [
                    for (final (reflectionIndex, reflection)
                        in area.value.indexed)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpace.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (reflectionIndex > 0) ...[
                              const Divider(
                                height: AppSpace.xl,
                                color: nightBorder,
                              ),
                              const SizedBox(height: AppSpace.sm),
                            ],
                            InkRegion(
                              ink: ink,
                              region: '${area.key}:$reflectionIndex:title',
                              child: SizedBox(
                                width: double.infinity,
                                child: Text(
                                  reflection.title,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(color: frenchBlue),
                                ),
                              ),
                            ),
                            for (final (paragraphIndex, paragraph)
                                in reflection.paragraphs.indexed)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpace.sm,
                                ),
                                child: InkRegion(
                                  ink: ink,
                                  region:
                                      '${area.key}:$reflectionIndex:$paragraphIndex',
                                  child: SizedBox(
                                    width: double.infinity,
                                    child: Text.rich(
                                      TextSpan(
                                        children: [
                                          for (final (index, part)
                                              in paragraph.split('**').indexed)
                                            TextSpan(
                                              text: part,
                                              style: index.isOdd
                                                  ? const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: Color(0xFFFFE6A0),
                                                    )
                                                  : null,
                                            ),
                                        ],
                                      ),
                                      style: AppType.clinicalCase,
                                    ),
                                  ),
                                ),
                              ),
                            ExpansionTile(
                              tilePadding: EdgeInsets.zero,
                              expandedCrossAxisAlignment:
                                  CrossAxisAlignment.start,
                              textColor: nightMuted,
                              collapsedTextColor: nightMuted,
                              iconColor: nightMuted,
                              collapsedIconColor: nightMuted,
                              shape: const Border(),
                              title: const Text(
                                'Fuentes',
                                style: TextStyle(fontSize: 14),
                              ),
                              children: [
                                for (final source in reflection.sources.entries)
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: nightMuted,
                                    ),
                                    onPressed: () async {
                                      await Clipboard.setData(
                                        ClipboardData(text: source.value),
                                      );
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(
                                          context,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Enlace de la fuente copiado',
                                            ),
                                          ),
                                        );
                                      }
                                    },
                                    child: Text(
                                      'Copiar enlace · ${source.key}',
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

String _normalizedSearch(String value) => value
    .toLowerCase()
    .replaceAll(RegExp('[áàäâ]'), 'a')
    .replaceAll(RegExp('[éèëê]'), 'e')
    .replaceAll(RegExp('[íìïî]'), 'i')
    .replaceAll(RegExp('[óòöô]'), 'o')
    .replaceAll(RegExp('[úùüû]'), 'u')
    .replaceAll('ñ', 'n')
    .trim();

bool _matchesSearch(String query, String value) {
  final words = _normalizedSearch(
    query,
  ).split(RegExp(r'\s+')).where((word) => word.isNotEmpty);
  final target = _normalizedSearch(value);
  return words.every(target.contains);
}

class _ExploreSearchField extends StatefulWidget {
  final String query;
  final String hint;
  final ValueChanged<String> onChanged;
  const _ExploreSearchField({
    super.key,
    required this.query,
    required this.hint,
    required this.onChanged,
  });

  @override
  State<_ExploreSearchField> createState() => _ExploreSearchFieldState();
}

class _ExploreSearchFieldState extends State<_ExploreSearchField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant _ExploreSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.text != widget.query) {
      _controller.value = TextEditingValue(
        text: widget.query,
        selection: TextSelection.collapsed(offset: widget.query.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
    child: TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintMaxLines: 2,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: widget.query.isNotEmpty
            ? IconButton(
                tooltip: 'Limpiar búsqueda',
                onPressed: () {
                  _controller.clear();
                  widget.onChanged('');
                },
                icon: const Icon(Icons.close_rounded),
              )
            : null,
        isDense: true,
        filled: true,
        fillColor: nightElevated,
      ),
    ),
  );
}

class _NoExploreResults extends StatelessWidget {
  final VoidCallback onClear;
  const _NoExploreResults({required this.onClear});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.search_off_rounded, size: 42, color: accentCyan),
          const SizedBox(height: 12),
          const Text(
            'No encontramos coincidencias',
            style: TextStyle(color: nightText, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpace.xs),
          const Text(
            'Prueba con otro nombre, indicación o tema.',
            textAlign: TextAlign.center,
            style: TextStyle(color: nightMuted),
          ),
          const SizedBox(height: AppSpace.lg),
          TextButton(onPressed: onClear, child: const Text('Limpiar búsqueda')),
        ],
      ),
    ),
  );
}

class _LaboratoryReferenceBrowser extends ConsumerStatefulWidget {
  final ExploreBrowseState browseState;
  const _LaboratoryReferenceBrowser({required this.browseState});

  @override
  ConsumerState<_LaboratoryReferenceBrowser> createState() =>
      _LaboratoryReferenceBrowserState();
}

class _LaboratoryReferenceBrowserState
    extends ConsumerState<_LaboratoryReferenceBrowser>
    with AutomaticKeepAliveClientMixin {
  String _query = '';
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _query = widget.browseState.laboratoryQuery;
    _scrollController = ScrollController(
      initialScrollOffset: widget.browseState.laboratoryOffset,
    )..addListener(_saveScrollOffset);
  }

  void _saveScrollOffset() {
    if (_scrollController.hasClients) {
      widget.browseState.laboratoryOffset = _scrollController.offset;
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_saveScrollOffset)
      ..dispose();
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = ref.watch(studyProvider);
    final groups = <String, List<String>>{};
    for (final analyte
        in (c.bank.data['analytes'] as List).cast<Map<String, dynamic>>()) {
      final topic = analyte['topic'] as String? ?? 'Otros';
      final symbol = analyte['symbol'] ?? analyte['name'] ?? '';
      final unit = analyte['unit'] ?? '';
      final context = analyte['context'] ?? 'Adulto';
      final lines = groups.putIfAbsent(topic, () => []);
      lines.add(
        '$symbol: ${analyte['min']}–${analyte['max']} $unit · $context',
      );
      final female = analyte['female'];
      if (female is Map) {
        lines.add(
          '$symbol · Mujer adulta no embarazada: ${female['min']}–${female['max']} $unit',
        );
      }
    }
    final catalog = c.bank.referenceCatalog;
    final factory = c.bank.referenceTaskFactory;
    if (catalog != null && factory != null) {
      for (final record in catalog.references) {
        if (record.editorialStatus != 'personal_use' &&
            record.editorialStatus != 'approved') {
          continue;
        }
        final line = factory.referenceLine(record);
        final category = factory.categoryFor(record);
        groups.putIfAbsent(category, () => []).add(line);
      }
    }
    final filtered = <String, List<String>>{};
    groups.forEach((topic, lines) {
      if (_query.isEmpty || _matchesSearch(_query, topic)) {
        filtered[topic] = lines;
      } else {
        final matches = lines
            .where((line) => _matchesSearch(_query, '$topic $line'))
            .toList();
        if (matches.isNotEmpty) filtered[topic] = matches;
      }
    });
    final keys = filtered.keys.toList()..sort();
    return Column(
      children: [
        _ExploreSearchField(
          key: const Key('explore-laboratory-search'),
          hint: 'Buscar examen o tema',
          query: _query,
          onChanged: (value) => setState(() {
            _query = value;
            widget.browseState.laboratoryQuery = value;
          }),
        ),
        Expanded(
          child: keys.isEmpty
              ? _NoExploreResults(
                  onClear: () => setState(() {
                    _query = '';
                    widget.browseState.laboratoryQuery = '';
                  }),
                )
              : ListView(
                  key: const Key('explore-laboratory-list'),
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
                      child: Text(
                        'Consulta valores y temas del contenido disponible.',
                        style: TextStyle(color: nightMuted),
                      ),
                    ),
                    for (final key in keys)
                      _ReferenceGroup(
                        title: _topicLabel(key),
                        lines: filtered[key]!,
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _ReferenceGroup extends StatelessWidget {
  final String title;
  final List<String> lines;
  const _ReferenceGroup({required this.title, required this.lines});
  @override
  Widget build(BuildContext context) => _ExploreExpandableCard(
    title: title,
    subtitle: '${lines.length} referencias',
    icon: Icons.science_outlined,
    children: [
      for (final line in lines)
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpace.xs),
            child: Text(
              line,
              style: AppType.clinicalCase.copyWith(fontSize: 15),
            ),
          ),
        ),
    ],
  );
}

/// One expandable card style for grouped laboratory references and drug
/// records. The content differs by source, while the browsing interaction and
/// visual hierarchy stay the same.
class _ExploreExpandableCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> children;
  final double horizontalPadding;
  final Color titleColor;
  final IconData? icon;

  const _ExploreExpandableCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.horizontalPadding = AppSpace.lg,
    this.titleColor = nightText,
    this.icon,
  });

  @override
  Widget build(BuildContext context) => Card(
    color: nightSurface,
    margin: const EdgeInsets.only(bottom: AppSpace.sm),
    child: ExpansionTile(
      leading: icon == null ? null : Icon(icon, color: flowBlue),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      title: Text(
        title,
        style: TextStyle(color: titleColor, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(subtitle, style: const TextStyle(color: nightMuted)),
      childrenPadding: EdgeInsets.fromLTRB(
        horizontalPadding,
        0,
        horizontalPadding,
        AppSpace.lg,
      ),
      children: children,
    ),
  );
}

String _topicLabel(String key) => switch (key) {
  'electrolitos' => 'Electrolitos',
  'hemograma' => 'Hemograma',
  'renal' => 'Función renal',
  'hepatico' || 'hepatic' => 'Perfil hepático',
  'glucosa' => 'Glucosa',
  'blood_gas' => 'Gasometría y ácido-base',
  'lipids' => 'Perfil lipídico',
  'coagulation' => 'Coagulación',
  'urinalysis' => 'Orina y sedimento',
  'critical_values' => 'Valores críticos',
  _ => key,
};

class _PharmacologyReferenceBrowser extends ConsumerStatefulWidget {
  final ExploreBrowseState browseState;
  const _PharmacologyReferenceBrowser({required this.browseState});

  @override
  ConsumerState<_PharmacologyReferenceBrowser> createState() =>
      _PharmacologyReferenceBrowserState();
}

class _PharmacologyReferenceBrowserState
    extends ConsumerState<_PharmacologyReferenceBrowser>
    with AutomaticKeepAliveClientMixin {
  String _query = '';
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _query = widget.browseState.pharmacologyQuery;
    _scrollController = ScrollController(
      initialScrollOffset: widget.browseState.pharmacologyOffset,
    )..addListener(_saveScrollOffset);
  }

  void _saveScrollOffset() {
    if (_scrollController.hasClients) {
      widget.browseState.pharmacologyOffset = _scrollController.offset;
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_saveScrollOffset)
      ..dispose();
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final data = ref.watch(studyProvider).bank.pharmacologyData;
    final drugs =
        (data?['drugData'] as List? ?? const [])
            .cast<Map<String, dynamic>>()
            .where(
              (drug) => _matchesSearch(
                _query,
                [
                  drug['name'],
                  drug['indications'],
                  drug['dosing'],
                  drug['considerations'],
                ].whereType<String>().join(' '),
              ),
            )
            .toList()
          ..sort(
            (a, b) => (a['name'] as String).compareTo(b['name'] as String),
          );
    return Column(
      children: [
        _ExploreSearchField(
          key: const Key('explore-pharmacology-search'),
          hint: 'Buscar fármaco o indicación',
          query: _query,
          onChanged: (value) => setState(() {
            _query = value;
            widget.browseState.pharmacologyQuery = value;
          }),
        ),
        Expanded(
          child: drugs.isEmpty
              ? _NoExploreResults(
                  onClear: () => setState(() {
                    _query = '';
                    widget.browseState.pharmacologyQuery = '';
                  }),
                )
              : ListView(
                  key: const Key('explore-pharmacology-list'),
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(4, 0, 4, 12),
                      child: Text(
                        'Fichas del material de Urgencias disponible.',
                        style: TextStyle(color: nightMuted),
                      ),
                    ),
                    for (final drug in drugs)
                      _ExploreExpandableCard(
                        icon: Icons.medication_outlined,
                        title: drug['name'] as String? ?? 'Fármaco',
                        subtitle: drug['indications'] as String? ?? '',
                        children: [
                          Theme(
                            data: navigationTheme(),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if ((drug['dosing'] as String? ?? '')
                                    .isNotEmpty)
                                  _InfoRow(
                                    title: 'Posología del material',
                                    value: drug['dosing'] as String,
                                  ),
                                if ((drug['considerations'] as String? ?? '')
                                    .isNotEmpty)
                                  _InfoRow(
                                    title: 'Consideraciones',
                                    value: drug['considerations'] as String,
                                  ),
                                if ((drug['source'] as String? ?? '')
                                    .isNotEmpty)
                                  _InfoRow(
                                    title: 'Fuente',
                                    value: drug['source'] as String,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String title, value;
  const _InfoRow({required this.title, required this.value});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(color: flowBlue, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpace.xs),
        Text(value, style: AppType.clinicalCase.copyWith(fontSize: 15)),
      ],
    ),
  );
}

class PracticeHubScreen extends ConsumerWidget {
  const PracticeHubScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bank = ref.watch(studyProvider).bank;
    final clinicalQuestionCount = bank.clinicalEligibleQuestionIds.length;
    final clinicalThemeCount = bank.clinicalThemes.length;
    final clinical = _PracticeEntry(
      entranceDelay: Duration.zero,
      title: 'Clínica',
      description:
          'Banco principal · $clinicalThemeCount temas · $clinicalQuestionCount preguntas',
      icon: Icons.medical_information_outlined,
      prominent: true,
      onTap: () => Navigator.of(context).push(
        flowRoute(
          context,
          (_) => const _PracticeModuleRoute(
            title: 'Clínica',
            child: ClinicalAreaScreen(),
          ),
        ),
      ),
    );
    final laboratory = _PracticeEntry(
      entranceDelay: const Duration(milliseconds: 120),
      title: 'Laboratorio',
      description: 'Valores, interpretación y temas clínicos',
      icon: Icons.science_outlined,
      onTap: () => Navigator.of(context).push(
        flowRoute(
          context,
          (_) => const _PracticeModuleRoute(
            title: 'Laboratorio',
            child: LaboratoryScreen(),
          ),
        ),
      ),
    );
    final pharmacology = _PracticeEntry(
      entranceDelay: const Duration(milliseconds: 190),
      title: 'Fármacos',
      description: 'Urgencias · adultos',
      icon: Icons.medication_outlined,
      onTap: () => Navigator.of(context).push(
        flowRoute(
          context,
          (_) => const _PracticeModuleRoute(
            title: 'Fármacos',
            child: PharmacologyScreen(),
          ),
        ),
      ),
    );
    return Theme(
      data: navigationTheme(accent: accentViolet),
      child: Scaffold(
        appBar: AppBar(title: const Text('Practicar')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Elige una ruta de estudio.',
              style: TextStyle(color: nightMuted),
            ),
            const SizedBox(height: AppSpace.lg),
            clinical,
            const SizedBox(height: AppSpace.xl),
            Text(
              'Otros bancos',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpace.sm),
            LayoutBuilder(
              builder: (context, constraints) {
                final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
                if (constraints.maxWidth >= 700 && scale <= 1.3) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: laboratory),
                      const SizedBox(width: AppSpace.md),
                      Expanded(child: pharmacology),
                    ],
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    laboratory,
                    const SizedBox(height: AppSpace.sm),
                    pharmacology,
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PracticeEntry extends StatefulWidget {
  final String title, description;
  final IconData icon;
  final VoidCallback onTap;
  final Duration entranceDelay;
  final bool prominent;
  const _PracticeEntry({
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
    this.entranceDelay = Duration.zero,
    this.prominent = false,
  });

  @override
  State<_PracticeEntry> createState() => _PracticeEntryState();
}

class _PracticeEntryState extends State<_PracticeEntry> {
  bool _visible = false;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (widget.entranceDelay > Duration.zero) {
        await Future<void>.delayed(widget.entranceDelay);
      }
      if (mounted) setState(() => _visible = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return AnimatedOpacity(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 260),
      opacity: _visible || reduceMotion ? 1 : 0,
      child: AnimatedSlide(
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        offset: _visible || reduceMotion ? Offset.zero : const Offset(0, .06),
        child: AnimatedScale(
          scale: !reduceMotion && _pressed ? .985 : 1,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 120),
          child: Card(
            color: widget.prominent ? nightElevated : nightSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(
                color: widget.prominent
                    ? accentViolet.withValues(alpha: .82)
                    : Colors.white.withValues(alpha: .07),
              ),
            ),
            child: Listener(
              onPointerDown: (_) => setState(() => _pressed = true),
              onPointerCancel: (_) => setState(() => _pressed = false),
              onPointerUp: (_) => setState(() => _pressed = false),
              child: Container(
                decoration: widget.prominent
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            accentViolet.withValues(alpha: .17),
                            nightSurface,
                          ],
                        ),
                      )
                    : null,
                child: ListTile(
                  minVerticalPadding: widget.prominent ? 25 : 17,
                  leading: Icon(
                    widget.icon,
                    color: accentViolet,
                    size: widget.prominent ? 38 : 30,
                  ),
                  title: Text(
                    widget.title,
                    style: TextStyle(
                      color: nightText,
                      fontWeight: FontWeight.w900,
                      fontSize: widget.prominent ? 22 : 16,
                    ),
                  ),
                  subtitle: Text(
                    widget.description,
                    style: TextStyle(
                      color: widget.prominent ? nightText : nightMuted,
                      fontSize: widget.prominent ? 14 : null,
                    ),
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  trailing: Icon(
                    Icons.arrow_forward_rounded,
                    color: widget.prominent ? accentViolet : null,
                  ),
                  onTap: widget.onTap,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PracticeModuleRoute extends StatelessWidget {
  final String title;
  final Widget child;
  const _PracticeModuleRoute({required this.title, required this.child});

  @override
  Widget build(BuildContext context) => Theme(
    data: navigationTheme(accent: accentViolet),
    child: Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Theme(
        data: navigationTheme(accent: accentViolet),
        child: child,
      ),
    ),
  );
}
