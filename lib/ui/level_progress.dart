import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../domain/level_progress.dart';
import '../domain/models.dart';
import 'theme.dart';

class LevelProgressBar extends StatelessWidget {
  final LevelProgressSnapshot snapshot;
  final VoidCallback onTap;

  const LevelProgressBar({
    super.key,
    required this.snapshot,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.of(context).disableAnimations;
    final current = snapshot.currentLevel.clamp(1, 6);
    final currentRow = snapshot.rowFor(current);
    final percent = currentRow?.progress ?? 0;
    final description = !snapshot.hasAvailableObjectives
        ? 'Progreso disponible al iniciar la práctica'
        : snapshot.highestAchievedLevel >= 6
        ? 'N6 alcanzado'
        : current == 6
        ? 'Nivel N6 · ${(percent * 100).round()}% para completarlo'
        : 'Nivel N$current · ${(percent * 100).round()}% hacia N${current + 1}';

    return Semantics(
      button: true,
      label: 'Progreso de niveles. $description. ${snapshot.scopeLabel}.',
      child: FlowSurface(
        onTap: onTap,
        padding: EdgeInsets.zero,
        radius: FlowRadius.surface,
        child: Builder(
          builder: (context) => Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: List.generate(6, (index) {
                    final level = index + 1;
                    final achieved = level <= snapshot.highestAchievedLevel;
                    final isCurrent = level == current && !achieved;
                    final fill = achieved
                        ? 1.0
                        : isCurrent && currentRow != null
                        ? currentRow.progress
                        : 0.0;
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: level == 6 ? 0 : 5),
                        child: _LevelSegment(
                          level: level,
                          fill: fill,
                          achieved: achieved,
                          current: isCurrent,
                          duration: reducedMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 250),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        description,
                        style: const TextStyle(
                          color: nightText,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  snapshot.scopeLabel,
                  style: FlowType.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LevelSegment extends StatelessWidget {
  final int level;
  final double fill;
  final bool achieved;
  final bool current;
  final Duration duration;

  const _LevelSegment({
    required this.level,
    required this.fill,
    required this.achieved,
    required this.current,
    required this.duration,
  });

  @override
  Widget build(BuildContext context) {
    final scaledFontSize = MediaQuery.textScalerOf(context).scale(11);
    final segmentHeight = math.max(30.0, scaledFontSize * 1.5);
    final accent = Theme.of(context).colorScheme.primary;
    return LayoutBuilder(
      builder: (context, constraints) => Container(
        height: segmentHeight,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF081430),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: current
                ? accent
                : achieved
                ? FlowColors.amber.withValues(alpha: .6)
                : FlowColors.line,
            width: current ? 1.6 : 1,
          ),
          boxShadow: current
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: .25),
                    blurRadius: 12,
                    spreadRadius: -2,
                  ),
                ]
              : null,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: duration,
                curve: FlowMotion.enter,
                width: constraints.maxWidth * fill.clamp(0, 1),
                height: segmentHeight,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: achieved
                        ? const [FlowColors.amber, FlowColors.peach]
                        : [accent.withValues(alpha: .7), accent],
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            Center(
              child: Text(
                'N$level',
                style: TextStyle(
                  color: fill >= .55 ? nightCanvas : nightMuted,
                  fontWeight: current || achieved
                      ? FontWeight.w800
                      : FontWeight.w600,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showLevelProgressDetails(
  BuildContext context, {
  required LevelProgressSnapshot snapshot,
  required LevelProgressPolicy policy,
  required String Function(String conceptId) conceptName,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: nightSurface,
    builder: (context) => FractionallySizedBox(
      heightFactor: .88,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.xl,
              AppSpace.lg,
              AppSpace.xl,
              AppSpace.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Tu progreso de aprendizaje',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  tooltip: 'Cerrar',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
            child: Text(
              '${snapshot.scopeLabel} · política ${snapshot.policyVersion}',
              style: const TextStyle(color: nightMuted),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.xl,
                0,
                AppSpace.xl,
                AppSpace.xl,
              ),
              children: [
                if (!snapshot.hasAvailableObjectives)
                  const Panel(
                    color: nightElevated,
                    child: Text(
                      'Todavía no hay objetivos evaluables en esta selección. El progreso se actualizará al practicar niveles N1–N6.',
                    ),
                  ),
                for (final row in snapshot.levels)
                  _LevelDetailCard(
                    row: row,
                    criteria: policy.byLevel[row.level],
                    conceptName: conceptName,
                    currentLevel: snapshot.currentLevel,
                    highestAchievedLevel: snapshot.highestAchievedLevel,
                  ),
                const SizedBox(height: AppSpace.sm),
                const Text(
                  'El avance combina precisión, velocidad, variantes y sesiones separadas. No depende del número bruto de preguntas.',
                  style: TextStyle(color: nightMuted, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _LevelDetailCard extends StatelessWidget {
  final LevelProgressRow row;
  final LevelProgressCriteria? criteria;
  final String Function(String) conceptName;
  final int currentLevel;
  final int highestAchievedLevel;

  const _LevelDetailCard({
    required this.row,
    required this.criteria,
    required this.conceptName,
    required this.currentLevel,
    required this.highestAchievedLevel,
  });

  @override
  Widget build(BuildContext context) {
    final state = !row.available
        ? 'Cobertura no disponible'
        : row.level <= highestAchievedLevel
        ? 'Nivel alcanzado'
        : row.level == currentLevel
        ? 'En curso'
        : 'Por avanzar';
    final incomplete = row.concepts
        .where(
          (concept) =>
              !concept.achieved ||
              concept.requiresReconsolidation ||
              concept.highConfidenceErrorPending,
        )
        .toList();
    final visible = incomplete.take(8).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'N${row.level} · ${levelNames[row.level]}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  row.available ? '${(row.progress * 100).round()}%' : '—',
                  style: const TextStyle(
                    color: accentCyan,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              row.available
                  ? '$state · ${row.achievedObjectives}/${row.totalObjectives} conceptos cumplen'
                  : state,
              style: const TextStyle(color: nightMuted, fontSize: 12),
            ),
            if (criteria != null && row.available) ...[
              const SizedBox(height: AppSpace.xs),
              Text(
                'Criterio: ${(criteria!.targetAccuracy * 100).round()}% precisión · ${(criteria!.targetWithinTimeRate * 100).round()}% dentro del tiempo · ${criteria!.minimumAttempts} respuestas · ${criteria!.minimumVariants} variantes · ${criteria!.minimumSeparatedSessions} sesiones / ${criteria!.minimumSessionGap.inHours} h',
                style: const TextStyle(color: nightMuted, fontSize: 11),
              ),
            ],
            if (visible.isNotEmpty) ...[
              const Divider(height: 20),
              for (final concept in visible)
                _ConceptDetail(
                  concept: concept,
                  name: conceptName(concept.objective.conceptId),
                  criteria: criteria,
                ),
              if (incomplete.length > visible.length)
                Text(
                  'Y ${incomplete.length - visible.length} conceptos más pendientes.',
                  style: const TextStyle(color: nightMuted, fontSize: 12),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ConceptDetail extends StatelessWidget {
  final ConceptLevelProgress concept;
  final String name;
  final LevelProgressCriteria? criteria;

  const _ConceptDetail({
    required this.concept,
    required this.name,
    required this.criteria,
  });

  @override
  Widget build(BuildContext context) {
    final needed = criteria;
    final pending = <String>[
      if (needed != null && concept.attempts < needed.minimumAttempts)
        'más respuestas',
      if (needed != null && concept.recentAccuracy < needed.targetAccuracy)
        'precisión',
      if (needed != null &&
          concept.withinTimeRate < needed.targetWithinTimeRate)
        'fluidez',
      if (needed != null && concept.distinctVariants < needed.minimumVariants)
        'variantes',
      if (needed != null &&
          concept.separatedSessions < needed.minimumSeparatedSessions)
        'sesiones separadas',
      if (concept.requiresReconsolidation) 'reconsolidación',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(
            'Precisión ${(concept.recentAccuracy * 100).round()}% · dentro del tiempo ${(concept.withinTimeRate * 100).round()}% · ${concept.attempts}/${needed?.minimumAttempts ?? 0} respuestas · ${concept.distinctVariants}/${needed?.minimumVariants ?? 0} variantes · ${concept.separatedSessions}/${needed?.minimumSeparatedSessions ?? 0} sesiones separadas',
            style: const TextStyle(color: nightMuted, fontSize: 11),
          ),
          if (pending.isNotEmpty)
            Text(
              'Pendiente: ${pending.join(' · ')}',
              style: const TextStyle(color: nightMuted, fontSize: 11),
            ),
          if (concept.requiresReconsolidation)
            const Text(
              'Requiere reconsolidación · repasa con nuevas variantes',
              style: TextStyle(color: errorCoral, fontSize: 11),
            ),
          if (concept.highConfidenceErrorPending)
            const Text(
              'Error con alta confianza · prioridad de repaso aumentada',
              style: TextStyle(color: errorCoral, fontSize: 11),
            ),
        ],
      ),
    );
  }
}
