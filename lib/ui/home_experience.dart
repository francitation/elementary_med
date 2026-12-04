import 'dart:async';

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
        describeSession,
        resumePendingSession;
import 'story_screens.dart';
import 'flow_helix.dart';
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
    with WidgetsBindingObserver {
  final _scroll = ScrollController();
  bool _openingRoute = false;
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
        StorySprite.precacheAsset(
          StoryZombieSprites.asset,
        ).then<void>((_) {}, onError: (Object error, StackTrace stack) {}),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      _scheduleDayChange();
    }
  }

  @override
  void dispose() {
    _dayChangeTimer?.cancel();
    _scroll.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(studyProvider);
    final active = c.session != null && !c.session!.completed;
    final percent = practiceProgressPercent(c);
    final size = MediaQuery.sizeOf(context);
    final compact = size.height < 700;
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final heroStage = StoryWorldCatalog.world1.stages.firstWhere(
      (stage) =>
          stage.playable && (c.storyProgress[stage.id]?.bestStars ?? 0) == 0,
      orElse: () =>
          StoryWorldCatalog.world1.stages.lastWhere((s) => s.playable),
    );
    final activeStory = active && c.session!.purpose == 'story';
    final activePractice = active && !activeStory;

    Future<void> resumeSession() async {
      if (_openingRoute || c.busy || !active) return;
      _openingRoute = true;
      unawaited(HapticFeedback.selectionClick());
      try {
        await resumePendingSession(context, c);
      } finally {
        _openingRoute = false;
      }
    }

    final header = Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: FlowWordmark(size: size.width < 400 ? 24 : 27),
            ),
          ),
          const PomodoroControlButton(),
          IconButton(
            key: const Key('open-settings'),
            tooltip: 'Configuración de aprendizaje',
            onPressed: () => _push(context, const LearningSettingsScreen()),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
    );

    final helixHeight = textScale > 1.6
        ? 300.0
        : size.width >= 760 && size.height >= 700
        ? 260.0
        : compact
        ? 176.0
        : 204.0;
    final hero = _HelixHero(
      key: const Key('home-progress-ring'),
      percent: percent,
      height: helixHeight,
      reportProgress: _reportProgress,
      scrollController: _scroll,
      onReports: () => _push(context, const LearningReportsScreen()),
    );

    final practice = _PracticeHeroCard(
      key: const Key('home-practice'),
      goal: clinicalDailyGoal(c.history, DateTime.now()),
      resumeLabel: activePractice ? 'Continuar práctica' : null,
      resumeDetail: activePractice ? _resumeDescription(c.session!) : null,
      onResume: activePractice ? resumeSession : null,
      onTap: () => _push(context, const PracticeHubScreen()),
    );

    final explore = _ExploreStrip(
      key: const Key('home-explore'),
      onTap: () => _push(
        context,
        _ExploreLibraryScreen(browseState: widget.exploreBrowseState),
      ),
    );

    final history = _HistoryActionCard(
      key: const Key('home-history'),
      textScale: textScale,
      resumeLabel: activeStory ? 'Continuar' : null,
      resumeDetail: activeStory
          ? _resumeDescription(
              c.session!,
            ).replaceFirst('Historia · ', 'En curso · ')
          : 'Mundo 1 · ${heroStage.title}',
      progress: campaignProgressPercent(c.storyProgress),
      onResume: activeStory ? resumeSession : null,
      onTap: () => _push(context, const StoryMapScreen()),
    );

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 760 && textScale <= 1.3;
            final gap = wide
                ? FlowSpace.xl
                : compact
                ? FlowSpace.md
                : FlowSpace.lg;
            final children = wide
                ? <Widget>[
                    FlowReveal(child: header),
                    SizedBox(height: gap),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          flex: 6,
                          child: FlowReveal(index: 1, child: hero),
                        ),
                        SizedBox(width: gap),
                        Expanded(
                          flex: 5,
                          child: FlowReveal(index: 2, child: practice),
                        ),
                      ],
                    ),
                    SizedBox(height: gap),
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            flex: 4,
                            child: FlowReveal(index: 3, child: explore),
                          ),
                          SizedBox(width: gap),
                          Expanded(
                            flex: 7,
                            child: FlowReveal(index: 4, child: history),
                          ),
                        ],
                      ),
                    ),
                  ]
                : <Widget>[
                    FlowReveal(child: header),
                    FlowReveal(index: 1, child: hero),
                    FlowReveal(index: 2, child: practice),
                    SizedBox(height: gap),
                    FlowReveal(index: 3, child: explore),
                    SizedBox(height: gap),
                    FlowReveal(index: 4, child: history),
                  ];
            return Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: wide ? 980 : 560),
                child: ListView(
                  key: const Key('home-scroll'),
                  controller: _scroll,
                  // On tablets the composition breathes and sits lower,
                  // instead of leaving the bottom third empty.
                  padding: EdgeInsets.fromLTRB(
                    wide ? FlowSpace.xl : FlowSpace.lg,
                    wide
                        ? FlowSpace.lg
                        : compact
                        ? FlowSpace.xs
                        : FlowSpace.sm,
                    wide ? FlowSpace.xl : FlowSpace.lg,
                    FlowSpace.xl,
                  ),
                  children: children,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  static String _resumeDescription(StudySession session) =>
      describeSession(session);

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

/// The helix with its reading: the protagonist figure sits in the negative
/// space below the strand, asymmetric, left-aligned.
class _HelixHero extends StatelessWidget {
  const _HelixHero({
    super.key,
    required this.percent,
    required this.height,
    required this.reportProgress,
    required this.onReports,
    this.scrollController,
  });
  final int percent;
  final double height;
  final Stream<int>? reportProgress;
  final ScrollController? scrollController;
  final VoidCallback onReports;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: height,
        child: FlowHelix(
          progress: percent / 100,
          scrollController: scrollController,
        ),
      ),
      Transform.translate(
        offset: const Offset(0, -14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: FlowSpace.xs),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.end,
            runSpacing: FlowSpace.sm,
            spacing: FlowSpace.md,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: percent.toDouble()),
                    duration: FlowMotion.of(context, FlowMotion.slow * 2),
                    curve: FlowMotion.enter,
                    builder: (context, v, _) => Text(
                      '${v.round()}%',
                      style: FlowType.display.copyWith(
                        fontSize: 52,
                        foreground: Paint()
                          ..shader = const LinearGradient(
                            colors: [FlowColors.peach, FlowColors.amber],
                          ).createShader(const Rect.fromLTWH(0, 0, 120, 52)),
                      ),
                    ),
                  ),
                  const SizedBox(height: FlowSpace.xs),
                  const Text(
                    'Avance de Práctica',
                    style: TextStyle(
                      color: FlowColors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const Text(
                    'Preguntas clínicas aprendidas o consolidadas',
                    style: FlowType.caption,
                  ),
                ],
              ),
              if (reportProgress != null)
                StreamBuilder<int>(
                  stream: reportProgress,
                  builder: (context, snapshot) {
                    final completed = snapshot.data;
                    if (completed == null) return const SizedBox.shrink();
                    final remaining = 10 - completed;
                    return Semantics(
                      button: true,
                      child: InkWell(
                        onTap: onReports,
                        borderRadius: BorderRadius.circular(FlowRadius.chip),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  value: completed == 0 ? .02 : completed / 10,
                                  strokeWidth: 2.5,
                                  color: FlowColors.lilac,
                                  backgroundColor: FlowColors.line,
                                ),
                              ),
                              const SizedBox(width: FlowSpace.sm),
                              Text(
                                remaining == 1
                                    ? 'Próximo informe · falta 1 sesión'
                                    : 'Próximo informe · faltan $remaining sesiones',
                                style: const TextStyle(
                                  color: FlowColors.mist,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: FlowSpace.xs),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: FlowColors.slate,
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _PracticeHeroCard extends StatelessWidget {
  final String? resumeLabel, resumeDetail;
  final VoidCallback? onResume;
  final VoidCallback onTap;
  final ({int today, int remaining, int total}) goal;

  const _PracticeHeroCard({
    super.key,
    required this.goal,
    this.resumeLabel,
    this.resumeDetail,
    this.onResume,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final target = goal.today + goal.remaining;
    final dayFraction = target == 0 ? 1.0 : goal.today / target;
    return FlowSurface(
      level: FlowLevel.hero,
      glow: FlowColors.blueBright,
      padding: const EdgeInsets.fromLTRB(
        FlowSpace.xl,
        FlowSpace.xl,
        FlowSpace.xl,
        FlowSpace.lg,
      ),
      onTap: onTap,
      semanticLabel: 'Práctica',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FlowEyebrow('Hoy'),
                    const SizedBox(height: FlowSpace.sm),
                    Text('Práctica', style: FlowType.headline),
                    const SizedBox(height: FlowSpace.xs),
                    const Text(
                      'Clínica, Laboratorio y Fármacos',
                      style: FlowType.body,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: FlowSpace.md),
              FlowFigure(
                value: '${goal.today}',
                label: 'revisadas hoy',
                size: 44,
                crossAxisAlignment: CrossAxisAlignment.end,
              ),
            ],
          ),
          const SizedBox(height: FlowSpace.lg),
          FlowMeter(value: dayFraction, semanticsLabel: 'Meta de hoy'),
          const SizedBox(height: FlowSpace.sm),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: FlowSpace.md,
            runSpacing: FlowSpace.xxs,
            children: [
              Text(
                goal.remaining == 0
                    ? 'Meta de hoy cumplida'
                    : 'Faltan ${flowNumber(goal.remaining)} para ir al día con el plan',
                style: FlowType.caption.copyWith(color: FlowColors.mist),
              ),
              Text(
                '${flowNumber(goal.total)} de 9.000 revisadas en total',
                style: FlowType.caption,
              ),
            ],
          ),
          if ((resumeDetail ?? '').isNotEmpty) ...[
            const SizedBox(height: FlowSpace.md),
            FlowChip(resumeDetail!, icon: Icons.bookmark_rounded),
          ],
          const SizedBox(height: FlowSpace.lg),
          FilledButton.icon(
            key: const Key('home-practice-action'),
            onPressed: onResume ?? onTap,
            icon: Icon(
              onResume == null
                  ? Icons.arrow_forward_rounded
                  : Icons.play_arrow_rounded,
              size: 20,
            ),
            label: Text(resumeLabel ?? 'Elegir tema'),
          ),
        ],
      ),
    );
  }
}

