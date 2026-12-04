import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Elementary Flow design system: tokens, materials, motion and the shared
/// building blocks every screen composes. See VISUAL_OVERHAUL.md §3.

// ───────────────────────────── Color ─────────────────────────────

abstract final class FlowColors {
  // Identity (from the logo).
  static const abyss = Color(0xFF040A19);
  static const deep = Color(0xFF0A1834);
  static const navy = Color(0xFF10285A);
  static const raised = Color(0xFF13264A);
  static const blue = Color(0xFF3E8BFF);
  static const blueBright = Color(0xFF6AA6FF);
  static const ice = Color(0xFFAFCFFF);
  static const white = Color(0xFFF4F7FD);
  static const mist = Color(0xFFB4C0D6);
  static const slate = Color(0xFF74829E);
  static const line = Color(0xFF1F3260);
  static const lineStrong = Color(0xFF34497A);

  // Second identity hue: the lilac that bridges the logo's blue and salmon.
  // It breaks the monochrome: light pools, surface depth, eyebrows, and the
  // accent of reference sections (Laboratory, Explore).
  static const lilac = Color(0xFFB9A4FF);
  static const violet = Color(0xFF7C5CFF);
  static const plum = Color(0xFF1C1442);

  // Warm complements: achievements, Story and the ribbon.
  static const salmon = Color(0xFFFF9C86);
  static const peach = Color(0xFFFFC6A6);
  static const amber = Color(0xFFFFD35A);

  // Functional — never used as identity.
  static const success = Color(0xFF34D399);
  static const danger = Color(0xFFFF4D5E);
  static const timeGreen = Color(0xFF34D399);
  static const timeYellow = Color(0xFFFFD84D);
  static const timeOrange = Color(0xFFFF9A3D);
  static const timeRed = Color(0xFFFF4D5E);

  /// Brand hue family for sibling items (subjects, folders, areas), so a
  /// list reads as a family instead of identical blue rows.
  static const family = [blueBright, lilac, peach, amber, salmon, ice];
  static Color familyAt(int i) => family[i % family.length];

  /// The logo ribbon, left to right.
  static const ribbon = [blueBright, lilac, salmon, amber];

  /// Remaining-time scale: 1 = plenty (green), 0 = none (red).
  static Color time(double remainingFraction) {
    const stops = [timeRed, timeOrange, timeYellow, timeGreen];
    final p = remainingFraction.clamp(0.0, 1.0) * (stops.length - 1);
    final i = p.floor().clamp(0, stops.length - 2);
    return Color.lerp(stops[i], stops[i + 1], p - i)!;
  }
}

// ───────────────────────────── Space & shape ─────────────────────────────

abstract final class FlowSpace {
  static const xxs = 2.0;
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
  static const xxxl = 48.0;
}

abstract final class FlowRadius {
  static const chip = 10.0;
  static const control = 16.0;
  static const surface = 24.0;
  static const hero = 32.0;
}

// ───────────────────────────── Type ─────────────────────────────

