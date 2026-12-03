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
    if (active != null && !active.completed) {
      c.resume();
      if (mounted) {
        await Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const PracticeScreen()));
      }
      return;
    }
    final ok = await c.tryStartStoryStage(stage);
    if (ok && mounted) {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const PracticeScreen()));
    }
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
            backgroundColor: nightCanvas,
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
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      decoration: const BoxDecoration(
                        color: nightSurface,
                        border: Border(top: BorderSide(color: nightBorder)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Etapa ${selected.number} · ${selected.title}',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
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
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '♡ 3 vidas · meta ≤${storyTimeLabel(selected.responseTargetMs)} s · ${selected.waveSize} zombies',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.labelMedium?.copyWith(color: sun),
                                  maxLines: 1,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpace.sm),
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
  final double left, top;
  final VoidCallback onTap;
  const _StageMarker({
    required this.stage,
    required this.stars,
    required this.unlocked,
    required this.selected,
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
          SizedBox(
            height: 20,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(
                3,
                (i) => Stack(
                  alignment: Alignment.center,
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 20,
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
                      size: 15.5,
                      color: i < stars ? sun : const Color(0xFFD9DEE3),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Material(
            color: selected
                ? sun
                : unlocked
                ? frenchBlue
                : Colors.blueGrey.shade500,
            shape: CircleBorder(
              side: BorderSide(color: Colors.white, width: selected ? 3 : 2),
            ),
            elevation: selected ? 8 : 3,
            child: InkWell(
              onTap: onTap,
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: 52,
                height: 52,
                child: Center(
                  child: unlocked
                      ? Text(
                          '${stage.number}',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                            color: selected ? nightCanvas : Colors.white,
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
            backgroundColor: nightCanvas,
            foregroundColor: nightText,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: ListView(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  children: [
                    Align(
                      alignment: Alignment.center,
                      child: StorySprite(
                        asset: StoryHeroSprites.asset,
                        columns: 8,
                        rows: 3,
                        frame: 0,
                        size: 100,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Etapa ${stage.number} · ${stage.title}',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      cleared
                          ? 'Oleada eliminada'
                          : 'La oleada te superó; vuelve a intentarlo',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpace.lg),
                    Panel(
                      color: nightElevated,
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(
                              3,
                              (i) => Icon(
                                Icons.star_rounded,
                                size: 38,
                                color: i < stars
                                    ? sun
                                    : nightMuted.withValues(alpha: .3),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            stars == 0 && cleared
                                ? 'Oleada superada; falta precisión para avanzar'
                                : stars > 0
                                ? 'Mejor marca: $best ${best == 1 ? 'estrella' : 'estrellas'}'
                                : 'Sin estrellas esta vez',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Panel(
                      child: Wrap(
                        alignment: WrapAlignment.spaceAround,
                        runSpacing: 16,
                        children: [
                          _StoryStat(
                            '${session.correct}/${session.attempts.length}',
                            'aciertos',
                          ),
                          _StoryStat(
                            '${session.attempts.isEmpty ? 0 : (session.correct * 100 / session.attempts.length).round()}%',
                            'precisión',
                          ),
                          _StoryStat('${session.sessionScore}', 'score'),
                          _StoryStat(
                            '$fastCorrect/${session.correct}',
                            'dentro de meta',
                          ),
                        ],
                      ),
                    ),
                    if (mistakes.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.lg),
                      Text(
                        'Repasa antes de volver',
                        style: Theme.of(context).textTheme.titleLarge,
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

class _StoryStat extends StatelessWidget {
  final String value, label;
  const _StoryStat(this.value, this.label);
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 118,
    child: Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w900,
            color: sun,
          ),
        ),
        Text(label, textAlign: TextAlign.center),
      ],
    ),
  );
}