/// Explore is reference material: a calm, horizontal strip, lighter in weight
/// than the two study entries.
class _ExploreStrip extends StatelessWidget {
  const _ExploreStrip({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FlowSurface(
    onTap: onTap,
    semanticLabel: 'Explorar',
    glow: FlowColors.violet,
    tint: FlowColors.plum,
    padding: const EdgeInsets.fromLTRB(
      FlowSpace.md,
      FlowSpace.md,
      FlowSpace.lg,
      FlowSpace.md,
    ),
    child: Row(
      children: [
        const _GlyphTile(
          icon: Icons.auto_stories_outlined,
          accent: FlowColors.lilac,
          size: 52,
        ),
        const SizedBox(width: FlowSpace.md),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Explorar', style: FlowType.title),
              SizedBox(height: FlowSpace.xxs),
              Text(
                'Teoría, valores de laboratorio y fármacos',
                style: FlowType.body,
              ),
              SizedBox(height: FlowSpace.sm),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  FlowChip('Teoría', color: FlowColors.lilac),
                  FlowChip('Laboratorio', color: FlowColors.ice),
                  FlowChip('Fármacos', color: FlowColors.peach),
                ],
              ),
            ],
          ),
        ),
        const Icon(Icons.arrow_forward_rounded, color: FlowColors.lilac),
      ],
    ),
  );
}

