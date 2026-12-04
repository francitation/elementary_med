import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/controller.dart';
import '../domain/models.dart';
import '../domain/story_mode.dart';
import 'practice.dart';
import 'theme.dart';
import 'story_hero_sprites.dart';
import 'shell.dart' show settlePendingSession;

class StorySprite extends StatefulWidget {
  final String asset;
  final int columns;
  final int rows;
  final int frame;
  final double size;
  final double? aspectRatio;
  final Rect? sourceCrop;
  final double secondRowYOffset;
  const StorySprite({
    super.key,
    required this.asset,
    required this.columns,
    required this.rows,
    required this.frame,
    required this.size,
    this.aspectRatio,
    this.sourceCrop,
    this.secondRowYOffset = 0,
  });

  @override
  State<StorySprite> createState() => _StorySpriteState();

  static Future<ui.Image> precacheAsset(String asset) =>
      _StorySpriteState._load(asset);
  static bool isCached(String asset) =>
      _StorySpriteState._decoded.containsKey(asset);
}

class _StorySpriteState extends State<StorySprite> {
  static final Map<String, Future<ui.Image>> _cache = {};
  static final Map<String, ui.Image> _decoded = {};
  late Future<ui.Image> _image;

  @override
  void initState() {
    super.initState();
    _image = _load(widget.asset);
  }

  @override
  void didUpdateWidget(covariant StorySprite oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset != widget.asset) _image = _load(widget.asset);
  }

  static Future<ui.Image> _load(String asset) => _cache.putIfAbsent(
    asset,
    () async {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(Uint8List.sublistView(data));
      final frame = await codec.getNextFrame();
      codec.dispose();
      _decoded[asset] = frame.image;
      return frame.image;
    },
  );

  @override
  Widget build(BuildContext context) {
    final ready = _decoded[widget.asset];
    if (ready != null) return _paint(ready);
    return FutureBuilder<ui.Image>(
      future: _image,
      builder: (context, snapshot) {
        final image = snapshot.data;
        if (image == null) {
          return SizedBox(width: widget.size, height: widget.size);
        }
        return _paint(image);
      },
    );
  }

  Widget _paint(ui.Image image) {
    final crop = widget.sourceCrop;
    final ratio =
        widget.aspectRatio ??
        ((image.width / widget.columns) /
            (image.height / widget.rows) *
            (crop?.width ?? 1) /
            (crop?.height ?? 1));
    return CustomPaint(
      size: Size(widget.size * ratio, widget.size),
      painter: _SpritePainter(
        image,
        widget.columns,
        widget.rows,
        widget.frame,
        widget.sourceCrop,
        widget.secondRowYOffset,
      ),
    );
  }
}

