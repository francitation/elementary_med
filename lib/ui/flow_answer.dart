import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'flow_design.dart';

enum FlowAnswerState { idle, correct, chosenWrong, settled }

/// An answer option. The interactive core stays an [OutlinedButton] (focus,
/// semantics, keyboard); the feedback is layered on top: a green sweep and a
/// check for the right answer, a red tint and a short damped shake for the
/// wrong choice, and the rest recede once answered.
class FlowAnswerTile extends StatelessWidget {
  const FlowAnswerTile({
    super.key,
    required this.buttonKey,
    required this.letter,
    required this.label,
    required this.state,
    required this.onPressed,
    required this.textStyle,
  });

  final Key buttonKey;
  final String letter, label;
  final FlowAnswerState state;
  final VoidCallback? onPressed;
  final TextStyle textStyle;

  @override
  Widget build(BuildContext context) {
    final reduced = FlowMotion.reduced(context);
    final tone = switch (state) {
      FlowAnswerState.correct => FlowColors.success,
      FlowAnswerState.chosenWrong => FlowColors.danger,
      _ => null,
    };
    final receded = state == FlowAnswerState.settled;
    Widget button = OutlinedButton(
      key: buttonKey,
      style: OutlinedButton.styleFrom(
        animationDuration: FlowMotion.of(context, FlowMotion.standard),
        backgroundColor:
            tone?.withValues(alpha: .13) ??
            const Color(0xFF0D1C3C).withValues(alpha: receded ? .5 : .92),
        foregroundColor: FlowColors.white,
        disabledForegroundColor: FlowColors.white,
        side: BorderSide(
          color: tone ?? (receded ? FlowColors.line : FlowColors.lineStrong),
          width: tone == null ? 1 : 1.6,
        ),
        minimumSize: const Size(48, 52),
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        alignment: Alignment.centerLeft,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FlowRadius.control),
        ),
      ),
      onPressed: onPressed == null
          ? null
          : () {
              // The correct or wrong sound follows; the tap itself stays tactile.
              FlowHaptics.tick();
              onPressed!();
            },
      child: AnimatedOpacity(
        opacity: receded ? .5 : 1,
        duration: FlowMotion.of(context, FlowMotion.standard),
        child: Row(
          children: [
            AnimatedContainer(
              duration: FlowMotion.of(context, FlowMotion.standard),
              curve: FlowMotion.enter,
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tone ?? const Color(0xFF173469),
                borderRadius: BorderRadius.circular(9),
              ),
              child: AnimatedSwitcher(
                duration: FlowMotion.of(context, FlowMotion.emphasized),
                switchInCurve: FlowMotion.settle,
                transitionBuilder: (child, a) =>
                    ScaleTransition(scale: a, child: child),
                child: tone == null
                    ? Text(
                        letter,
                        key: const ValueKey('letter'),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: FlowColors.ice,
                        ),
                      )
                    : Icon(
                        state == FlowAnswerState.correct
                            ? Icons.check_rounded
                            : Icons.close_rounded,
                        key: ValueKey(state),
                        size: 18,
                        color: FlowColors.abyss,
                      ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: textStyle)),
            if (tone != null) ...[
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  state == FlowAnswerState.correct ? 'Correcta' : 'Tu opción',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: tone,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .3,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
    if (state == FlowAnswerState.correct && !reduced) {
      button = _Sweep(color: FlowColors.success, child: button);
    }
    if (state == FlowAnswerState.chosenWrong && !reduced) {
      button = _Shake(child: button);
    }
    return button;
  }
}

/// One pass of light across the tile, left to right.
class _Sweep extends StatelessWidget {
  const _Sweep({required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: FlowMotion.slow,
    curve: FlowMotion.enter,
    child: child,
    builder: (context, t, child) => t >= 1
        ? child!
        : Stack(
            children: [
              child!,
              Positioned.fill(
                child: IgnorePointer(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(FlowRadius.control),
                    child: FractionallySizedBox(
                      alignment: Alignment.centerLeft,
                      widthFactor: t,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              color.withValues(alpha: 0),
                              color.withValues(alpha: .28 * (1 - t)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
  );
}

/// A damped horizontal shake: decisive, short, never cartoonish.
class _Shake extends StatelessWidget {
  const _Shake({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 420),
    child: child,
    builder: (context, t, child) => Transform.translate(
      offset: Offset(math.sin(t * math.pi * 5) * 7 * (1 - t), 0),
      child: child,
    ),
  );
}

/// Session progress as one segment per task, each holding its result:
/// green for correct, red for incorrect, light for the current task.
class FlowSessionTrack extends StatelessWidget {
  const FlowSessionTrack({
    super.key,
    required this.results,
    required this.total,
    required this.answered,
  });

  /// Result of each finished task, in order.
  final List<bool> results;
  final int total;

  /// Whether the current task already has its answer.
  final bool answered;

  @override
  Widget build(BuildContext context) {
    final current = answered ? -1 : results.length;
    return Semantics(
      label: 'Progreso de la sesión',
      value: '${results.length} de $total',
      child: SizedBox(
        height: 6,
        child: total > 40
            ? FlowMeter(
                value: results.length / total,
                colors: const [FlowColors.blueBright, FlowColors.ice],
              )
            : Row(
                children: [
                  for (var i = 0; i < total; i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    Expanded(
                      child: AnimatedContainer(
                        duration: FlowMotion.of(context, FlowMotion.emphasized),
                        curve: FlowMotion.enter,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: i < results.length
                              ? (results[i]
                                    ? FlowColors.success
                                    : FlowColors.danger)
                              : i == current
                              ? FlowColors.lilac
                              : const Color(0xFF13244A),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