abstract final class FlowType {
  static const display = TextStyle(
    fontFamily: 'Elemental',
    fontSize: 44,
    height: 1,
    fontWeight: FontWeight.w900,
    letterSpacing: -1.1,
    color: FlowColors.white,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const headline = TextStyle(
    fontFamily: 'Elemental',
    fontSize: 28,
    height: 1.1,
    fontWeight: FontWeight.w800,
    letterSpacing: -.45,
    color: FlowColors.white,
  );
  static const title = TextStyle(
    fontFamily: 'Elemental',
    fontSize: 19,
    height: 1.22,
    fontWeight: FontWeight.w700,
    letterSpacing: -.15,
    color: FlowColors.white,
  );
  static const body = TextStyle(
    fontFamily: 'Elemental',
    fontSize: 14,
    height: 1.4,
    color: FlowColors.mist,
  );
  static const caption = TextStyle(
    fontFamily: 'Elemental',
    fontSize: 12,
    height: 1.35,
    color: FlowColors.slate,
  );
  static const eyebrow = TextStyle(
    fontFamily: 'Elemental',
    fontSize: 11,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.6,
    color: FlowColors.lilac,
  );
  static const figure = TextStyle(
    fontFamily: 'Elemental',
    fontWeight: FontWeight.w800,
    letterSpacing: -.6,
    height: 1,
    color: FlowColors.white,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

/// A glyph for a medical area or subject, by keyword.
IconData flowTopicIcon(String name) {
  final n = name.toLowerCase();
  bool has(String k) => n.contains(k);
  if (has('cardio')) {
    return Icons.monitor_heart_outlined;
  }
  if (has('pediatr') || has('neonat')) {
    return Icons.child_care_rounded;
  }
  if (has('gine') || has('obst')) {
    return Icons.pregnant_woman_rounded;
  }
  if (has('psiq')) {
    return Icons.psychology_outlined;
  }
  if (has('neuro')) {
    return Icons.psychology_alt_outlined;
  }
  if (has('renal') || has('nefro') || has('hidro')) {
    return Icons.water_drop_outlined;
  }
  if (has('respir') || has('neumo') || has('pulmo')) {
    return Icons.air_rounded;
  }
  if (has('infecc')) {
    return Icons.coronavirus_outlined;
  }
  if (has('digest') || has('gastro') || has('hepat')) {
    return Icons.restaurant_rounded;
  }
  if (has('endocr') || has('diabet')) {
    return Icons.bloodtype_outlined;
  }
  if (has('hemat') || has('onco')) {
    return Icons.bloodtype_outlined;
  }
  if (has('cirug') || has('trauma')) {
    return Icons.healing_rounded;
  }
  if (has('dermat')) {
    return Icons.face_retouching_natural_outlined;
  }
  if (has('salud') || has('públic') || has('public')) {
    return Icons.public_rounded;
  }
  if (has('especialidad') || has('oftalm')) {
    return Icons.visibility_outlined;
  }
  if (has('interna')) {
    return Icons.monitor_heart_outlined;
  }
  return Icons.auto_stories_outlined;
}

/// Whole numbers with the Spanish thousands separator: 5300 → 5.300.
String flowNumber(num n) => n.round().toString().replaceAllMapped(
  RegExp(r'\B(?=(\d{3})+(?!\d))'),
  (_) => '.',
);

// ───────────────────────────── Motion ─────────────────────────────

abstract final class FlowMotion {
  static const quick = Duration(milliseconds: 120);
  static const standard = Duration(milliseconds: 220);
  static const emphasized = Duration(milliseconds: 360);
  static const slow = Duration(milliseconds: 600);

  /// Long, soft deceleration for things arriving.
  static const enter = Cubic(.2, 0, 0, 1);

  /// Accelerating exit.
  static const exit = Cubic(.3, 0, .8, .15);

  /// Slight overshoot for releases and confirmations.
  static const settle = Cubic(.34, 1.36, .64, 1);

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  static Duration of(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
}

/// Touch feedback: a haptic plus, where it adds meaning, a soft sound.
abstract final class FlowHaptics {
  /// Haptic only: drag detents and taps whose result makes its own sound.
  static void tick() => HapticFeedback.selectionClick();
  static void select([FlowSound sound = FlowSound.tap]) {
    tick();
    FlowSounds.play(sound);
  }

  static void success({bool sound = true}) {
    HapticFeedback.lightImpact();
    if (sound) FlowSounds.play(FlowSound.correct);
  }

  static void error({bool sound = true}) {
    HapticFeedback.mediumImpact();
    if (sound) FlowSounds.play(FlowSound.wrong);
  }

  static void milestone() => HapticFeedback.heavyImpact();
}

enum FlowSound { tap, select, correct, wrong, shimmer }

/// Short interface sounds (tool/make_ui_sounds.py), played by a SoundPool in
/// MainActivity, which stays quiet in silent and vibrate mode.
abstract final class FlowSounds {
  /// The "Sonidos de la interfaz" setting; main.dart loads it.
  static bool enabled = true;
  static const _channel = MethodChannel('elementary/ui_sound');
  static FlowSound? _last;
  static DateTime _lastAt = DateTime(0);

  static void play(FlowSound sound) {
    if (!enabled) return;
    final now = DateTime.now();
    // One gesture can fire twice (a tile inside a tile); play it once.
    if (sound == _last && now.difference(_lastAt).inMilliseconds < 60) return;
    _last = sound;
    _lastAt = now;
    // No channel off Android or in tests: sounds are decoration, never errors.
    _channel
        .invokeMethod<void>('play', {'name': sound.name})
        .catchError((Object _) {});
  }
}

// ───────────────────────────── Material ─────────────────────────────

enum FlowLevel { sunken, raised, hero }

/// A lit surface. Light comes from the top-left: the body gets a vertical
/// gradient, the rim a specular stroke fading downward and the shadow a blue
/// ambient tint. Pass [onTap] to make it pressable (spring scale + haptic).
class FlowSurface extends StatefulWidget {
  const FlowSurface({
    super.key,
    required this.child,
    this.level = FlowLevel.raised,
    this.radius,
    this.padding = const EdgeInsets.all(FlowSpace.lg),
    this.tint,
    this.glow,
    this.onTap,
    this.semanticLabel,
    this.clip = false,
  });

  final Widget child;
  final FlowLevel level;
  final double? radius;
  final EdgeInsetsGeometry padding;

  /// Optional hue mixed into the body (e.g. warm for Story).
  final Color? tint;

  /// Optional light pool painted from the top-left corner.
  final Color? glow;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final bool clip;

  @override
  State<FlowSurface> createState() => _FlowSurfaceState();
}

class _FlowSurfaceState extends State<FlowSurface>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;

  /// A band of light that crosses a tappable card once when pressed; it is
  /// idle (no ticker) the rest of the time.
  late final AnimationController _sheen = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  );

  @override
  void dispose() {
    _sheen.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r =
        widget.radius ??
        switch (widget.level) {
          FlowLevel.sunken => FlowRadius.control,
          FlowLevel.raised => FlowRadius.surface,
          FlowLevel.hero => FlowRadius.hero,
        };
    final radius = BorderRadius.circular(r);
    final (top, bottom) = switch (widget.level) {
      FlowLevel.sunken => (const Color(0xFF07132A), const Color(0xFF0A1733)),
      FlowLevel.raised => (FlowColors.raised, const Color(0xFF0E1434)),
      FlowLevel.hero => (const Color(0xFF213C82), const Color(0xFF1B1550)),
    };
    final tint = widget.tint;
    Color mix(Color c) => tint == null ? c : Color.lerp(c, tint, .22)!;
    final decoration = BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [mix(top), mix(bottom)],
      ),
      boxShadow: widget.level == FlowLevel.sunken
          ? null
          : [
              BoxShadow(
                color: const Color(0xFF01040D).withValues(alpha: .38),
                blurRadius: widget.level == FlowLevel.hero ? 40 : 26,
                offset: Offset(0, widget.level == FlowLevel.hero ? 14 : 8),
                spreadRadius: -12,
              ),
              if (widget.level == FlowLevel.hero)
                BoxShadow(
                  color: (widget.glow ?? FlowColors.blue).withValues(
                    alpha: .18,
                  ),
                  blurRadius: 48,
                  spreadRadius: -12,
                ),
            ],
    );
    Widget body = CustomPaint(
      foregroundPainter: _RimPainter(r, widget.level),
      child: Padding(padding: widget.padding, child: widget.child),
    );
    if (widget.glow != null) {
      body = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: RadialGradient(
            center: const Alignment(-.85, -1.1),
            radius: 1.3,
            colors: [
              widget.glow!.withValues(alpha: .26),
              widget.glow!.withValues(alpha: 0),
            ],
          ),
        ),
        child: body,
      );
    }
    body = DecoratedBox(decoration: decoration, child: body);
    if (widget.clip) body = ClipRRect(borderRadius: radius, child: body);
    if (widget.onTap == null) {
      return Semantics(label: widget.semanticLabel, child: body);
    }
    final reduced = FlowMotion.reduced(context);
    if (widget.level != FlowLevel.sunken) {
      body = CustomPaint(
        foregroundPainter: _SheenPainter(_sheen, r),
        child: body,
      );
    }
    return AnimatedScale(
      scale: _pressed && !reduced ? .975 : 1,
      duration: reduced
          ? Duration.zero
          : (_pressed ? FlowMotion.quick : FlowMotion.emphasized),
      curve: _pressed ? Curves.easeOutCubic : FlowMotion.settle,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          enableFeedback: false,
          onTap: () {
            FlowHaptics.select();
            widget.onTap!();
          },
          onHighlightChanged: (v) {
            setState(() => _pressed = v);
            if (v && !reduced) _sheen.forward(from: 0);
          },
          borderRadius: radius,
          splashFactory: NoSplash.splashFactory,
          highlightColor: Colors.white.withValues(alpha: .035),
          // The visible text already names the target; only mark the role.
          child: Semantics(button: true, child: body),
        ),
      ),
    );
  }
}