class _SpritePainter extends CustomPainter {
  final ui.Image image;
  final int columns, rows, frame;
  final Rect? sourceCrop;
  final double secondRowYOffset;
  const _SpritePainter(
    this.image,
    this.columns,
    this.rows,
    this.frame,
    this.sourceCrop,
    this.secondRowYOffset,
  );
  @override
  void paint(Canvas canvas, Size size) {
    final col = frame % columns;
    final row = frame ~/ columns;
    final cell = Rect.fromLTWH(
      image.width * col / columns,
      image.height * row / rows,
      image.width / columns,
      image.height / rows,
    );
    final crop = sourceCrop;
    final source = crop == null
        ? cell
        : Rect.fromLTWH(
            cell.left + cell.width * crop.left,
            cell.top + cell.height * crop.top,
            cell.width * crop.width,
            cell.height * crop.height,
          );
    if (row > 0 && secondRowYOffset != 0) {
      // Keep feet aligned when atlas rows have slightly different transparent padding.
      canvas.translate(0, size.height * secondRowYOffset);
    }
    canvas.drawImageRect(
      image,
      source,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  @override
  bool shouldRepaint(covariant _SpritePainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.frame != frame ||
      oldDelegate.columns != columns ||
      oldDelegate.rows != rows ||
      oldDelegate.sourceCrop != sourceCrop ||
      oldDelegate.secondRowYOffset != secondRowYOffset;
}

/// Atlas metadata for the walking zombies. Each row keeps its own transparent
/// bounds so all four character variants share a grounded, consistent scale.
class StoryZombieSprites {
  static const asset = 'assets/story/story-zombies-craftpix-green-v1.png';
  static const columns = 4;
  static const rows = 4;
  static const lanes = 5;
  // Keep the lane assigned to each enemy stable; spread their feet across
  // the visible dirt path so adjacent sprites remain distinct on a phone.
  static const laneOrder = [0, 4, 2, 1, 3];
  static const laneBottomOffsetsBodyHeights = [.5, .375, .25, .125, 0.0];
  static const strideBodyHeights = .12;

  static int frameForProgress({
    required int variant,
    required int id,
    required double progress,
    required double trackWidth,
    required double bodyHeight,
  }) {
    final stride = math.max(1.0, bodyHeight * strideBodyHeights);
    final traveled = progress.clamp(0.0, 1.0) * trackWidth;
    final step = (traveled / (stride / columns)).floor();
    return (variant % rows) * columns + (step + id * 2) % columns;
  }

  static int laneForId(int id) => laneOrder[id % lanes];

  static double bottomForId({
    required int id,
    required double ground,
    required double bodyHeight,
  }) => ground + laneBottomOffsetsBodyHeights[laneForId(id)] * bodyHeight;
}

/// Shared scene proportions for backdrop, floor, sprite feet, and shadows.
class StoryCombatGeometry {
  static const groundY = .78;
  static const groundBottom = 1 - groundY;

  final double width;
  final double height;
  final double ground;
  final double heroHeight;
  final double zombieHeight;

  const StoryCombatGeometry._(
    this.width,
    this.height,
    this.ground,
    this.heroHeight,
    this.zombieHeight,
  );

  factory StoryCombatGeometry(Size size) {
    final height = size.height;
    // Visible body dimensions, rather than transparent atlas cell dimensions.
    final hero = (height * .57).clamp(58.0, 118.0);
    final zombie = (height * .54).clamp(54.0, 112.0);
    return StoryCombatGeometry._(
      size.width,
      height,
      height * groundBottom,
      hero,
      zombie,
    );
  }
}

class _CombatGroundShadow extends StatelessWidget {
  final double width;
  final double height;
  final Color color;

  const _CombatGroundShadow({
    required this.width,
    this.height = 5,
    this.color = const Color(0x553c3023),
  });

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(999),
      boxShadow: const [
        BoxShadow(color: Color(0x333c3023), blurRadius: 5, spreadRadius: 1),
      ],
    ),
  );
}

/// Scene coordinates share the original panorama's scale with the backdrop.
class StoryMapGeometry {
  static const sourceSize = Size(2172, 724);
  static const _nodes = [
    Offset(.095, .52),
    Offset(.19, .60),
    Offset(.28, .64),
    Offset(.37, .665),
    Offset(.46, .65),
    Offset(.55, .65),
    Offset(.64, .71),
    Offset(.73, .58),
    Offset(.83, .56),
    Offset(.94, .52),
  ];
  static const _feet = [
    Offset(.04, .575),
    Offset(.1425, .56),
    Offset(.235, .625),
    Offset(.325, .655),
    Offset(.415, .67),
    Offset(.505, .645),
    Offset(.595, .71),
    Offset(.685, .65),
    Offset(.78, .58),
    Offset(.885, .52),
  ];
  final Size size;
  StoryMapGeometry(Size viewport)
    : size = Size(
        math.max(400.0, math.max(viewport.height, viewport.width / 3)) * 3,
        math.max(400.0, math.max(viewport.height, viewport.width / 3)),
      );
  Offset _project(Offset point) =>
      Offset(point.dx * size.width, point.dy * size.height);
  Offset node(int number) => _project(_nodes[number - 1]);
  Offset heroFeet(int number) => _project(_feet[number - 1]);
}

String storyTimeLabel(int milliseconds) => (milliseconds / 1000)
    .toStringAsFixed(milliseconds % 1000 == 0 ? 0 : 1)
    .replaceAll('.', ',');

/// Enters a battle through an iris that opens from the stage marker, with a
/// warm rim on its edge; popping closes it back onto the map.
Route<void> storyBattleRoute(Offset origin) => PageRouteBuilder<void>(
  transitionDuration: const Duration(milliseconds: 640),
  reverseTransitionDuration: const Duration(milliseconds: 420),
  pageBuilder: (_, _, _) => const PracticeScreen(),
  transitionsBuilder: (context, animation, _, child) {
    final t = CurvedAnimation(
      parent: animation,
      curve: Curves.easeInOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return AnimatedBuilder(
      animation: t,
      child: child,
      builder: (context, child) {
        if (t.value >= 1) return child!;
        final size = MediaQuery.sizeOf(context);
        final reach = [
          Offset.zero,
          Offset(size.width, 0),
          Offset(0, size.height),
          Offset(size.width, size.height),
        ].map((corner) => (corner - origin).distance).reduce(math.max);
        // Starts at the marker's own size so the circle seems to open up.
        final radius = ui.lerpDouble(28, reach, t.value)!;
        return CustomPaint(
          foregroundPainter: _IrisRimPainter(origin, radius, 1 - t.value),
          child: ClipPath(clipper: _IrisClipper(origin, radius), child: child),
        );
      },
    );
  },
);

class _IrisClipper extends CustomClipper<Path> {
  const _IrisClipper(this.center, this.radius);
  final Offset center;
  final double radius;

  @override
  Path getClip(Size size) =>
      Path()..addOval(Rect.fromCircle(center: center, radius: radius));

  @override
  bool shouldReclip(_IrisClipper old) =>
      old.center != center || old.radius != radius;
}

class _IrisRimPainter extends CustomPainter {
  const _IrisRimPainter(this.center, this.radius, this.strength);
  final Offset center;
  final double radius, strength;

  @override
  void paint(Canvas canvas, Size size) {
    if (strength <= 0) return;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = FlowColors.amber.withValues(alpha: .45 * strength)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: .7 * strength),
    );
  }

