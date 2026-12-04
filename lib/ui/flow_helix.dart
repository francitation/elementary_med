import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'flow_design.dart';

/// Elementary Flow's signature object: a 3D double helix whose base pairs light
/// up with Practice mastery. Unlearned pairs are loose particles (as in the
/// logo); learned pairs are continuous light along the brand ribbon.
///
/// It is alive while the user is around: a slow turn, a breath along the
/// axis, a light travelling the strands and drifting dust. It answers to the
/// finger (horizontal drag spins it with inertia and quarter-turn detents, a
/// touch field pushes nodes and dust away and leaves a soft light, a tap sends
/// a pulse) and to the page (scrolling turns and tilts it and leaves it
/// behind in parallax). After a quiet spell the idle motion eases to a stop
/// to save energy; any touch or scroll wakes it again.
class FlowHelix extends StatefulWidget {
  const FlowHelix({
    super.key,
    required this.progress,
    this.pairs = 30,
    this.semanticLabel,
    this.scrollController,
  });

  /// Lit fraction, 0..1.
  final double progress;
  final int pairs;
  final String? semanticLabel;

  /// The page's scroll: scrolling turns the helix and leaves it behind.
  final ScrollController? scrollController;

  @override
  State<FlowHelix> createState() => _FlowHelixState();
}

/// Simulation state shared with the painter; repaints on [tick].
class _HelixFrame extends ChangeNotifier {
  double rotation = -.6;
  double pitch = 0;
  double time = 0;
  double energy = 1;
  double parallax = 0;
  Offset? touch;
  double touchStrength = 0;
  double reveal = 0;
  double pulse = -1;
  double lit = 0;
  void tick() => notifyListeners();
}