class _SheenPainter extends CustomPainter {
  _SheenPainter(this.progress, this.radius) : super(repaint: progress);
  final Animation<double> progress;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final t = Curves.easeInOutCubic.transform(progress.value);
    if (t <= 0 || t >= 1) return;
    final rect = Offset.zero & size;
    // Travels from beyond the top-left to beyond the bottom-right, brightest
    // midway, like light glancing off a tilted pane.
    final x = -size.width * .6 + (size.width * 2.2) * t;
    final strength = math.sin(t * math.pi) * .11;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader =
            LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white.withValues(alpha: 0),
                const Color(0xFFDCE8FF).withValues(alpha: strength),
                Colors.white.withValues(alpha: 0),
              ],
              stops: const [0, .5, 1],
            ).createShader(
              Rect.fromLTWH(
                x - size.width * .35,
                0,
                size.width * .7,
                size.height,
              ),
            ),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SheenPainter old) => old.radius != radius;
}

class _RimPainter extends CustomPainter {
  const _RimPainter(this.radius, this.level);
  final double radius;
  final FlowLevel level;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(
      rect.deflate(.5),
      Radius.circular(radius),
    );
    final (hi, lo) = switch (level) {
      FlowLevel.sunken => (const Color(0x14000000), const Color(0x22AFCFFF)),
      FlowLevel.raised => (const Color(0x40AFCFFF), const Color(0x0DAFCFFF)),
      FlowLevel.hero => (const Color(0x8C9CC4FF), const Color(0x1A3E8BFF)),
    };
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [hi, lo],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_RimPainter old) =>
      old.radius != radius || old.level != level;
}

