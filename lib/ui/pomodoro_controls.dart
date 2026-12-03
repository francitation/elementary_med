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
    return IconButton(
      tooltip: active
          ? 'Pomodoro · ${timer.formatRemaining()}'
          : 'Temporizador Pomodoro',
      onPressed: () => _openControls(context),
      icon: active
          ? Stack(
              alignment: Alignment.center,
              children: [
                const Icon(Icons.hourglass_bottom_rounded),
                Positioned(
                  bottom: -5,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: nightCanvas,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Text(
                        timer.formatRemaining(),
                        style: const TextStyle(
                          fontSize: 8,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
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
              Text(heading, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              if (active || paused) ...[
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      timer.formatRemaining(),
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        color: accentViolet,
                        fontWeight: FontWeight.w800,
                        fontFeatures: const [],
                      ),
                    ),
                  ),
                ),
                FlowTimeBar(
                  remaining: timer.remainingMs ?? 0,
                  total:
                      (timer.phase == PomodoroPhase.breakTime ||
                              timer.phase == PomodoroPhase.pausedBreak
                          ? selectedBreak
                          : 25) *
                      Duration.millisecondsPerMinute,
                  label: 'Tiempo restante del Pomodoro',
                ),
                const SizedBox(height: AppSpace.lg),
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
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Descanso 5 min'),
                      selected: selectedBreak == 5,
                      onSelected: (_) => timer.selectBreakMinutes(5),
                    ),
                    ChoiceChip(
                      label: const Text('Descanso 10 min'),
                      selected: selectedBreak == 10,
                      onSelected: (_) => timer.selectBreakMinutes(10),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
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
                'Sigue contando aunque bloquees la tablet o cambies de aplicación. Android puede retrasar avisos si no se permite la hora exacta. No guarda historial.',
                style: TextStyle(color: nightMuted, fontSize: 12),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 8),
      decoration: BoxDecoration(
        color: nightElevated,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: nightBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 19, color: accentViolet),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              IconButton(
                tooltip: 'Agregar tarea',
                visualDensity: VisualDensity.compact,
                onPressed: store.loading ? null : () => _addTask(context, ref),
                icon: const Icon(Icons.add_circle_outline_rounded),
              ),
            ],
          ),
          Text(description, style: const TextStyle(color: nightMuted)),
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
                style: const TextStyle(color: nightMuted, fontSize: 13),
              ),
            )
          else
            ...tasks.map(
              (task) => ListTile(
                dense: true,
                visualDensity: VisualDensity.compact,
                contentPadding: EdgeInsets.zero,
                leading: Checkbox(
                  value: task.completed,
                  onChanged: (value) =>
                      store.setCompleted(task.id, value ?? false),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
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
                  visualDensity: VisualDensity.compact,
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