class _FlowHelixState extends State<FlowHelix>
    with SingleTickerProviderStateMixin {
  final _frame = _HelixFrame();
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;

  double _velocity = 4.2; // rad/s; the arrival turn
  double _pitchVelocity = 0;
  bool _dragging = false, _pressed = false, _reduced = false;
  double _sinceInput = 0;
  double _litFrom = 0, _litTo = 0, _litT = 0;
  double _pulseT = 1;
  double _lastScroll = 0;
  int _lastDetent = 0;

  static const _idleSpeed = .32; // rad/s while awake
  static const _awake = 9.0; // seconds of idle motion after the last input
  static const _fade = 3.5; // seconds to ease into stillness

  @override
  void initState() {
    super.initState();
    _litTo = widget.progress;
    widget.scrollController?.addListener(_onScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = FlowMotion.reduced(context);
    if (_reduced) {
      _ticker.stop();
      _velocity = 0;
      _litT = 1;
      _pulseT = 1;
      _frame
        ..reveal = 1
        ..lit = widget.progress
        ..energy = 0
        ..pulse = -1
        ..tick();
    } else {
      _wake();
    }
  }

  @override
  void didUpdateWidget(FlowHelix old) {
    super.didUpdateWidget(old);
    if (old.scrollController != widget.scrollController) {
      old.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
    }
    if (old.progress != widget.progress) {
      _litFrom = _frame.lit;
      _litTo = widget.progress;
      if (_reduced) {
        _frame
          ..lit = _litTo
          ..tick();
      } else {
        _litT = 0;
        if (widget.progress > old.progress) _pulseT = 0;
        _wake();
      }
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _wake() {
    if (_reduced) return;
    _sinceInput = 0;
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _last == Duration.zero
        ? 1 / 60
        : ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = elapsed;
    final f = _frame;
    f.time += dt;
    _sinceInput += dt;

    if (f.reveal < 1) f.reveal = math.min(1, f.reveal + dt / 1.5);
    if (_litT < 1) {
      _litT = math.min(1, _litT + dt / 1.2);
      f.lit =
          _litFrom + (_litTo - _litFrom) * FlowMotion.enter.transform(_litT);
    }
    if (_pulseT < 1) {
      _pulseT = math.min(1, _pulseT + dt / 1.1);
      f.pulse = _pulseT < 1 ? _pulseT : -1;
    }

    // Idle energy: full while awake, then eases out.
    final quiet = ((_sinceInput - _awake) / _fade).clamp(0.0, 1.0);
    f.energy = _pressed || _dragging
        ? 1
        : 1 - Curves.easeInOut.transform(quiet);

    // Spin: inertia relaxes toward the idle turn.
    if (!_dragging) {
      final target = _idleSpeed * f.energy;
      _velocity += (target - _velocity) * (1 - math.exp(-dt * 1.1));
      f.rotation += _velocity * dt;
    }

    // Tilt: a damped spring back to level.
    const k = 60.0, c = 13.0;
    _pitchVelocity += (-k * f.pitch - c * _pitchVelocity) * dt;
    f.pitch = (f.pitch + _pitchVelocity * dt).clamp(-.5, .5);

    // The touch field follows the finger in, and lets go softly.
    final target = _pressed ? 1.0 : 0.0;
    f.touchStrength +=
        (target - f.touchStrength) * (1 - math.exp(-dt * (_pressed ? 10 : 4)));
    if (!_pressed && f.touchStrength < .002) f.touch = null;

    f.tick();

    final settled =
        f.energy == 0 &&
        _velocity.abs() < .002 &&
        f.pitch.abs() < .0005 &&
        _pitchVelocity.abs() < .002 &&
        f.touch == null &&
        f.reveal >= 1 &&
        _litT >= 1 &&
        _pulseT >= 1;
    if (settled) _ticker.stop();
  }

  void _onScroll() {
    final controller = widget.scrollController!;
    if (!controller.hasClients) return;
    final offset = controller.offset;
    final delta = offset - _lastScroll;
    _lastScroll = offset;
    _frame.parallax = offset;
    if (_reduced) {
      _frame.tick();
      return;
    }
    _velocity = (_velocity + delta * .02).clamp(-14.0, 14.0);
    _pitchVelocity += delta * .012;
    _wake();
  }

  void _onPointerDown(PointerDownEvent e) {
    _pressed = true;
    _frame.touch = e.localPosition;
    _wake();
  }

  void _onPointerMove(PointerMoveEvent e) => _frame.touch = e.localPosition;

  void _onPointerUp(PointerEvent e) {
    _pressed = false;
    _wake();
  }

  void _onDragUpdate(DragUpdateDetails d) {
    _dragging = true;
    final step = d.delta.dx * .014;
    _frame.rotation += step;
    _velocity = step * 60;
    // A light detent every quarter turn makes the object feel physical.
    final detent = (_frame.rotation / (math.pi / 2)).floor();
    if (detent != _lastDetent) {
      _lastDetent = detent;
      FlowHaptics.tick();
    }
    if (_reduced) _frame.tick();
    _wake();
  }

  void _onDragEnd(DragEndDetails d) {
    _dragging = false;
    if (_reduced) return;
    _velocity = (d.velocity.pixelsPerSecond.dx * .014).clamp(-16.0, 16.0);
    _wake();
  }

  void _onTap() {
    FlowHaptics.select(FlowSound.shimmer);
    if (_reduced) return;
    _pulseT = 0;
    _velocity += 2.6;
    _wake();
  }

  @override
  Widget build(BuildContext context) {
    final percent = (widget.progress * 100).round();
    return Semantics(
      label: widget.semanticLabel ?? 'Avance de Práctica',
      value: '$percent %',
      hint: 'Desliza para girar',
      child: Listener(
        onPointerDown: _onPointerDown,
        onPointerMove: _onPointerMove,
        onPointerUp: _onPointerUp,
        onPointerCancel: _onPointerUp,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _onTap,
          onHorizontalDragStart: (_) => _dragging = true,
          onHorizontalDragUpdate: _onDragUpdate,
          onHorizontalDragEnd: _onDragEnd,
          onHorizontalDragCancel: () => _dragging = false,
          dragStartBehavior: DragStartBehavior.down,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _HelixPainter(widget.pairs, _frame),
            ),
          ),
        ),
      ),
    );
  }
}