  @override
  bool shouldRepaint(_IrisRimPainter old) =>
      old.radius != radius || old.strength != strength;
}

class StoryMapScreen extends ConsumerStatefulWidget {
  const StoryMapScreen({super.key});

  @override
  ConsumerState<StoryMapScreen> createState() => _StoryMapScreenState();
}

class _StoryMapScreenState extends ConsumerState<StoryMapScreen> {
  final ScrollController _scroll = ScrollController();
  final ScrollController _verticalScroll = ScrollController();
  StoryStageDefinition? _selected;
  String? _centeredScene;
  // The selected stage's circle: the battle opens from there.
  final GlobalKey _stageAnchor = GlobalKey();

  Route<void> _battleRoute() {
    final box = _stageAnchor.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || FlowMotion.reduced(context)) {
      return flowRoute(context, (_) => const PracticeScreen());
    }
    return storyBattleRoute(box.localToGlobal(box.size.center(Offset.zero)));
  }

  @override
  void dispose() {
    _scroll.dispose();
    _verticalScroll.dispose();
    super.dispose();
  }

  StoryStageDefinition _current(StudyController c) {
    final stages = StoryWorldCatalog.world1.stages;
    final active = c.session;
    if (active?.purpose == 'story' && active?.completed == false) {
      return stages.firstWhere(
        (stage) => stage.id == active!.storyStageId,
        orElse: () => stages.first,
      );
    }
    for (final stage in stages) {
      if (stage.playable && (c.storyProgress[stage.id]?.bestStars ?? 0) == 0) {
        final prior = stage.number == 1
            ? true
            : (c.storyProgress[stages[stage.number - 2].id]?.bestStars ?? 0) >
                  0;
        if (prior) return stage;
      }
    }
    return stages.lastWhere((stage) => stage.playable);
  }

  bool _unlocked(StudyController c, StoryStageDefinition stage) =>
      stage.number == 1 ||
      (c
                  .storyProgress[StoryWorldCatalog
                      .world1
                      .stages[stage.number - 2]
                      .id]
                  ?.bestStars ??
              0) >
          0;

  void _center(
    StoryStageDefinition stage,
    StoryMapGeometry scene,
    Size viewport,
  ) {
    final sceneKey = '${stage.id}|${scene.size}|$viewport';
    if (_centeredScene == sceneKey) return;
    _centeredScene = sceneKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scroll.hasClients) {
        _scroll.jumpTo(
          (scene.node(stage.number).dx - viewport.width / 2).clamp(
            0.0,
            _scroll.position.maxScrollExtent,
          ),
        );
      }
      if (_verticalScroll.hasClients) {
        _verticalScroll.jumpTo(
          (scene.heroFeet(stage.number).dy - viewport.height * .7).clamp(
            0.0,
            _verticalScroll.position.maxScrollExtent,
          ),
        );
      }
    });
  }

  Future<void> _openStage(StudyController c, StoryStageDefinition stage) async {
    if (c.session?.purpose == 'story' && c.session?.completed == false) {
      final active = StoryWorldCatalog.world1.stages.firstWhere(
        (item) => item.id == c.session!.storyStageId,
      );
      setState(() => _selected = active);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Continúa la etapa que tienes en curso.')),
      );
      return;
    }
    setState(() => _selected = stage);
    if (!stage.playable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Esta etapa se abrirá al ampliar el mundo.'),
        ),
      );
    } else if (!_unlocked(c, stage)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Completa la etapa anterior para abrir esta.'),
        ),
      );
    }
  }

  Future<void> _enter(StudyController c, StoryStageDefinition stage) async {
    await Future.wait([
      StorySprite.precacheAsset(StoryHeroSprites.asset),
      StorySprite.precacheAsset(StoryZombieSprites.asset),
      precacheImage(
        const AssetImage('assets/story/world1-combat-arena-v2.png'),
        context,
      ),
      precacheImage(
        const AssetImage('assets/story/world1-combat-foreground-v1.png'),
        context,
      ),
    ]);
    final active = c.session;
    if (!mounted) return;
    if (active != null && !active.completed && active.purpose != 'story') {
      // Another activity is pending: continue it or close it first.
      if (!await settlePendingSession(
        context,
        c,
        moduleId: 'story',
        mode: 'zombie',
      )) {
        return;
      }
    } else if (active != null && !active.completed) {
      c.resume();
      if (mounted) await Navigator.of(context).push(_battleRoute());
      return;
    }
    final ok = await c.tryStartStoryStage(stage);
    if (ok && mounted) await Navigator.of(context).push(_battleRoute());
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(studyProvider);
    final world = StoryWorldCatalog.world1;
    final current = _current(c);
    final selected = _selected ?? current;
    final progress = c.storyProgress[selected.id];
    return Theme(
      data: navigationTheme(accent: sun),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: Text('${world.title} · ${world.subtitle}'),
            foregroundColor: nightText,
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, viewport) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: Row(
                        children: [
                          const Icon(Icons.park_rounded, color: successBright),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Una estrella abre la siguiente etapa',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                          Text(
                            '${world.stages.where((s) => s.playable && (c.storyProgress[s.id]?.bestStars ?? 0) > 0).length}/${world.stages.where((s) => s.playable).length}',
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, mapBox) {
                          final scene = StoryMapGeometry(
                            Size(viewport.maxWidth, mapBox.maxHeight),
                          );
                          final feet = scene.heroFeet(current.number);
                          _center(
                            current,
                            scene,
                            Size(viewport.maxWidth, mapBox.maxHeight),
                          );
                          return SingleChildScrollView(
                            controller: _verticalScroll,
                            child: SizedBox(
                              height: scene.size.height,
                              child: SingleChildScrollView(
                                controller: _scroll,
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width: scene.size.width,
                                  height: scene.size.height,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.asset(
                                        world.backgroundAsset,
                                        fit: BoxFit.fill,
                                      ),
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.white.withValues(
                                                alpha: .12,
                                              ),
                                              Colors.transparent,
                                              nightText.withValues(alpha: .10),
                                            ],
                                          ),
                                        ),
                                      ),
                                      for (final stage in world.stages)
                                        _StageMarker(
                                          stage: stage,
                                          stars:
                                              c
                                                  .storyProgress[stage.id]
                                                  ?.bestStars ??
                                              0,
                                          unlocked:
                                              stage.playable &&
                                              _unlocked(c, stage),
                                          selected: stage.id == selected.id,
                                          anchor: stage.id == selected.id
                                              ? _stageAnchor
                                              : null,
                                          left:
                                              scene.node(stage.number).dx - 26,
                                          top: scene.node(stage.number).dy - 46,
                                          onTap: () => _openStage(c, stage),
                                        ),
                                      Positioned(
                                        left: feet.dx - 18,
                                        top: feet.dy - 3,
                                        child: const _CombatGroundShadow(
                                          width: 36,
                                          height: 5,
                                        ),
                                      ),
                                      Positioned(
                                        left: feet.dx - 26.4,
                                        top: feet.dy - 75,
                                        child: StorySprite(
                                          key: const ValueKey('story-map-hero'),
                                          asset: StoryHeroSprites.asset,
                                          columns: 8,
                                          rows: 3,
                                          frame: 0,
                                          size: 75,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 16, 16, 18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF2A1D3A), FlowColors.deep],
                        ),
                        border: Border(
                          top: BorderSide(
                            color: FlowColors.peach.withValues(alpha: .35),
                          ),
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x88000000),
                            blurRadius: 24,
                            offset: Offset(0, -6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: AnimatedSwitcher(
                              duration: FlowMotion.of(
                                context,
                                FlowMotion.standard,
                              ),
                              transitionBuilder: (child, a) => FadeTransition(
                                opacity: a,
                                child: SlideTransition(
                                  position: Tween(
                                    begin: const Offset(0, .12),
                                    end: Offset.zero,
                                  ).animate(a),
                                  child: child,
                                ),
                              ),
                              child: Column(
                                key: ValueKey(selected.id),
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FlowEyebrow(
                                    'Etapa ${selected.number}',
                                    color: FlowColors.peach,
                                  ),
                                  const SizedBox(height: 4),
                                  Text(selected.title, style: FlowType.title),
                                  const SizedBox(height: 3),
                                  Text(
                                    c.session?.purpose == 'story' &&
                                            c.session?.completed == false
                                        ? 'Partida en curso · ${c.session!.attempts.length} respuestas'
                                        : progress == null
                                        ? selected.description
                                        : 'Mejor resultado · ${progress.bestStars} ${progress.bestStars == 1 ? 'estrella' : 'estrellas'}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: FlowType.body,
                                  ),
                                  const SizedBox(height: FlowSpace.sm),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      const FlowChip(
                                        '3 vidas',
                                        icon: Icons.favorite_rounded,
                                        color: FlowColors.salmon,
                                      ),
                                      FlowChip(
                                        'meta ≤${storyTimeLabel(selected.responseTargetMs)} s',
                                        icon: Icons.timer_outlined,
                                        color: FlowColors.amber,
                                      ),
                                      FlowChip(
                                        '${selected.waveSize} zombies',
                                        icon: Icons.groups_rounded,
                                        color: FlowColors.peach,
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpace.md),
                          FilledButton(
                            onPressed:
                                selected.playable && _unlocked(c, selected)
                                ? () => _enter(c, selected)
                                : null,
                            child: Text(
                              c.session?.purpose == 'story' &&
                                      c.session?.completed == false
                                  ? 'Continuar'
                                  : 'Jugar',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _StageMarker extends StatelessWidget {
  final StoryStageDefinition stage;
  final int stars;
  final bool unlocked, selected;
  final GlobalKey? anchor;
  final double left, top;
  final VoidCallback onTap;
  const _StageMarker({
    required this.stage,
    required this.stars,
    required this.unlocked,
    required this.selected,
    this.anchor,
    required this.left,
    required this.top,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Positioned(
    left: left,
    top: top,
    child: Semantics(
      key: ValueKey('story-stage-${stage.number}'),
      button: true,
      label: unlocked
          ? 'Etapa ${stage.number}, ${stage.title}, $stars estrellas'
          : 'Etapa ${stage.number}, bloqueada',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            height: 20,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            // A dark pill keeps the stars legible over bright scenery.
            decoration: BoxDecoration(
              color: const Color(0xB30A1834),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                3,
                (i) => Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 18,
                      color: Color(0xFF4A3B23),
                      shadows: [
                        Shadow(
                          color: Color(0x99000000),
                          offset: Offset(0, 1),
                          blurRadius: 3,
                        ),
                      ],
                    ),
                    Icon(
                      Icons.star_rounded,
                      size: 14,
                      color: i < stars ? sun : const Color(0xFFB4C0D6),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedScale(
            scale: selected ? 1.12 : 1,
            duration: FlowMotion.of(context, FlowMotion.emphasized),
            curve: FlowMotion.settle,
            child: Container(
              key: anchor,
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: selected
                      ? const [FlowColors.amber, FlowColors.salmon]
                      : unlocked
                      ? const [FlowColors.ice, FlowColors.blue]
                      : const [Color(0xFF7D879B), Color(0xFF4B5468)],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: selected ? 1 : .85),
                  width: selected ? 3 : 2,
                ),
                boxShadow: [
                  BoxShadow(
                    color: (selected ? FlowColors.amber : Colors.black)
                        .withValues(alpha: selected ? .55 : .45),
                    blurRadius: selected ? 18 : 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  enableFeedback: false,
                  onTap: () {
                    FlowHaptics.select();
                    onTap();
                  },
                  customBorder: const CircleBorder(),
                  child: Center(
                    child: unlocked
                        ? Text(
                            '${stage.number}',
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w900,
                              color: selected
                                  ? const Color(0xFF2A1220)
                                  : FlowColors.abyss,
                            ),
                          )
                        : const Icon(
                            Icons.lock_rounded,
                            size: 21,
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class StoryCombatLane extends StatefulWidget {
  final StoryCombatState state;
  final List<StoryAttackEvent> attackEvents;
  final ValueChanged<String> onAttackFinished;
  final bool paused;
  final bool preparing;
  final VoidCallback? onPreparationFinished;
  const StoryCombatLane({
    super.key,
    required this.state,
    required this.attackEvents,
    required this.onAttackFinished,
    this.paused = false,
    this.preparing = false,
    this.onPreparationFinished,
  });

  @override
  State<StoryCombatLane> createState() => _StoryCombatLaneState();
}

class _StoryCombatLaneState extends State<StoryCombatLane>
    with TickerProviderStateMixin {
  late final AnimationController _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 960),
  );
  late final AnimationController _mask =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1200),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed) _finishPreparation();
      });
  bool _maskLoaded = false;
  bool _maskAvailable = false;
  bool _preparationReported = false;
  late final AnimationController _shot = AnimationController(
    vsync: this,
    duration: StoryHeroSprites.attackDuration,
  )..addStatusListener(_shotStatusChanged);
  StoryAttackEvent? _activeEvent;
  bool _resumeShotAfterPause = false;

  @override
  void initState() {
    super.initState();
    if (StorySprite.isCached(StoryHeroSprites.asset) &&
        StorySprite.isCached(StoryZombieSprites.asset)) {
      _maskLoaded = _maskAvailable = true;
    } else {
      _loadMask();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncAnimations());
  }

  Future<void> _loadMask() async {
    try {
      await Future.wait([
        StorySprite.precacheAsset(StoryHeroSprites.asset),
        StorySprite.precacheAsset(StoryZombieSprites.asset),
      ]);
      _maskAvailable = true;
    } catch (_) {
      // Keep the existing combat pose when the optional introduction cannot load.
    }
    if (!mounted) return;
    setState(() => _maskLoaded = true);
    _syncAnimations();
  }

  void _finishPreparation() {
    if (!mounted ||
        widget.paused ||
        !widget.preparing ||
        _preparationReported) {
      return;
    }
    _preparationReported = true;
    widget.onPreparationFinished?.call();
  }

  void _syncAnimations() {
    if (!mounted) return;
    if (widget.paused ||
        MediaQuery.disableAnimationsOf(context) ||
        _activeEvent != null) {
      _idle.stop(canceled: false);
    } else if (!_idle.isAnimating) {
      _idle.repeat();
    }
    if (widget.paused || widget.preparing) {
      if (_shot.isAnimating) {
        _resumeShotAfterPause = true;
        _shot.stop(canceled: false);
      }
    }
    if (widget.paused) {
      _mask.stop(canceled: false);
      return;
    }
    if (widget.preparing) {
      if (!_maskLoaded) return;
      if (!_maskAvailable ||
          MediaQuery.disableAnimationsOf(context) ||
          _mask.isCompleted) {
        _finishPreparation();
      } else if (!_mask.isAnimating) {
        _mask.forward();
      }
      return;
    }
    if (_resumeShotAfterPause) {
      _resumeShotAfterPause = false;
      _shot.forward();
    }
    _startQueuedAttack();
  }

  void _shotStatusChanged(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    final event = _activeEvent;
    if (event == null || !mounted) return;
    setState(() => _activeEvent = null);
    widget.onAttackFinished(event.attemptId);
    if (!widget.paused && !MediaQuery.disableAnimationsOf(context)) {
      _idle.repeat();
    }
  }

  void _startQueuedAttack() {
    if (!mounted || widget.paused || widget.preparing || _activeEvent != null) {
      return;
    }
    if (widget.attackEvents.isEmpty) return;
    setState(() => _activeEvent = widget.attackEvents.first);
    _idle.stop(canceled: false);
    _shot
      ..duration = MediaQuery.disableAnimationsOf(context)
          ? const Duration(milliseconds: 150)
          : StoryHeroSprites.attackDuration
      ..forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant StoryCombatLane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.preparing && widget.preparing) {
      _preparationReported = false;
      _mask.value = 0;
    }
    // Preparation can notify the controller: do so after this build, not inside it.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncAnimations());
  }

  @override
  void dispose() {
    _idle.dispose();
    _shot.dispose();
    _mask.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final geometry = StoryCombatGeometry(
        Size(constraints.maxWidth, constraints.maxHeight),
      );
      final width = geometry.width;
      final ground = geometry.ground;
      final heroHeight = geometry.heroHeight;
      final heroWidth = heroHeight;
      final zombieHeight = geometry.zombieHeight;
      final zombieWidth = zombieHeight;
      final heroLeft = width * .035;
      final minZombieLeft = heroLeft + heroWidth * .8;
      final maxZombieLeft = math.max(minZombieLeft, width - zombieWidth - 6);
      final reducedMotion = MediaQuery.disableAnimationsOf(context);
      final event = widget.preparing ? null : _activeEvent;

      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: TickerMode(
          enabled: !widget.paused,
          child: AnimatedBuilder(
            animation: Listenable.merge([_shot, _mask, _idle]),
            builder: (context, _) {
              final frame = event == null || reducedMotion
                  ? 0
                  : StoryHeroSprites.effectFrame(_shot.value);
              final heroFrame = reducedMotion
                  ? 0
                  : event != null
                  ? StoryHeroSprites.attackFrame(_shot.value)
                  : StoryHeroSprites.idleFrame(_idle.value);
              double zombiePosition(double progress, int id) {
                final laneTrackOffset =
                    (maxZombieLeft - minZombieLeft) *
                    StoryZombieSprites.laneForId(id) *
                    .045;
                final laneStart = maxZombieLeft - laneTrackOffset;
                return laneStart - (laneStart - minZombieLeft) * progress;
              }

              int zombieFrame(int id, double progress) =>
                  StoryZombieSprites.frameForProgress(
                    variant: id % StoryZombieSprites.rows,
                    id: id,
                    progress: progress,
                    trackWidth: maxZombieLeft - minZombieLeft,
                    bodyHeight: zombieHeight,
                  );
              final visibleZombies = [...widget.state.zombies]
                ..sort((a, b) {
                  final depth = StoryZombieSprites.laneForId(
                    a.id,
                  ).compareTo(StoryZombieSprites.laneForId(b.id));
                  return depth != 0 ? depth : a.progress.compareTo(b.progress);
                });
              double zombieGround(int id) => StoryZombieSprites.bottomForId(
                id: id,
                ground: ground,
                bodyHeight: zombieHeight,
              );
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      'assets/story/world1-combat-arena-v2.png',
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                    ),
                  ),
                  for (final zombie in visibleZombies)
                    Positioned(
                      left:
                          zombiePosition(zombie.progress, zombie.id) +
                          zombieWidth * .2,
                      bottom: zombieGround(zombie.id) - 1,
                      child: _CombatGroundShadow(
                        width: zombieWidth * .6,
                        color: const Color(0x664e341b),
                      ),
                    ),
                  for (final zombie in visibleZombies)
                    Positioned(
                      left: zombiePosition(zombie.progress, zombie.id),
                      bottom: zombieGround(zombie.id),
                      child: Opacity(
                        opacity: zombie.hitLocked ? .7 : 1,
                        child: StorySprite(
                          asset: StoryZombieSprites.asset,
                          columns: StoryZombieSprites.columns,
                          rows: StoryZombieSprites.rows,
                          frame: zombieFrame(zombie.id, zombie.progress),
                          size: zombieHeight,
                        ),
                      ),
                    ),
                  if (event != null &&
                      !reducedMotion &&
                      frame >= 0 &&
                      frame < 2)
                    Positioned(
                      left:
                          zombiePosition(
                            event.targetProgress,
                            event.targetZombieId,
                          ) +
                          zombieWidth * .2,
                      bottom: zombieGround(event.targetZombieId) - 1,
                      child: _CombatGroundShadow(
                        width: zombieWidth * .6,
                        color: const Color(0x664e341b),
                      ),
                    ),
                  if (event != null &&
                      !reducedMotion &&
                      frame >= 0 &&
                      frame < 2)
                    Positioned(
                      left: zombiePosition(
                        event.targetProgress,
                        event.targetZombieId,
                      ),
                      bottom: zombieGround(event.targetZombieId),
                      child: Opacity(
                        opacity: 1,
                        child: StorySprite(
                          asset: StoryZombieSprites.asset,
                          columns: StoryZombieSprites.columns,
                          rows: StoryZombieSprites.rows,
                          frame: zombieFrame(
                            event.targetZombieId,
                            event.targetProgress,
                          ),
                          size: zombieHeight,
                        ),
                      ),
                    ),
                  if (event != null &&
                      !reducedMotion &&
                      (frame == 2 || frame == 3))
                    Positioned(
                      left: zombiePosition(
                        event.targetProgress,
                        event.targetZombieId,
                      ),
                      bottom:
                          zombieGround(event.targetZombieId) +
                          zombieHeight * .22,
                      child: Icon(
                        Icons.auto_awesome_rounded,
                        key: const ValueKey('story-impact'),
                        color: sun,
                        size: zombieHeight * (frame == 2 ? .5 : .34),
                      ),
                    ),
                  if (event != null && reducedMotion && _shot.value < .25)
                    Positioned(
                      left: zombiePosition(
                        event.targetProgress,
                        event.targetZombieId,
                      ),
                      bottom: zombieGround(event.targetZombieId),
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: Colors.white,
                        size: zombieHeight * .35,
                      ),
                    ),
                  Positioned(
                    left: heroLeft + heroWidth * .22,
                    bottom: ground - 1,
                    child: _CombatGroundShadow(
                      width: heroWidth * .56,
                      height: 6,
                      color: const Color(0x664e341b),
                    ),
                  ),
                  Positioned(
                    left: heroLeft,
                    bottom: ground,
                    child: StorySprite(
                      asset: StoryHeroSprites.asset,
                      columns: 8,
                      rows: 3,
                      frame: heroFrame,
                      size: heroHeight,
                    ),
                  ),
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Image.asset(
                        'assets/story/world1-combat-foreground-v1.png',
                        fit: BoxFit.fill,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      );
    },
  );
}

class StoryResultScreen extends ConsumerWidget {
  final StudySession session;
  const StoryResultScreen({super.key, required this.session});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(studyProvider);
    final stage = StoryWorldCatalog.world1.stages.firstWhere(
      (s) => s.id == session.storyStageId,
    );
    final stars = storyStarsForSession(session, stage);
    final best = c.storyProgress[stage.id]?.bestStars ?? stars;
    final cleared = session.storyCombat?.cleared ?? false;
    final fastCorrect = session.attempts
        .where(
          (a) =>
              a.correct &&
              a.elapsedMs != null &&
              a.elapsedMs! <= stage.responseTargetMs,
        )
        .length;
    final mistakes = session.attempts.where((a) => !a.correct).toList();
    return Theme(
      data: navigationTheme(accent: sun),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('Resultado de etapa'),
            foregroundColor: nightText,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ListView(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  children: [
                    FlowReveal(
                      child: FlowSurface(
                        level: FlowLevel.hero,
                        glow: cleared ? FlowColors.amber : FlowColors.violet,
                        tint: Color.lerp(
                          FlowColors.deep,
                          cleared ? FlowColors.amber : FlowColors.plum,
                          cleared ? .1 : .3,
                        ),
                        padding: const EdgeInsets.fromLTRB(
                          FlowSpace.xl,
                          FlowSpace.lg,
                          FlowSpace.xl,
                          FlowSpace.xl,
                        ),
                        child: Column(
                          children: [
                            SizedBox(
                              height: 118,
                              child: Stack(
                                alignment: Alignment.bottomCenter,
                                children: [
                                  // A patch of warm light for her to stand on.
                                  Container(
                                    width: 150,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(80),
                                      gradient: RadialGradient(
                                        colors: [
                                          FlowColors.amber.withValues(
                                            alpha: cleared ? .3 : .14,
                                          ),
                                          FlowColors.amber.withValues(alpha: 0),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 4,
                                    child: StorySprite(
                                      asset: StoryHeroSprites.asset,
                                      columns: 8,
                                      rows: 3,
                                      frame: 0,
                                      size: 104,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: FlowSpace.md),
                            FlowEyebrow(
                              'Etapa ${stage.number}',
                              color: FlowColors.peach,
                            ),
                            const SizedBox(height: FlowSpace.xs),
                            Text(
                              stage.title,
                              textAlign: TextAlign.center,
                              style: FlowType.headline.copyWith(fontSize: 26),
                            ),
                            const SizedBox(height: FlowSpace.xs),
                            Text(
                              cleared
                                  ? 'Oleada eliminada'
                                  : 'La oleada te superó; vuelve a intentarlo',
                              textAlign: TextAlign.center,
                              style: FlowType.body,
                            ),
                            const SizedBox(height: FlowSpace.xl),
                            _StarReveal(stars: stars),
                            const SizedBox(height: FlowSpace.md),
                            Text(
                              stars == 0 && cleared
                                  ? 'Oleada superada; falta precisión para avanzar'
                                  : stars > 0
                                  ? 'Mejor marca: $best ${best == 1 ? 'estrella' : 'estrellas'}'
                                  : 'Sin estrellas esta vez',
                              textAlign: TextAlign.center,
                              style: FlowType.title.copyWith(fontSize: 15),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: FlowSpace.md),
                    FlowReveal(
                      index: 1,
                      child: Panel(
                        child: FlowStatGrid(
                          children: [
                            FlowFigure(
                              value:
                                  '${session.correct}/${session.attempts.length}',
                              label: 'aciertos',
                              size: 28,
                            ),
                            FlowFigure(
                              value:
                                  '${session.attempts.isEmpty ? 0 : (session.correct * 100 / session.attempts.length).round()}%',
                              label: 'precisión',
                              size: 28,
                            ),
                            FlowFigure(
                              value: flowNumber(session.sessionScore),
                              label: 'score',
                              size: 28,
                              color: FlowColors.amber,
                            ),
                            FlowFigure(
                              value: '$fastCorrect/${session.correct}',
                              label: 'dentro de meta',
                              size: 28,
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (mistakes.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.lg),
                      const Text(
                        'Repasa antes de volver',
                        style: FlowType.title,
                      ),
                      const SizedBox(height: 8),
                      for (final attempt in mistakes)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Panel(
                            padding: const EdgeInsets.all(AppSpace.lg),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  attempt.question.prompt,
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 5),
                                Text('Respuesta: ${attempt.question.answer}'),
                                if (attempt.question.sources.isNotEmpty)
                                  Text(attempt.question.sources.join(' · ')),
                              ],
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () async {
                        final ok = await c.tryStartStoryStage(stage);
                        if (ok && context.mounted) {
                          await Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => const PracticeScreen(),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.replay_rounded),
                      label: const Text('Reintentar etapa'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Volver al mapa'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Three stars that pop in one after another; earned ones are gold and lit.
class _StarReveal extends StatefulWidget {
  const _StarReveal({required this.stars});
  final int stars;

  @override
  State<_StarReveal> createState() => _StarRevealState();
}

class _StarRevealState extends State<_StarReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (FlowMotion.reduced(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating && _c.value == 0) {
      _c.forward();
      if (widget.stars > 0) {
        Future.delayed(const Duration(milliseconds: 380), FlowHaptics.success);
      }
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${widget.stars} de 3 estrellas',
    excludeSemantics: true,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < 3; i++)
          AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final t = FlowMotion.settle.transform(
                Interval(i * .2, .5 + i * .2).transform(_c.value),
              );
              final earned = i < widget.stars;
              // The middle star sits a little higher and larger.
              final big = i == 1;
              return Transform.translate(
                offset: Offset(0, big ? -8 : 0),
                child: Transform.scale(
                  scale: (.4 + .6 * t).clamp(0.0, 1.3),
                  child: Opacity(
                    opacity: t.clamp(0.0, 1.0),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: _Star(earned: earned, size: big ? 58 : 46),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    ),
  );
}

class _Star extends StatelessWidget {
  const _Star({required this.earned, required this.size});
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (!earned) {
      // An empty slot: a faint fill with a visible outline.
      return Stack(
        alignment: Alignment.center,
        children: [
          Icon(
            Icons.star_rounded,
            size: size,
            color: Colors.white.withValues(alpha: .07),
          ),
          Icon(
            Icons.star_border_rounded,
            size: size,
            color: FlowColors.ice.withValues(alpha: .3),
          ),
        ],
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: FlowColors.amber.withValues(alpha: .35),
            blurRadius: size * .5,
            spreadRadius: -size * .18,
          ),
        ],
      ),
      child: ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFE89A), FlowColors.amber, FlowColors.peach],
        ).createShader(rect),
        child: Icon(Icons.star_rounded, size: size),
      ),
    );
  }
}