/// Static ambient lighting behind every screen. Painted once and cached.
class FlowBackdrop extends StatelessWidget {
  const FlowBackdrop({super.key, this.child, this.warm = false});
  final Widget? child;

  /// Story and achievement screens lean warm.
  final bool warm;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      RepaintBoundary(
        child: CustomPaint(
          painter: _BackdropPainter(warm, _backdropProgram()),
          isComplex: true,
        ),
      ),
      ?child,
    ],
  );
}

/// The lighting shader, loaded once; null until ready or if the platform
/// cannot compile it, in which case the gradient painter below stands in.
final _backdropShader = ValueNotifier<ui.FragmentProgram?>(null);
bool _backdropRequested = false;

ValueNotifier<ui.FragmentProgram?> _backdropProgram() {
  if (!_backdropRequested) {
    _backdropRequested = true;
    ui.FragmentProgram.fromAsset('shaders/backdrop.frag').then(
      (program) => _backdropShader.value = program,
      onError: (Object _) {}, // keep the gradient fallback
    );
  }
  return _backdropShader;
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.warm, this.program) : super(repaint: program);
  final bool warm;
  final ValueNotifier<ui.FragmentProgram?> program;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final shader = program.value?.fragmentShader();
    if (shader != null) {
      shader
        ..setFloat(0, size.width)
        ..setFloat(1, size.height)
        ..setFloat(2, warm ? 1 : 0);
      canvas.drawRect(rect, Paint()..shader = shader);
      return;
    }
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF071330), FlowColors.abyss, Color(0xFF0A0718)],
          stops: [0, .45, 1],
        ).createShader(rect),
    );
    void pool(Offset c, double r, Color color) => canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    final w = size.width, h = size.height;
    pool(
      Offset(w * .1, -h * .02),
      math.max(w, 320) * .85,
      FlowColors.blue.withValues(alpha: .16),
    );
    pool(
      Offset(-w * .1, h * .78),
      math.max(w, 320) * .8,
      FlowColors.violet.withValues(alpha: warm ? .06 : .13),
    );
    pool(
      Offset(w * 1.05, h * .52),
      math.max(w, 320) * .7,
      (warm ? FlowColors.salmon : FlowColors.salmon).withValues(
        alpha: warm ? .14 : .055,
      ),
    );
    if (warm) {
      pool(
        Offset(w * .2, h * 1.02),
        math.max(w, 320) * .7,
        FlowColors.amber.withValues(alpha: .07),
      );
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter old) => old.warm != warm;
}

