import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/controller.dart';
import '../application/pomodoro_timer.dart';
import '../application/pomodoro_todos.dart';
import 'theme.dart';

class PomodoroControlButton extends ConsumerWidget {
  const PomodoroControlButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(pomodoroProvider);
    final active = timer.isActive || timer.isPaused;
    final remaining = timer.remainingMs ?? 0;
    final seconds = (remaining / 1000).ceil();
    return IconButton(
      tooltip: active
          ? 'Pomodoro · ${timer.formatRemaining()}'
          : 'Temporizador Pomodoro',
      onPressed: () => _openControls(context),
      icon: active
          ? SizedBox.square(
              dimension: 32,
              child: CustomPaint(
                painter: _PomodoroRingPainter(
                  fraction: _remainingFraction(timer),
                  colors: _phaseColors(timer),
                  stroke: 3,
                  dimmed: timer.isPaused,
                ),
                child: Center(
                  child: Text(
                    // Minutes with a prime; the last minute counts seconds.
                    seconds >= 60 ? '${(seconds / 60).ceil()}′' : '$seconds″',
                    style: const TextStyle(
                      fontFamily: 'Elemental',
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: FlowColors.white,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            )
          : const Icon(Icons.timer_outlined),
    );
  }

  Future<void> _openControls(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => const _PomodoroControlsSheet(),
    );
  }
}

class _PomodoroControlsSheet extends ConsumerWidget {
  const _PomodoroControlsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timer = ref.watch(pomodoroProvider);
    final active = timer.isActive;
    final paused = timer.isPaused;
    final readyBreak = timer.phase == PomodoroPhase.readyForBreak;
    final readyStudy = timer.phase == PomodoroPhase.readyForStudy;
    final selectedBreak = timer.breakMinutes;
    final heading = switch (timer.phase) {
      PomodoroPhase.studying => 'Estudio en curso',
      PomodoroPhase.breakTime => 'Descanso en curso',
      PomodoroPhase.pausedStudy => 'Estudio pausado',
      PomodoroPhase.pausedBreak => 'Descanso pausado',
      PomodoroPhase.readyForBreak => '¡25 minutos completados!',
      PomodoroPhase.readyForStudy => 'Descanso completado',
      PomodoroPhase.idle => 'Pomodoro de estudio',
    };
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FlowEyebrow('Pomodoro', color: _phaseColors(timer).first),
              const SizedBox(height: FlowSpace.xs),
              Text(heading, style: FlowType.headline.copyWith(fontSize: 24)),
              const SizedBox(height: FlowSpace.sm),
              if (active || paused) ...[
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: FlowSpace.lg),
                    child: Semantics(
                      label:
                          'Tiempo restante del Pomodoro: ${timer.formatRemaining()}',
                      excludeSemantics: true,
                      child: SizedBox.square(
                        dimension: 196,
                        child: CustomPaint(
                          painter: _PomodoroRingPainter(
                            fraction: _remainingFraction(timer),
                            colors: _phaseColors(timer),
                            stroke: 10,
                            dimmed: paused,
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                FlowEyebrow(
                                  timer.phase == PomodoroPhase.breakTime ||
                                          timer.phase ==
                                              PomodoroPhase.pausedBreak
                                      ? 'Descanso'
                                      : 'Estudio',
                                  color: _phaseColors(timer).first,
                                ),
                                const SizedBox(height: FlowSpace.xs),
                                Text(
                                  timer.formatRemaining(),
                                  style: FlowType.figure.copyWith(
                                    fontSize: 44,
                                    color: paused
                                        ? FlowColors.mist
                                        : FlowColors.white,
                                  ),
                                ),
                                if (paused)
                                  const Text(
                                    'en pausa',
                                    style: FlowType.caption,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () =>
                            paused ? timer.resume() : timer.pause(),
                        icon: Icon(paused ? Icons.play_arrow : Icons.pause),
                        label: Text(paused ? 'Reanudar' : 'Pausar'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: timer.stop,
                      icon: const Icon(Icons.stop_rounded),
                      label: const Text('Terminar'),
                    ),
                  ],
                ),
              ] else if (readyBreak) ...[
                Text(
                  'El aviso ya se envió. El descanso empieza cuando tú lo indiques.',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => timer.startBreak(),
                    icon: const Icon(Icons.coffee_rounded),
                    label: Text('Iniciar descanso de $selectedBreak minutos'),
                  ),
                ),
              ] else if (readyStudy) ...[
                const Text(
                  'Cuando quieras, puedes comenzar el siguiente bloque.',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => timer.startNextStudy(),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Iniciar otro bloque de 25 minutos'),
                  ),
                ),
              ] else ...[
                const Text(
                  'Estudia 25 minutos y elige un descanso de 5 o 10 minutos.',
                  style: FlowType.body,
                ),
                const SizedBox(height: FlowSpace.lg),
                FlowSegmented<int>(
                  options: const [5, 10],
                  selected: selectedBreak,
                  label: (minutes) => 'Descanso $minutes min',
                  minSegment: 120,
                  onChanged: timer.selectBreakMinutes,
                ),
                const SizedBox(height: FlowSpace.md),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: timer.loading
                        ? null
                        : () async {
                            await timer.startStudy(
                              selectedBreakMinutes: selectedBreak,
                            );
                            if (context.mounted) Navigator.pop(context);
                          },
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Iniciar estudio · 25 minutos'),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              const _PomodoroTodoSection(
                type: PomodoroTodoType.study,
                title: 'To Do de estudio',
                description: 'Anota lo que quieres estudiar.',
                example: 'Ej.: Repasar neumonía',
                icon: Icons.menu_book_rounded,
              ),
              const SizedBox(height: 12),
              const _PomodoroTodoSection(
                type: PomodoroTodoType.breakTime,
                title: 'To Do de descanso',
                description: 'Deja listo qué harás en una pausa.',
                example: 'Ej.: Lavar la loza',
                icon: Icons.coffee_rounded,
              ),
              const SizedBox(height: 12),
              const Text(
                'Sigue contando aunque bloquees la pantalla o cambies de aplicación. Android puede retrasar avisos si no se permite la hora exacta. No guarda historial.',
                style: FlowType.caption,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PomodoroTodoSection extends ConsumerWidget {
  const _PomodoroTodoSection({
    required this.type,
    required this.title,
    required this.description,
    required this.example,
    required this.icon,
  });

  final PomodoroTodoType type;
  final String title;
  final String description;
  final String example;
  final IconData icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(pomodoroTodosProvider);
    final tasks = store.itemsFor(type);
    return FlowSurface(
      level: FlowLevel.sunken,
      radius: FlowRadius.control,
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: FlowColors.lilac),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: FlowType.title.copyWith(fontSize: 15),
                ),
              ),
              IconButton(
                tooltip: 'Agregar tarea',
                onPressed: store.loading ? null : () => _addTask(context, ref),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
          Text(description, style: FlowType.caption),
          if (store.loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: LinearProgressIndicator(minHeight: 2),
            )
          else if (tasks.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: Text(
                'Sin tareas. $example',
                style: FlowType.caption.copyWith(color: FlowColors.slate),
              ),
            )
          else
            ...tasks.map(
              (task) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Checkbox(
                  value: task.completed,
                  onChanged: (value) =>
                      store.setCompleted(task.id, value ?? false),
                ),
                title: Text(
                  task.title,
                  style: TextStyle(
                    color: task.completed ? nightMuted : nightText,
                    decoration: task.completed
                        ? TextDecoration.lineThrough
                        : null,
                  ),
                ),
                trailing: IconButton(
                  tooltip: 'Eliminar tarea',
                  onPressed: () => store.remove(task.id),
                  icon: const Icon(Icons.close_rounded, size: 19),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _addTask(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final task = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          maxLength: 120,
          decoration: InputDecoration(
            hintText: example.replaceFirst('Ej.: ', ''),
            labelText: 'Tarea',
          ),
          onSubmitted: (_) => Navigator.pop(dialogContext, controller.text),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (task == null || task.trim().isEmpty || !context.mounted) return;
    await ref.read(pomodoroTodosProvider).add(task, type);
  }
}

double _remainingFraction(PomodoroTimer timer) {
  final breakPhase =
      timer.phase == PomodoroPhase.breakTime ||
      timer.phase == PomodoroPhase.pausedBreak;
  final total =
      (breakPhase ? timer.breakMinutes : 25) * Duration.millisecondsPerMinute;
  return ((timer.remainingMs ?? 0) / total).clamp(0.0, 1.0);
}

/// Study burns in the brand blue to lilac; a break rests in green.
List<Color> _phaseColors(PomodoroTimer timer) =>
    timer.phase == PomodoroPhase.breakTime ||
        timer.phase == PomodoroPhase.pausedBreak ||
        timer.phase == PomodoroPhase.readyForStudy
    ? const [FlowColors.success, FlowColors.ice]
    : const [FlowColors.blueBright, FlowColors.lilac];

class _PomodoroRingPainter extends CustomPainter {
  _PomodoroRingPainter({
    required this.fraction,
    required this.colors,
    required this.stroke,
    required this.dimmed,
  });
  final double fraction;
  final List<Color> colors;
  final double stroke;
  final bool dimmed;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    canvas.drawArc(
      rect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = FlowColors.line,
    );
    if (fraction <= 0) return;
    final sweep = math.pi * 2 * fraction;
    // The round cap pokes behind the start; shift the gradient so it does not
    // pick up the end colour there.
    final cap = stroke / rect.width;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.min(sweep + cap * 2, math.pi * 2),
        colors: [
          for (final color in colors) color.withValues(alpha: dimmed ? .45 : 1),
        ],
        transform: GradientRotation(-math.pi / 2 - cap),
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, paint);
  }

  @override
  bool shouldRepaint(_PomodoroRingPainter old) =>
      old.fraction != fraction || old.dimmed != dimmed || old.colors != colors;
}