/// Story is the game: a warm dusk scene with the hero's foe on the horizon.
class _HistoryActionCard extends StatelessWidget {
  final VoidCallback onTap;
  final double textScale;
  final String? resumeLabel, resumeDetail;
  final VoidCallback? onResume;
  final int progress;
  const _HistoryActionCard({
    super.key,
    required this.onTap,
    required this.textScale,
    required this.progress,
    this.resumeLabel,
    this.resumeDetail,
    this.onResume,
  });

  @override
  Widget build(BuildContext context) => FlowSurface(
    onTap: onTap,
    semanticLabel: 'Historia',
    tint: const Color(0xFF3A1F3D),
    glow: FlowColors.salmon,
    clip: true,
    padding: EdgeInsets.zero,
    child: Stack(
      children: [
        const Positioned.fill(
          child: RepaintBoundary(child: CustomPaint(painter: _DuskPainter())),
        ),
        Positioned(
          right: 12,
          top: _DuskPainter.horizon - 98,
          child: const ExcludeSemantics(
            child: StorySprite(
              asset: StoryZombieSprites.asset,
              columns: StoryZombieSprites.columns,
              rows: StoryZombieSprites.rows,
              frame: 0,
              size: 104,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(FlowSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // The scene band above the horizon holds the text and the foe.
              ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: _DuskPainter.horizon - FlowSpace.xl,
                ),
                child: Padding(
                  padding: const EdgeInsets.only(right: 104),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FlowEyebrow(
                        'Campaña · $progress %',
                        color: FlowColors.peach,
                      ),
                      const SizedBox(height: FlowSpace.sm),
                      const Text('Historia', style: FlowType.headline),
                      const SizedBox(height: FlowSpace.xs),
                      Text(
                        resumeDetail ?? 'Avanza en la campaña',
                        style: FlowType.body.copyWith(
                          color: const Color(0xFFE9D6D6),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: FlowSpace.lg),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: Key(
                    onResume == null
                        ? 'home-start-story'
                        : 'home-continue-story',
                  ),
                  onPressed: onResume ?? onTap,
                  style: FilledButton.styleFrom(
                    foregroundColor: const Color(0xFF2A1220),
                    backgroundBuilder: (context, states, child) => DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(FlowRadius.control),
                        gradient: const LinearGradient(
                          colors: [FlowColors.amber, FlowColors.salmon],
                        ),
                      ),
                      child: child,
                    ),
                  ),
                  icon: Icon(
                    onResume == null
                        ? Icons.arrow_forward_rounded
                        : Icons.play_arrow_rounded,
                    size: 20,
                  ),
                  label: Text(resumeLabel ?? 'Comenzar historia'),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _DuskPainter extends CustomPainter {
  const _DuskPainter();

  /// Distance of the horizon from the top: the foe stands on it, the
  /// action sits below it.
  static const horizon = 118.0;

  @override
  void paint(Canvas canvas, Size size) {
    final sun = Offset(size.width * .78, horizon);
    canvas.drawCircle(
      sun,
      size.width * .42,
      Paint()
        ..shader = RadialGradient(
          colors: [
            FlowColors.salmon.withValues(alpha: .34),
            FlowColors.salmon.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: sun, radius: size.width * .42)),
    );
    canvas.drawLine(
      Offset(0, horizon),
      Offset(size.width, horizon),
      Paint()
        ..shader = LinearGradient(
          colors: [
            FlowColors.peach.withValues(alpha: 0),
            FlowColors.peach.withValues(alpha: .5),
            FlowColors.amber.withValues(alpha: .15),
          ],
        ).createShader(Rect.fromLTWH(0, horizon, size.width, 1))
        ..strokeWidth = 1,
    );
    canvas.drawRect(
      Rect.fromLTWH(0, horizon, size.width, size.height - horizon),
      Paint()..color = const Color(0x33000000),
    );
  }

  @override
  bool shouldRepaint(_DuskPainter oldDelegate) => false;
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

  Color get _tabAccent => switch (_tabController.index) {
    1 => FlowColors.ice,
    2 => FlowColors.peach,
    _ => FlowColors.lilac,
  };

  @override
  Widget build(BuildContext context) => Theme(
    data: navigationTheme(accent: _tabAccent),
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
                color: _theoryInk.expanded ? FlowColors.lilac : null,
              ),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.only(bottom: FlowSpace.sm),
            child: TabBar(
              controller: _tabController,
              isScrollable: false,
              padding: const EdgeInsets.symmetric(horizontal: FlowSpace.md),
              labelPadding: const EdgeInsets.symmetric(horizontal: 4),
              dividerHeight: 0,
              splashBorderRadius: BorderRadius.circular(FlowRadius.control),
              indicatorSize: TabBarIndicatorSize.tab,
              labelColor: Color.lerp(_tabAccent, FlowColors.white, .55),
              unselectedLabelColor: FlowColors.slate,
              indicator: BoxDecoration(
                borderRadius: BorderRadius.circular(FlowRadius.control),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    _tabAccent.withValues(alpha: .26),
                    _tabAccent.withValues(alpha: .12),
                  ],
                ),
                border: Border.all(color: _tabAccent.withValues(alpha: .55)),
              ),
              tabs: const [
                _ExploreTab(Icons.auto_stories_outlined, 'Teoría médica'),
                _ExploreTab(Icons.science_outlined, 'Laboratorio'),
                _ExploreTab(Icons.medication_outlined, 'Fármacos'),
              ],
            ),
          ),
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

class _ExploreTab extends StatelessWidget {
  const _ExploreTab(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final roomy = MediaQuery.sizeOf(context).width >= 480;
    return Tab(
      height: 42,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (roomy) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
            ),
          ),
        ],
      ),
    );
  }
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
              FlowReveal(
                child: FlowSurface(
                  level: FlowLevel.hero,
                  glow: FlowColors.violet,
                  tint: FlowColors.plum,
                  padding: const EdgeInsets.all(FlowSpace.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FlowEyebrow('Teoría médica'),
                      const SizedBox(height: FlowSpace.sm),
                      const Text(
                        'Razonamiento clínico',
                        style: FlowType.headline,
                      ),
                      const SizedBox(height: FlowSpace.xs),
                      const Text(
                        'Informes hasta el 2 de diciembre de 2026',
                        style: FlowType.body,
                      ),
                      const SizedBox(height: FlowSpace.lg),
                      Wrap(
                        spacing: FlowSpace.xl,
                        runSpacing: FlowSpace.md,
                        children: [
                          FlowFigure(
                            value: '${practiceReflections.length}',
                            label: 'áreas',
                            size: 30,
                          ),
                          FlowFigure(
                            value:
                                '${practiceReflections.values.fold(0, (n, list) => n + list.length)}',
                            label: 'explicaciones',
                            size: 30,
                            color: FlowColors.lilac,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              for (final area in practiceReflections.entries)
                _ExploreExpandableCard(
                  key: PageStorageKey(area.key),
                  title: area.key,
                  accent: FlowColors.familyAt(
                    practiceReflections.keys.toList().indexOf(area.key),
                  ),
                  icon: flowTopicIcon(area.key),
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
                                  style: FlowType.title.copyWith(fontSize: 17),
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
                                                      color: FlowColors.peach,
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
          const Icon(
            Icons.search_off_rounded,
            size: 42,
            color: FlowColors.lilac,
          ),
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
    accent: FlowColors.ice,
    children: [for (final line in lines) _ReferenceLine(line)],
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
  final Color accent;
  final IconData? icon;

  const _ExploreExpandableCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.horizontalPadding = AppSpace.lg,
    this.accent = FlowColors.ice,
    this.icon,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: FlowSpace.sm),
    child: FlowSurface(
      padding: EdgeInsets.zero,
      clip: true,
      child: Material(
        type: MaterialType.transparency,
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          iconColor: accent,
          leading: icon == null
              ? null
              : Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(11),
                    color: accent.withValues(alpha: .14),
                    border: Border.all(color: accent.withValues(alpha: .28)),
                  ),
                  child: Icon(icon, color: accent, size: 19),
                ),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          title: Text(title, style: FlowType.title.copyWith(fontSize: 16)),
          subtitle: Text(
            subtitle,
            style: FlowType.caption,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          childrenPadding: EdgeInsets.fromLTRB(
            horizontalPadding,
            0,
            horizontalPadding,
            AppSpace.lg,
          ),
          children: children,
        ),
      ),
    ),
  );
}

/// One reference split into its parts: the analyte, its range as the
/// figure, and the context in a quieter line.
class _ReferenceLine extends StatelessWidget {
  const _ReferenceLine(this.line);
  final String line;

  @override
  Widget build(BuildContext context) {
    final colon = line.indexOf(': ');
    if (colon < 0) {
      return Text(line, style: AppType.clinicalCase.copyWith(fontSize: 15));
    }
    final name = line.substring(0, colon);
    final parts = line.substring(colon + 2).split(' · ');
    final value = parts.first;
    final context_ = parts.skip(1).join(' · ');
    return Semantics(
      label: line,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: FlowSpace.sm),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: FlowColors.line)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: FlowSpace.md,
              runSpacing: FlowSpace.xxs,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: FlowColors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                Text(
                  value,
                  style: const TextStyle(
                    color: FlowColors.ice,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            if (context_.isNotEmpty) Text(context_, style: FlowType.caption),
          ],
        ),
      ),
    );
  }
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
                        accent: FlowColors.peach,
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
        Text(title, style: FlowType.eyebrow.copyWith(color: FlowColors.peach)),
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
    final c = ref.watch(studyProvider);
    final bank = c.bank;
    final pending =
        c.session != null &&
            !c.session!.completed &&
            c.session!.purpose != 'story'
        ? c.session
        : null;
    final clinicalQuestionCount = bank.clinicalEligibleQuestionIds.length;
    final clinicalThemeCount = bank.clinicalThemes.length;
    void open(String title, Widget child) => Navigator.of(context).push(
      flowRoute(
        context,
        (_) => _PracticeModuleRoute(title: title, child: child),
      ),
    );
    final clinical = _ClinicalEntry(
      questions: clinicalQuestionCount,
      themes: clinicalThemeCount,
      onTap: () => open('Clínica', const ClinicalAreaScreen()),
    );
    final laboratory = _BankTile(
      title: 'Laboratorio',
      description: 'Valores, interpretación y temas clínicos',
      icon: Icons.science_outlined,
      accent: FlowColors.lilac,
      onTap: () => open('Laboratorio', const LaboratoryScreen()),
    );
    final pharmacology = _BankTile(
      title: 'Fármacos',
      description: 'Urgencias · adultos',
      icon: Icons.medication_outlined,
      accent: FlowColors.peach,
      onTap: () => open('Fármacos', const PharmacologyScreen()),
    );
    return Theme(
      data: navigationTheme(accent: accentViolet),
      child: Scaffold(
        appBar: AppBar(title: const Text('Practicar')),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 980),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                FlowSpace.lg,
                FlowSpace.md,
                FlowSpace.lg,
                FlowSpace.xl,
              ),
              children: [
                if (pending != null) ...[
                  FlowReveal(
                    index: 1,
                    child: _ResumeStrip(
                      session: pending,
                      onTap: () {
                        if (!c.busy) {
                          unawaited(resumePendingSession(context, c));
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: FlowSpace.md),
                ],
                FlowReveal(index: 1, child: clinical),
                const SizedBox(height: FlowSpace.xl),
                const FlowReveal(index: 2, child: FlowEyebrow('Otros bancos')),
                const SizedBox(height: FlowSpace.md),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scale =
                        MediaQuery.textScalerOf(context).scale(16) / 16;
                    if (constraints.maxWidth >= 340 && scale <= 1.3) {
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: FlowReveal(index: 3, child: laboratory),
                            ),
                            const SizedBox(width: FlowSpace.md),
                            Expanded(
                              child: FlowReveal(index: 4, child: pharmacology),
                            ),
                          ],
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FlowReveal(index: 3, child: laboratory),
                        const SizedBox(height: FlowSpace.md),
                        FlowReveal(index: 4, child: pharmacology),
                      ],
                    );
                  },
                ),
                const SizedBox(height: FlowSpace.xxl),
                const FlowReveal(
                  index: 5,
                  child: Row(
                    children: [
                      Icon(
                        Icons.auto_graph_rounded,
                        size: 18,
                        color: FlowColors.slate,
                      ),
                      SizedBox(width: FlowSpace.sm),
                      Expanded(
                        child: Text(
                          'Cada respuesta afina el repaso adaptativo. Tu progreso se guarda en este dispositivo.',
                          style: FlowType.caption,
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
    );
  }
}

/// The main bank gets the hero material and a protagonist figure.
class _ClinicalEntry extends StatelessWidget {
  const _ClinicalEntry({
    required this.questions,
    required this.themes,
    required this.onTap,
  });
  final int questions, themes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FlowSurface(
    level: FlowLevel.hero,
    glow: FlowColors.blueBright,
    onTap: onTap,
    semanticLabel: 'Clínica',
    padding: const EdgeInsets.all(FlowSpace.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _GlyphTile(
              icon: Icons.medical_information_outlined,
              accent: FlowColors.blueBright,
              size: 52,
            ),
            const Spacer(),
            const FlowChip('Banco principal', icon: Icons.star_rounded),
          ],
        ),
        const SizedBox(height: FlowSpace.xl),
        const Text('Clínica', style: FlowType.headline),
        const SizedBox(height: FlowSpace.xs),
        Text('Casos clínicos por especialidad y tema', style: FlowType.body),
        const SizedBox(height: FlowSpace.xl),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Wrap(
                spacing: FlowSpace.xl,
                runSpacing: FlowSpace.md,
                children: [
                  FlowFigure(
                    value: flowNumber(questions),
                    label: 'preguntas',
                    size: 32,
                  ),
                  FlowFigure(value: '$themes', label: 'temas', size: 32),
                ],
              ),
            ),
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: FlowColors.blue,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                color: FlowColors.abyss,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// Secondary banks: compact, vertical tiles with their own accent.
class _BankTile extends StatelessWidget {
  const _BankTile({
    required this.title,
    required this.description,
    required this.icon,
    required this.accent,
    required this.onTap,
  });
  final String title, description;
  final IconData icon;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FlowSurface(
    onTap: onTap,
    semanticLabel: title,
    glow: accent,
    padding: const EdgeInsets.all(FlowSpace.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _GlyphTile(icon: icon, accent: accent, size: 40),
            const Spacer(),
            Icon(Icons.arrow_forward_rounded, color: accent, size: 20),
          ],
        ),
        const SizedBox(height: FlowSpace.lg),
        Text(title, style: FlowType.title),
        const SizedBox(height: FlowSpace.xs),
        Text(
          description,
          style: FlowType.caption.copyWith(color: FlowColors.mist),
        ),
      ],
    ),
  );
}