/// Staggered arrival: fades and rises once, then is free of tickers.
class FlowReveal extends StatefulWidget {
  const FlowReveal({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 14,
  });
  final Widget child;
  final int index;
  final double offset;

  @override
  State<FlowReveal> createState() => _FlowRevealState();
}

class _FlowRevealState extends State<FlowReveal>
    with SingleTickerProviderStateMixin {
  static const _step = 60;
  static const _travel = 520;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.index * _step + _travel),
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(
      widget.index * _step / (widget.index * _step + _travel),
      1,
      curve: FlowMotion.enter,
    ),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (FlowMotion.reduced(context)) {
      _c.value = 1;
    } else if (_c.status == AnimationStatus.dismissed) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    child: widget.child,
    // Same widget shape at every value: swapping to the bare child at the end
    // would remount it and restart any animation inside (count-ups, stars).
    builder: (context, child) => Opacity(
      opacity: _t.value,
      child: Transform.translate(
        offset: Offset(0, (1 - _t.value) * widget.offset),
        child: child,
      ),
    ),
  );
}

// ───────────────────────────── Atoms ─────────────────────────────

class FlowEyebrow extends StatelessWidget {
  const FlowEyebrow(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    style: color == null
        ? FlowType.eyebrow
        : FlowType.eyebrow.copyWith(color: color),
  );
}

/// «Elementary» heavy + «flow» light and tracked, as in the logo.
class FlowWordmark extends StatelessWidget {
  const FlowWordmark({super.key, this.size = 26});
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Elementary Flow',
    excludeSemantics: true,
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: 'Elementary',
            style: TextStyle(
              fontFamily: 'Elemental',
              fontSize: size,
              fontWeight: FontWeight.w900,
              letterSpacing: -size * .012,
              color: FlowColors.white,
            ),
          ),
          TextSpan(
            text: ' flow',
            style: TextStyle(
              fontFamily: 'Elemental',
              fontSize: size * .64,
              fontWeight: FontWeight.w500,
              letterSpacing: size * .06,
              foreground: Paint()
                ..shader = LinearGradient(
                  colors: const [FlowColors.ice, FlowColors.lilac],
                ).createShader(Rect.fromLTWH(size * 4.6, 0, size * 3, size)),
            ),
          ),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.fade,
      softWrap: false,
    ),
  );
}

/// A large figure with its caption: the protagonist number of a screen.
class FlowFigure extends StatelessWidget {
  const FlowFigure({
    super.key,
    required this.value,
    required this.label,
    this.size = 40,
    this.color = FlowColors.white,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });
  final String value, label;
  final double size;
  final Color color;
  final CrossAxisAlignment crossAxisAlignment;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: crossAxisAlignment,
    children: [
      _countUp(context, FlowType.figure.copyWith(fontSize: size, color: color)),
      const SizedBox(height: FlowSpace.xs),
      Text(label, style: FlowType.caption.copyWith(color: FlowColors.mist)),
    ],
  );
}

extension on FlowFigure {
  /// Whole numbers count up when they appear and when they change.
  Widget _countUp(BuildContext context, TextStyle style) {
    final n = int.tryParse(value.replaceAll('.', ''));
    if (n == null || n == 0) return Text(value, style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: n.toDouble()),
      duration: FlowMotion.of(context, FlowMotion.slow * 2),
      curve: FlowMotion.enter,
      builder: (context, v, _) => Text(flowNumber(v), style: style),
    );
  }
}

/// Figures that belong together: one aligned row while they fit, a wrap
/// when the width or text scale says otherwise.
class FlowFigureGroup extends StatelessWidget {
  const FlowFigureGroup({
    super.key,
    required this.children,
    this.minWidth = 96,
  });
  final List<Widget> children;
  final double minWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      final fits = constraints.maxWidth >= children.length * minWidth * scale;
      if (!fits) {
        return Wrap(
          spacing: FlowSpace.xl,
          runSpacing: FlowSpace.md,
          children: children,
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, child) in children.indexed) ...[
            if (i > 0) const SizedBox(width: FlowSpace.md),
            Expanded(child: child),
          ],
        ],
      );
    },
  );
}