class _Drawable {
  _Drawable(this.z, this.draw);
  final double z;
  final void Function(Canvas) draw;
}

class _HelixPainter extends CustomPainter {
  _HelixPainter(this.pairs, this.f) : super(repaint: f);

  final int pairs;
  final _HelixFrame f;

  static const _twist = math.pi * 2 / 10;

  // Deterministic scatter for the loose start state and the dust.
  static double _hash(int i, int salt) {
    final v = math.sin(i * 12.9898 + salt * 78.233) * 43758.5453;
    return v - v.floorToDouble();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Parallax: the helix trails the page and dims as it leaves.
    final drift = f.parallax * .28;
    final presence = Curves.easeOut.transform(
      (1 - f.parallax / (h * .85)).clamp(0.0, 1.0),
    );
    if (presence <= 0) return;
    canvas.save();
    canvas.translate(0, drift);

    final rotation = f.rotation;
    final r = math.min(h * .24, 58.0);
    final depth = r * 4.5;
    final cy = h * .5;
    final x0 = w * .05, x1 = w * .95;
    final litCount = f.lit * pairs;
    final p = f.pulse < 0 ? -9.0 : f.pulse * 1.3 - .15;
    final revealT = f.reveal;
    final touch = f.touch == null ? null : f.touch! - Offset(0, drift);
    final field = f.touchStrength;
    final shimmer = (f.time * .11) % 1.5 - .25;
    final pitch = f.pitch;
    final cosP = math.cos(pitch), sinP = math.sin(pitch);

    // Ambient aura behind the strand; it sways slightly with time.
    final aura = Offset(w * (.5 + .05 * math.sin(f.time * .3)), cy);
    canvas.drawCircle(
      aura,
      w * .55,
      Paint()
        ..shader = ui.Gradient.radial(
          aura,
          w * .55,
          [
            FlowColors.violet.withValues(alpha: .08 * presence),
            FlowColors.blue.withValues(alpha: .035 * presence),
            FlowColors.blue.withValues(alpha: 0),
          ],
          [0, .5, 1],
        ),
    );

    // The finger's field pushes points away, strongest nearby.
    Offset push(Offset pos, double strength) {
      if (touch == null || field <= 0) return pos;
      final d = pos - touch;
      final dist = d.distance;
      if (dist < .001) return pos;
      final k = field * strength * math.exp(-math.pow(dist / 78, 2));
      return pos + d / dist * k;
    }

    // Position of strand [s] at continuous pair index [t].
    ({Offset pos, double z, double scale, double arrive}) at(double t, int s) {
      final u = t / (pairs - 1);
      // The second strand trails by ~0.8 of half a turn: real DNA's offset,
      // which opens the major and minor grooves that make it read as DNA.
      final theta = t * _twist + rotation + s * math.pi * .8;
      final z0 = math.sin(theta) * r;
      final y0 = math.cos(theta) * r;
      final z = z0 * cosP - y0 * sinP;
      final y = y0 * cosP + z0 * sinP;
      final scale = depth / (depth - z);
      final x = x0 + (x1 - x0) * u;
      // A gentle rising tilt echoes the logo wave; a slow breath keeps the
      // form from feeling rigid.
      final tilt = (u - .5) * -h * .16;
      final breath = math.sin(f.time * .9 + u * 5) * 2.4 * f.energy;
      // Perspective swells depth, but only nudges x: full perspective on a
      // wide strand folds it back on itself near the ends (a spring look).
      var pos = Offset(
        w / 2 + (x - w / 2) * (1 + (scale - 1) * .12),
        cy + tilt + breath + y * scale,
      );
      final arrive = Curves.easeOutCubic.transform(
        ((revealT * 1.55) - u * .55).clamp(0.0, 1.0),
      );
      if (arrive < 1) {
        final i = t.round();
        final scatter = Offset(
          w * (.03 + _hash(i, s) * .28),
          h * (.2 + _hash(i, s + 7) * .6),
        );
        pos = Offset.lerp(scatter, pos, arrive)!;
      }
      return (pos: push(pos, 18 * scale), z: z, scale: scale, arrive: arrive);
    }

    double taper(double u) =>
        Curves.easeOut.transform((math.min(u, 1 - u) / .14).clamp(0.0, 1.0));
    double fogOf(double z) => .22 + .78 * ((z / r + 1) / 2);

    final items = <_Drawable>[];

    // Drifting dust: loose information around the strand.
    for (var i = 0; i < 34; i++) {
      final speed = .006 + _hash(i, 3) * .012;
      final x = ((_hash(i, 1) + f.time * speed) % 1.0) * w;
      final y =
          h * (.12 + _hash(i, 2) * .76) +
          math.sin(f.time * (.4 + _hash(i, 4) * .5) + i) * 6;
      final pos = push(Offset(x, y), 30);
      final color = FlowColors.familyAt(i);
      final alpha = (.10 + .22 * _hash(i, 6)) * presence * revealT;
      final radius = .8 + _hash(i, 7) * 1.4;
      items.add(
        _Drawable((_hash(i, 5) - .5) * 2 * r, (c) {
          c.drawCircle(
            pos,
            radius,
            Paint()..color = color.withValues(alpha: alpha),
          );
        }),
      );
    }

    // Backbones: a continuous ribbon in brand colour, brighter where the
    // pairs it joins are learned, with a travelling glint while awake.
    const sub = 5;
    for (var s = 0; s < 2; s++) {
      var last = at(0, s);
      for (var k = 1; k <= (pairs - 1) * sub; k++) {
        final t = k / sub;
        final next = at(t, s);
        final u = t / (pairs - 1);
        final segZ = (last.z + next.z) / 2;
        final from = last.pos, to = next.pos;
        final learned = (litCount - t + .5).clamp(0.0, 1.0);
        final pulseBoost = math.max(0.0, 1 - (u - p).abs() * 7);
        final glint = math.max(0.0, 1 - (u - shimmer).abs() * 9) * f.energy;
        final color = Color.lerp(
          Color.lerp(
            Color.lerp(FlowColors.lineStrong, _ribbonAt(u), .55)!,
            Color.lerp(_ribbonAt(u), Colors.white, .12 + .3 * pulseBoost)!,
            learned,
          )!,
          Colors.white,
          glint * .55,
        )!;
        final alpha =
            ((fogOf(segZ) * taper(u) * (.55 + .45 * learned) + glint * .25)
                .clamp(0.0, 1.0)) *
            next.arrive *
            presence;
        final width =
            (2.2 + 1.4 * learned + glint * 1.2) * (depth / (depth - segZ));
        items.add(
          _Drawable(segZ - .5, (c) {
            c.drawLine(
              from,
              to,
              Paint()
                ..color = color.withValues(alpha: alpha)
                ..strokeWidth = width
                ..strokeCap = StrokeCap.round,
            );
          }),
        );
        last = next;
      }
    }

    for (var i = 0; i < pairs; i++) {
      final u = i / (pairs - 1);
      final a = at(i.toDouble(), 0), b = at(i.toDouble(), 1);
      final ignition = (litCount - i).clamp(0.0, 1.0);
      final pulseBoost = math.max(0.0, 1 - (u - p).abs() * 7);
      final ribbon = _ribbonAt(u);
      final ends = taper(u);
      final rungZ = (a.z + b.z) / 2;
      final fog = fogOf(rungZ) * ends * presence;

      // Base pair: a luminous rung when learned, loose particles if not.
      items.add(
        _Drawable(rungZ, (c) {
          if (ignition > 0) {
            c.drawLine(
              a.pos,
              b.pos,
              Paint()
                ..shader = ui.Gradient.linear(a.pos, b.pos, [
                  Color.lerp(
                    ribbon,
                    Colors.white,
                    .45,
                  )!.withValues(alpha: fog * ignition),
                  ribbon.withValues(alpha: fog * ignition),
                ])
                ..strokeWidth = 2 + pulseBoost * 1.6
                ..strokeCap = StrokeCap.round,
            );
            if (pulseBoost > 0) {
              c.drawLine(
                a.pos,
                b.pos,
                Paint()
                  ..color = Colors.white.withValues(alpha: .3 * pulseBoost)
                  ..strokeWidth = 8
                  ..strokeCap = StrokeCap.round,
              );
            }
          }
          if (ignition < 1) {
            // A faint rung keeps the ladder legible before anything is learned.
            c.drawLine(
              a.pos,
              b.pos,
              Paint()
                ..color = Color.lerp(
                  FlowColors.slate,
                  ribbon,
                  .35,
                )!.withValues(alpha: .32 * fog * (1 - ignition) * a.arrive)
                ..strokeWidth = 1.1,
            );
            for (var k = 1; k <= 4; k++) {
              c.drawCircle(
                Offset.lerp(a.pos, b.pos, k / 5)!,
                1.25,
                Paint()
                  ..color = Color.lerp(
                    FlowColors.mist,
                    ribbon,
                    .4,
                  )!.withValues(alpha: .5 * fog * (1 - ignition) * a.arrive),
              );
            }
          }
        }),
      );

      // Nucleotides: shaded spheres lit from the top-left.
      for (final n in [a, b]) {
        final nodeFog = fogOf(n.z) * ends * presence;
        final radius = (3.2 + 1.4 * ignition) * n.scale;
        final base = Color.lerp(
          Color.lerp(FlowColors.slate, ribbon, .45)!,
          ribbon,
          ignition,
        )!;
        final pos = n.pos;
        final near = touch == null
            ? 0.0
            : field * math.exp(-math.pow((pos - touch).distance / 60, 2));
        items.add(
          _Drawable(n.z + .2, (c) {
            final alpha = nodeFog * (.45 + .55 * n.arrive);
            // Learned front nodes glow in their own hue; the finger and
            // the pulse add a light, never a grey disc.
            final glow = ignition > 0 && n.z > 0 ? .09 * ignition : 0.0;
            if (glow > 0) {
              c.drawCircle(
                pos,
                radius * 2.8,
                Paint()..color = base.withValues(alpha: glow * nodeFog),
              );
            }
            final light = .2 * pulseBoost + .28 * near;
            if (light > .005) {
              c.drawCircle(
                pos,
                radius * (2.6 + pulseBoost * 1.4 + near * 1.6),
                Paint()
                  ..color = Color.lerp(
                    FlowColors.lilac,
                    Colors.white,
                    .3,
                  )!.withValues(alpha: light * nodeFog),
              );
            }
            c.drawCircle(
              pos,
              radius,
              Paint()
                ..color = Color.lerp(
                  base,
                  FlowColors.abyss,
                  .3,
                )!.withValues(alpha: alpha),
            );
            c.drawCircle(
              pos - Offset(radius * .16, radius * .16),
              radius * .74,
              Paint()..color = base.withValues(alpha: alpha),
            );
            c.drawCircle(
              pos - Offset(radius * .36, radius * .38),
              radius * .3,
              Paint()..color = Colors.white.withValues(alpha: alpha * .8),
            );
          }),
        );
      }
    }

    items.sort((a, b) => a.z.compareTo(b.z));
    for (final item in items) {
      item.draw(canvas);
    }

    // The finger leaves a soft light where it rests.
    if (touch != null && field > .01) {
      canvas.drawCircle(
        touch,
        96,
        Paint()
          ..shader = ui.Gradient.radial(touch, 96, [
            FlowColors.lilac.withValues(alpha: .16 * field),
            FlowColors.lilac.withValues(alpha: 0),
          ]),
      );
    }
    canvas.restore();
  }

  static Color _ribbonAt(double u) {
    const stops = FlowColors.ribbon;
    final p = u.clamp(0.0, 1.0) * (stops.length - 1);
    final i = p.floor().clamp(0, stops.length - 2);
    return Color.lerp(stops[i], stops[i + 1], p - i)!;
  }

  @override
  bool shouldRepaint(_HelixPainter old) => old.pairs != pairs || old.f != f;
}