/// An icon set in a small lit tile: the glyph carries the accent, the tile
/// the material.
class _GlyphTile extends StatelessWidget {
  const _GlyphTile({
    required this.icon,
    required this.accent,
    required this.size,
  });
  final IconData icon;
  final Color accent;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .3),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accent.withValues(alpha: .26), accent.withValues(alpha: .06)],
      ),
      border: Border.all(color: accent.withValues(alpha: .3)),
    ),
    child: Icon(icon, color: accent, size: size * .52),
  );
}

class _PracticeModuleRoute extends StatelessWidget {
  final String title;
  final Widget child;
  const _PracticeModuleRoute({required this.title, required this.child});

  // Each bank keeps its own accent through its screens.
  Color get _accent => switch (title) {
    'Laboratorio' => FlowColors.lilac,
    'Fármacos' => FlowColors.peach,
    _ => accentViolet,
  };

  @override
  Widget build(BuildContext context) => Theme(
    data: navigationTheme(accent: _accent),
    child: Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Theme(
        data: navigationTheme(accent: _accent),
        child: child,
      ),
    ),
  );
}

/// A pending session, offered first so a study break never loses its place.
class _ResumeStrip extends StatelessWidget {
  const _ResumeStrip({required this.session, required this.onTap});
  final StudySession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (module, accent) = switch (session.moduleId) {
      'pharmacology' => ('Fármacos', FlowColors.peach),
      'clinical' => ('Clínica', FlowColors.blueBright),
      _ => ('Laboratorio', FlowColors.lilac),
    };
    final done = session.attempts.length;
    final total = session.limit <= 0 ? 1 : session.limit;
    return FlowSurface(
      key: const Key('hub-resume'),
      onTap: onTap,
      tint: Color.lerp(FlowColors.deep, accent, .14),
      padding: const EdgeInsets.fromLTRB(
        FlowSpace.lg,
        FlowSpace.lg,
        FlowSpace.lg,
        FlowSpace.lg,
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [accent, Color.lerp(accent, FlowColors.violet, .45)!],
              ),
              boxShadow: [
                BoxShadow(
                  color: accent.withValues(alpha: .35),
                  blurRadius: 18,
                  spreadRadius: -4,
                ),
              ],
            ),
            child: const Icon(
              Icons.play_arrow_rounded,
              color: FlowColors.abyss,
              size: 26,
            ),
          ),
          const SizedBox(width: FlowSpace.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FlowEyebrow('Continuar donde quedaste', color: accent),
                const SizedBox(height: FlowSpace.xs),
                Text(
                  '$module · pregunta ${done + 1} de ${session.limit}',
                  style: FlowType.title.copyWith(fontSize: 15),
                ),
                const SizedBox(height: FlowSpace.sm),
                FlowMeter(
                  value: done / total,
                  colors: [accent, Color.lerp(accent, FlowColors.white, .4)!],
                  height: 4,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