/// Figures in an even grid: columns follow the width, every cell the same
/// size, so a lone figure never dangles at a different width.
class FlowStatGrid extends StatelessWidget {
  const FlowStatGrid({super.key, required this.children, this.cell = 112});
  final List<Widget> children;
  final double cell;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      const gap = FlowSpace.lg;
      final columns = ((constraints.maxWidth + gap) / (cell * scale + gap))
          .floor()
          .clamp(1, children.length);
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: FlowSpace.xl,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

/// Linear meter filled with the logo ribbon. Animates between values.
class FlowMeter extends StatelessWidget {
  const FlowMeter({
    super.key,
    required this.value,
    this.height = 6,
    this.colors = FlowColors.ribbon,
    this.semanticsLabel,
  });
  final double value;
  final double height;
  final List<Color> colors;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticsLabel,
    value: '${(value.clamp(0, 1) * 100).round()} %',
    child: TweenAnimationBuilder<double>(
      tween: Tween(end: value.clamp(0.0, 1.0)),
      duration: FlowMotion.of(context, FlowMotion.slow),
      curve: FlowMotion.enter,
      builder: (context, v, _) => CustomPaint(
        size: Size(double.infinity, height),
        painter: _MeterPainter(v, colors),
      ),
    ),
  );
}

class _MeterPainter extends CustomPainter {
  const _MeterPainter(this.value, this.colors);
  final double value;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Radius.circular(size.height / 2);
    final track = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(track, r),
      Paint()..color = const Color(0xFF0C1A38),
    );
    if (value <= 0) return;
    final fill = Rect.fromLTWH(
      0,
      0,
      math.max(size.height, size.width * value),
      size.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(fill, r),
      Paint()..shader = LinearGradient(colors: colors).createShader(track),
    );
  }

  @override
  bool shouldRepaint(_MeterPainter old) => old.value != value;
}

/// Light pill used for metadata and filters.
class FlowChip extends StatelessWidget {
  const FlowChip(
    this.label, {
    super.key,
    this.icon,
    this.color = FlowColors.ice,
  });
  final String label;
  final IconData? icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .1),
      borderRadius: BorderRadius.circular(FlowRadius.chip),
      border: Border.all(color: color.withValues(alpha: .18)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

/// Results split into their functional colours (green correct, red
/// incorrect) around the accuracy figure. Draws itself in on first build.
class FlowResultRing extends StatelessWidget {
  const FlowResultRing({
    super.key,
    required this.correct,
    required this.errors,
    this.size = 132,
  });
  final int correct, errors;
  final double size;

  @override
  Widget build(BuildContext context) {
    final answers = correct + errors;
    return Semantics(
      label: 'Precisión',
      value: answers == 0
          ? 'sin respuestas'
          : '${(correct * 100 / answers).round()} %',
      child: SizedBox.square(
        dimension: size,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: FlowMotion.of(context, FlowMotion.slow * 2),
          curve: FlowMotion.enter,
          builder: (context, t, _) => CustomPaint(
            painter: _ResultRingPainter(
              correct: answers == 0 ? 0 : correct / answers * t,
              errors: answers == 0 ? 0 : errors / answers * t,
            ),
            child: Center(
              child: ExcludeSemantics(
                child: Text(
                  answers == 0
                      ? '—'
                      : '${(correct * 100 / answers * t).round()}%',
                  style: FlowType.figure.copyWith(fontSize: size * .26),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ResultRingPainter extends CustomPainter {
  const _ResultRingPainter({required this.correct, required this.errors});
  final double correct, errors;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 10.0;
    final rect = (Offset.zero & size).deflate(stroke / 2 + 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = const Color(0xFF14224A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    const start = -math.pi / 2;
    const gap = .09;
    // Mistakes stay visible but recessive: thin, translucent red.
    if (errors > 0) {
      final from = start + math.pi * 2 * correct + (correct > 0 ? gap : 0);
      final sweep = math.pi * 2 * errors - (correct > 0 ? gap * 2 : 0);
      if (sweep > 0) {
        canvas.drawArc(
          rect,
          from,
          sweep,
          false,
          Paint()
            ..color = FlowColors.danger.withValues(alpha: .42)
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke * .45
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    if (correct > 0) {
      final sweep = math.max(.001, math.pi * 2 * correct);
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = FlowColors.success.withValues(alpha: .22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke * 2.2
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = FlowColors.success
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_ResultRingPainter old) =>
      old.correct != correct || old.errors != errors;
}

/// A segmented choice: a sunken track with a lit indicator that glides to the
/// chosen option with a spring. Falls back to wrapping chips when the options
/// don't fit.
class FlowSegmented<T> extends StatelessWidget {
  const FlowSegmented({
    super.key,
    required this.options,
    required this.selected,
    required this.label,
    required this.onChanged,
    this.minSegment = 64,
  });
  final List<T> options;
  final T? selected;
  final String Function(T) label;
  final ValueChanged<T> onChanged;
  final double minSegment;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final index = selected == null ? -1 : options.indexOf(selected as T);
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
        // 4 px padding plus the 1 px border on each side.
        final segment = (constraints.maxWidth - 10) / options.length;
        if (segment < minSegment * scale) {
          return Wrap(
            spacing: FlowSpace.sm,
            runSpacing: FlowSpace.sm,
            children: [
              for (final option in options)
                ChoiceChip(
                  label: Text(label(option)),
                  selected: option == selected,
                  onSelected: (_) {
                    FlowHaptics.select(FlowSound.select);
                    onChanged(option);
                  },
                ),
            ],
          );
        }
        // 48: the Android minimum touch target per segment.
        final height = 48 * scale.clamp(1.0, 1.6);
        return Container(
          height: height + 10,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: const Color(0xFF07122A),
            borderRadius: BorderRadius.circular(FlowRadius.control),
            border: Border.all(color: FlowColors.line),
          ),
          child: Stack(
            children: [
              if (index >= 0)
                AnimatedPositioned(
                  duration: FlowMotion.of(context, FlowMotion.emphasized),
                  curve: FlowMotion.settle,
                  left: segment * index,
                  top: 0,
                  width: segment,
                  height: height,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(
                        FlowRadius.control - 4,
                      ),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color.lerp(FlowColors.raised, accent, .32)!,
                          Color.lerp(FlowColors.deep, accent, .18)!,
                        ],
                      ),
                      border: Border.all(color: accent.withValues(alpha: .5)),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: .18),
                          blurRadius: 14,
                          spreadRadius: -4,
                        ),
                      ],
                    ),
                  ),
                ),
              Row(
                children: [
                  for (final option in options)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: option == selected,
                        inMutuallyExclusiveGroup: true,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (option == selected) return;
                            FlowHaptics.select(FlowSound.select);
                            onChanged(option);
                          },
                          child: Center(
                            child: AnimatedDefaultTextStyle(
                              duration: FlowMotion.of(
                                context,
                                FlowMotion.standard,
                              ),
                              style: TextStyle(
                                fontFamily: 'Elemental',
                                fontSize: 13,
                                fontWeight: option == selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: option == selected
                                    ? FlowColors.white
                                    : FlowColors.mist,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                              child: Text(
                                label(option),
                                maxLines: 1,
                                overflow: TextOverflow.fade,
                                softWrap: false,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// One option in a single-choice list: full width, icon, title and a line of
/// description; the chosen row lights up in the accent and its indicator
/// fills with a spring.
class FlowOptionTile extends StatelessWidget {
  const FlowOptionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.selected,
    required this.onTap,
  });
  final IconData icon;
  final String title, description;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final duration = FlowMotion.of(context, FlowMotion.standard);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(FlowRadius.control),
          enableFeedback: false,
          onTap: () {
            FlowHaptics.select(FlowSound.select);
            onTap();
          },
          child: AnimatedContainer(
            duration: duration,
            curve: FlowMotion.enter,
            padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(FlowRadius.control),
              color: selected
                  ? accent.withValues(alpha: .13)
                  : const Color(0xFF081430).withValues(alpha: .6),
              border: Border.all(
                color: selected
                    ? accent.withValues(alpha: .55)
                    : FlowColors.line,
              ),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: duration,
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    color: selected
                        ? accent.withValues(alpha: .22)
                        : FlowColors.raised,
                  ),
                  child: Icon(
                    icon,
                    size: 18,
                    color: selected ? accent : FlowColors.mist,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontFamily: 'Elemental',
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: selected ? FlowColors.white : FlowColors.mist,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(description, style: FlowType.caption),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedContainer(
                  duration: duration,
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: selected ? accent : FlowColors.lineStrong,
                      width: selected ? 6 : 1.6,
                    ),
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
