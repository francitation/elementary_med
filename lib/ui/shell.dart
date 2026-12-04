import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/controller.dart';
import '../application/content_loader.dart';
import '../application/report_alerts.dart';
import '../domain/models.dart';
import '../domain/learning_reports.dart';
import '../domain/clinical_mastery.dart';
import '../data/database.dart';
import '../domain/policy.dart';
import '../domain/clinical_priority.dart';
import '../domain/story_mode.dart';
import 'practice.dart';
import 'level_progress.dart';
import 'story_screens.dart';
import 'home_experience.dart';
import 'flow_helix.dart';
import 'theme.dart';

Future<void> openSession(
  BuildContext context,
  StudyController c, {
  String mode = 'quick',
  String? topic,
  int? level,
  Set<String>? topics,
  Set<String>? concepts,
  String? performanceFilter,
  int clinicalPriorityLevel = 0,
  String moduleId = 'laboratory',
  int? sessionLimit,
  int? practiceDurationMs,
}) async {
  if (!await settlePendingSession(context, c, moduleId: moduleId, mode: mode)) {
    return;
  }
  final ok = await c.start(
    mode: mode,
    topic: topic,
    topics: topics,
    concepts: concepts,
    performanceFilter: performanceFilter,
    level: level,
    clinicalPriorityLevel: clinicalPriorityLevel,
    moduleId: moduleId,
    sessionLimit: sessionLimit,
    practiceDurationMs: practiceDurationMs,
    prepare: level == 0 || level == 4 || level == 5 || level == 6,
  );
  if (context.mounted && ok) {
    await Navigator.of(
      context,
    ).push(flowRoute(context, (_) => const PracticeScreen()));
  }
}

/// Whether opening [moduleId] in [mode] simply continues the pending session.
bool resumesPendingSession(StudyController c, String moduleId, String mode) {
  final active = c.session;
  return active != null &&
      !active.completed &&
      active.purpose != 'story' &&
      active.moduleId == moduleId &&
      active.mode == mode;
}

/// One line naming a session, e.g. «¡Zombiecitos! · Laboratorio · 4 de 20».
String describeSession(StudySession session) {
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
  final mode = switch (session.mode) {
    'zombie' => '¡Zombiecitos! · ',
    'study' => 'Modo estudio · ',
    'manual' => 'Repaso dirigido · ',
    _ => '',
  };
  return '$mode$module · pregunta ${session.attempts.length + 1} de ${session.limit}';
}

/// Continues the pending session, whatever it is.
Future<void> resumePendingSession(BuildContext context, StudyController c) {
  c.resume();
  return Navigator.of(
    context,
  ).push(flowRoute(context, (_) => const PracticeScreen()));
}

/// Before starting [moduleId]/[mode]: continues a matching pending session,
/// or asks whether to continue the other one or close it. Returns true when
/// the caller should start its new session.
Future<bool> settlePendingSession(
  BuildContext context,
  StudyController c, {
  required String moduleId,
  required String mode,
}) async {
  final active = c.session;
  if (active == null || active.completed) return true;
  if (resumesPendingSession(c, moduleId, mode)) {
    await resumePendingSession(context, c);
    return false;
  }
  final story = active.purpose == 'story';
  final action = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: Icon(
        story ? Icons.shield_moon_outlined : Icons.bookmark_rounded,
        size: 30,
      ),
      title: const Text('Tienes una sesión pendiente'),
      content: Text(
        story
            ? '${describeSession(active)}. Si la abandonas para empezar otra, la etapa no suma estrellas.'
            : '${describeSession(active)}. Si la terminas para empezar otra, tus respuestas guardadas se conservan.',
        textAlign: TextAlign.center,
      ),
      // Two full-width choices, the new session first: it is what was asked.
      actions: [
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('pending-session-close'),
            onPressed: () => Navigator.pop(dialogContext, 'close'),
            child: Text(story ? 'Abandonar y empezar' : 'Terminar y empezar'),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'continue'),
            child: const Text('Continuar la pendiente'),
          ),
        ),
      ],
    ),
  );
  if (!context.mounted || action == null) return false;
  if (action == 'continue') {
    await resumePendingSession(context, c);
    return false;
  }
  if (await c.finish(abandon: true)) return true;
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No se pudo cerrar la sesión pendiente.')),
    );
  }
  return false;
}

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});
  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final ExploreBrowseState _exploreBrowseState = ExploreBrowseState();

  @override
  void dispose() {
    _exploreBrowseState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(studyProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            if (c.error != null)
              MaterialBanner(
                content: Text(c.error!),
                actions: [
                  TextButton(
                    onPressed: () async {
                      if (await c.retry() && context.mounted) {
                        await resumePendingSession(context, c);
                      } else {
                        c.clearSelectionError();
                      }
                    },
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            Expanded(
              child: ElementaryHomeScreen(
                exploreBrowseState: _exploreBrowseState,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PageBody extends StatelessWidget {
  final List<Widget> children;
  const PageBody({super.key, required this.children});
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 980),
      child: ListView(
        padding: const EdgeInsets.all(AppSpace.xl),
        children: children,
      ),
    ),
  );
}

class HomeScreen extends ConsumerWidget {
  final VoidCallback onLab, onPharmacology, onProgress;
  const HomeScreen({
    super.key,
    required this.onLab,
    required this.onPharmacology,
    required this.onProgress,
  });
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(studyProvider);
    final visibleLaboratoryTemplates = c.selector.candidates(
      c.history,
      clinicalPriorityLevel: c.preferredClinicalPriorityLevel,
    );
    final availableLaboratoryTopics = <String>{};
    for (final template in visibleLaboratoryTemplates) {
      final topic =
          template['topic'] as String? ??
          (template['analyte'] is String
              ? c.bank.analyte(template['analyte'])['topic'] as String?
              : null);
      if (topic != null) availableLaboratoryTopics.add(topic);
    }
    final laboratoryTopicCount = availableLaboratoryTopics.length;
    final pharmacologyDrugCount =
        (c.bank.pharmacologyData?['drugData'] as List?)?.length ?? 0;
    final attempts = c.history
        .where((a) => a.question.moduleId == 'laboratory' && a.mode != 'zombie')
        .toList();
    final time = medianTime(attempts);
    return PageBody(
      children: [
        Row(
          children: [
            const FlowMark(size: 40),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(
                'Elementary',
                style: TextStyle(
                  height: 1.05,
                  fontWeight: FontWeight.w800,
                  color: nightText,
                  fontSize: 16,
                  shadows: [
                    Shadow(
                      color: accentCyan.withValues(alpha: .30),
                      blurRadius: 8,
                      offset: Offset(0, 0),
                    ),
                  ],
                ),
              ),
            ),
            IconButton(
              key: const Key('open-settings'),
              tooltip: 'Configuración de aprendizaje',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const LearningSettingsScreen(),
                ),
              ),
              icon: const Icon(Icons.tune_rounded, color: accentCyan),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.xl),
        Row(
          children: [
            Expanded(
              child: Text(
                'Lo esencial, a mano',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            TextButton(onPressed: onLab, child: const Text('Explorar')),
          ],
        ),
        const SizedBox(height: 12),
        InkWell(
          onTap: onLab,
          borderRadius: BorderRadius.circular(24),
          child: Panel(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: accentCyan.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.science_outlined,
                    color: accentCyan,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Valores de laboratorio',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                          color: nightText,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '$laboratoryTopicCount temas · ${ClinicalPriority.fromValue(c.preferredClinicalPriorityLevel).label} · 7 niveles',
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded, color: accentCyan),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        InkWell(
          key: const Key('home-pharmacology'),
          onTap: onPharmacology,
          borderRadius: BorderRadius.circular(24),
          child: Panel(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(
                    color: accentViolet.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Icon(
                    Icons.medication_outlined,
                    color: accentViolet,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Fármacos',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                          color: nightText,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        pharmacologyDrugCount == 0
                            ? 'Urgencias · Adultos'
                            : 'Urgencias · $pharmacologyDrugCount fármacos · Adultos',
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded, color: accentViolet),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        InkWell(
          onTap: c.busy || c.bank.templates.isEmpty
              ? null
              : () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const StoryMapScreen()),
                ),
          borderRadius: BorderRadius.circular(24),
          child: Panel(
            color: nightElevated,
            child: Row(
              children: [
                const Icon(Icons.sports_esports_outlined, size: 36, color: sun),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '¡Zombiecitos! · Modo Historia',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const Text('Mundo 1 · Las Afueras'),
                    ],
                  ),
                ),
                const Icon(Icons.arrow_forward_rounded, color: sun),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.xl),
        Row(
          children: [
            Expanded(
              child: Text(
                'Cada intento cuenta',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              onPressed: onProgress,
              icon: const Icon(Icons.arrow_forward_rounded),
            ),
          ],
        ),
        Panel(
          child: FlowStatGrid(
            children: [
              Stat('${attempts.length}', 'tareas practicadas'),
              Stat(
                attempts.isEmpty
                    ? '—'
                    : '${(mastery(attempts) * 100).round()}%',
                'precisión reciente',
              ),
              Stat(
                time == null ? '—' : '${time.toStringAsFixed(1)} s',
                'mediana de aciertos',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.xl),
        const Text(
          'PRÓXIMOS CAPÍTULOS',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: futureModules
              .map((m) => Tag(m, color: nightMuted))
              .toList(),
        ),
        const SizedBox(height: AppSpace.xl),
      ],
    );
  }
}

class PharmacologyScreen extends ConsumerWidget {
  const PharmacologyScreen({super.key});

  Future<void> _open(
    BuildContext context,
    StudyController c, {
    String? performanceFilter,
    Set<String>? concepts,
  }) async {
    if (!await settlePendingSession(
      context,
      c,
      moduleId: 'pharmacology',
      mode: 'quick',
    )) {
      return;
    }
    final ok = await c.start(
      moduleId: 'pharmacology',
      mode: 'quick',
      topic: 'urgencias',
      level: 1,
      performanceFilter: performanceFilter,
      concepts: concepts,
    );
    if (context.mounted && ok) {
      await Navigator.of(
        context,
      ).push(flowRoute(context, (_) => const PracticeScreen()));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(studyProvider);
    final templates = c.bank.templates
        .where((item) => item['moduleId'] == 'pharmacology')
        .toList();
    final treatmentConcepts = templates
        .where((item) => item['taskType'] != 'dose_recognition')
        .map((item) => 'pharm:${item['conceptId'] ?? item['id']}')
        .toSet();
    final doseTemplates = templates
        .where((item) => item['taskType'] == 'dose_recognition')
        .toList();
    final doseEntryTemplates = templates
        .where((item) => item['taskType'] == 'dose_entry')
        .toList();
    final doseConcepts = doseTemplates
        .map((item) => 'pharm:${item['conceptId'] ?? item['id']}')
        .toSet();
    final doseEntryConcepts = doseEntryTemplates
        .map((item) => 'pharm:${item['conceptId'] ?? item['id']}')
        .toSet();
    final concepts = templates
        .map((item) => item['conceptId'] ?? item['id'])
        .toSet();
    final moduleAttempts = c.history
        .where((item) => item.question.moduleId == 'pharmacology')
        .toList();
    final full = moduleAttempts.where((item) => item.correct).length;
    final partial = moduleAttempts
        .where((item) => item.partialCredit > 0 && !item.correct)
        .length;
    final accuracy = moduleAttempts.isEmpty
        ? '—'
        : '${(full / moduleAttempts.length * 100).round()}%';
    final errorsAvailable = c.selector
        .candidates(
          moduleAttempts,
          topic: 'urgencias',
          level: 1,
          performanceFilter: 'errors',
          moduleId: 'pharmacology',
        )
        .isNotEmpty;
    final activePharm =
        c.session?.moduleId == 'pharmacology' && c.session?.completed == false;
    Widget practiceCard({
      required int index,
      required String title,
      required String body,
      required String count,
      required IconData countIcon,
      required IconData icon,
      required String label,
      required VoidCallback? onPressed,
      bool primary = false,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: FlowSpace.md),
      child: FlowReveal(
        index: index,
        child: Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: FlowType.title),
              const SizedBox(height: AppSpace.xs),
              Text(body, style: FlowType.body),
              const SizedBox(height: AppSpace.md),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FlowChip(count, icon: countIcon),
              ),
              const SizedBox(height: AppSpace.lg),
              primary
                  ? FilledButton.icon(
                      onPressed: onPressed,
                      icon: Icon(icon),
                      label: Text(label),
                    )
                  // One filled call to action per screen; the rest stay quieter.
                  : OutlinedButton.icon(
                      onPressed: onPressed,
                      icon: Icon(icon),
                      label: Text(label),
                    ),
            ],
          ),
        ),
      ),
    );
    final activeDose =
        activePharm && c.session?.question.skillId == 'dose_recognition';
    final unpracticed =
        concepts.length -
        moduleAttempts.map((a) => a.question.conceptId).toSet().length;
    return Theme(
      data: navigationTheme(accent: FlowColors.peach),
      child: PageBody(
        children: [
          FlowReveal(
            child: FlowSurface(
              level: FlowLevel.hero,
              glow: FlowColors.salmon,
              tint: const Color(0xFF3A1F3D),
              padding: const EdgeInsets.all(FlowSpace.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const _AccentGlyph(
                        icon: Icons.medication_rounded,
                        accent: FlowColors.peach,
                      ),
                    ],
                  ),
                  const SizedBox(height: FlowSpace.lg),
                  const Text('Fármacos', style: FlowType.headline),
                  const SizedBox(height: FlowSpace.xs),
                  const Text(
                    'Urgencias · Adultos · nombres genéricos',
                    style: FlowType.body,
                  ),
                  const SizedBox(height: FlowSpace.lg),
                  FlowFigureGroup(
                    children: moduleAttempts.isEmpty
                        ? [
                            FlowFigure(
                              value: '${concepts.length}',
                              label: 'objetivos de práctica',
                              size: 30,
                              color: FlowColors.peach,
                            ),
                            const FlowFigure(
                              value: '0',
                              label: 'respuestas aún',
                              size: 30,
                            ),
                          ]
                        : [
                            FlowFigure(
                              value: accuracy,
                              label: 'aciertos completos',
                              size: 30,
                            ),
                            FlowFigure(
                              value: '$partial',
                              label: 'parciales',
                              size: 30,
                            ),
                            FlowFigure(
                              value: '$unpracticed',
                              label: 'sin practicar',
                              size: 30,
                              color: FlowColors.peach,
                            ),
                          ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: FlowSpace.md),
          practiceCard(
            index: 1,
            title: 'Reconocer el tratamiento',
            body:
                'Elige el medicamento indicado para cada situación de urgencia.',
            count: '${moduleAttempts.length} respuestas guardadas',
            countIcon: Icons.history_rounded,
            icon: activePharm ? Icons.play_arrow_rounded : Icons.bolt_rounded,
            label: activePharm
                ? activeDose
                      ? 'Continuar práctica de dosis'
                      : 'Continuar Urgencias'
                : 'Repasar tratamientos',
            primary: true,
            onPressed: c.busy || templates.isEmpty
                ? null
                : () => _open(context, c, concepts: treatmentConcepts),
          ),
          practiceCard(
            index: 2,
            title: 'Reconocer dosis habituales',
            body:
                'Elige la pauta asociada a una indicación y vía concretas. Son dosis transcritas del material docente que aportaste para estudiar; confirma el protocolo local antes de aplicarlas. Aún no incluye cálculos ni preparación de infusiones.',
            count: '${doseTemplates.length} pautas',
            countIcon: Icons.format_list_bulleted_rounded,
            icon: Icons.straighten_rounded,
            label: activePharm
                ? activeDose
                      ? 'Continuar práctica de dosis'
                      : 'Continuar sesión activa'
                : 'Practicar dosis',
            onPressed: c.busy || doseTemplates.isEmpty
                ? null
                : () => _open(context, c, concepts: doseConcepts),
          ),
          practiceCard(
            index: 3,
            title: 'Escribir dosis',
            body:
                'Ingresa el número o los límites del rango. La unidad y la vía quedan visibles. Las pautas vienen del material aportado; confirma el protocolo local antes de aplicarlas. No hay cálculos ni diluciones.',
            count: '${doseEntryTemplates.length} pautas escritas',
            countIcon: Icons.edit_note_rounded,
            icon: Icons.keyboard_alt_outlined,
            label: activePharm
                ? 'Continuar sesión activa'
                : 'Practicar con teclado numérico',
            onPressed: c.busy || doseEntryTemplates.isEmpty
                ? null
                : () => _open(context, c, concepts: doseEntryConcepts),
          ),
          FlowReveal(
            index: 4,
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: c.busy || !errorsAvailable
                    ? null
                    : () => _open(context, c, performanceFilter: 'errors'),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Repasar errores y respuestas parciales'),
              ),
            ),
          ),
          const SizedBox(height: FlowSpace.lg),
          const _QuietNote(
            icon: Icons.rule_rounded,
            text:
                'Cómo se corrige: en las tarjetas de selección múltiple, elegir una parte de las respuestas correctas suma crédito parcial. Marcar una opción incorrecta deja esa tarjeta sin crédito. Las dosis no se evalúan todavía.',
          ),
        ],
      ),
    );
  }
}

class ClinicalAreaScreen extends ConsumerWidget {
  const ClinicalAreaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bank = ref.watch(studyProvider).bank;
    final areas = bank.clinicalAreas;
    final studyCollections = bank.clinicalStudyCollections;
    void openArea(String title, String areaId) => Navigator.of(context).push(
      flowRoute(context, (_) => _ClinicalRoute(title: title, areaId: areaId)),
    );
    final total = bank.clinicalEligibleQuestionIds.length;
    final sorted = [...areas]
      ..sort(
        (a, b) =>
            (b['questionCount'] as int).compareTo(a['questionCount'] as int),
      );
    final subjects = LayoutBuilder(
      builder: (context, constraints) {
        const gap = FlowSpace.md;
        final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
        final columns = textScale > 1.4 ? 1 : 2;
        Widget tile(Map<String, dynamic> area, {bool lead = false}) =>
            _SubjectTile(
              key: Key('clinical-area-${area['id']}'),
              name: area['name'] as String,
              count: area['questionCount'] as int,
              share: total == 0 ? 0 : (area['questionCount'] as int) / total,
              lead: lead,
              onTap: () =>
                  openArea(area['name'] as String, area['id'] as String),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (sorted.isNotEmpty) ...[
              FlowReveal(child: tile(sorted.first, lead: true)),
              const SizedBox(height: gap),
            ],
            // Row by row so tiles beside each other share one height.
            for (var r = 1; r < sorted.length; r += columns) ...[
              if (r > 1) const SizedBox(height: gap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var k = r; k < r + columns; k++) ...[
                      if (k > r) const SizedBox(width: gap),
                      Expanded(
                        child: k < sorted.length
                            ? FlowReveal(index: k, child: tile(sorted[k]))
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: gap),
            FlowReveal(
              index: sorted.length,
              child: FlowSurface(
                key: const Key('clinical-area-all'),
                level: FlowLevel.sunken,
                onTap: () => openArea('Toda la materia', 'todo'),
                semanticLabel: 'Toda la materia',
                child: Row(
                  children: [
                    const Icon(
                      Icons.all_inclusive_rounded,
                      color: FlowColors.ice,
                    ),
                    const SizedBox(width: FlowSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Toda la materia', style: FlowType.title),
                          Text(
                            '${flowNumber(total)} preguntas · carga todos los bancos',
                            style: FlowType.caption,
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: FlowColors.ice,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
    final review = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Repaso por ensayos', style: FlowType.title),
        const SizedBox(height: AppSpace.sm),
        for (final (i, collection) in studyCollections.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: FlowSpace.sm),
            child: FlowSurface(
              key: Key('clinical-study-collection-${collection['id']}'),
              padding: const EdgeInsets.fromLTRB(
                FlowSpace.md,
                FlowSpace.md,
                FlowSpace.sm,
                FlowSpace.md,
              ),
              onTap: () => Navigator.of(context).push(
                flowRoute(
                  context,
                  (_) => _ClinicalRoute(
                    title: collection['name'] as String,
                    areaId: 'study_collection',
                    collectionId: collection['id'] as String,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: FlowColors.familyAt(i).withValues(alpha: .14),
                      border: Border.all(
                        color: FlowColors.familyAt(i).withValues(alpha: .35),
                      ),
                    ),
                    child: Icon(
                      flowTopicIcon(collection['name'] as String),
                      size: 20,
                      color: FlowColors.familyAt(i),
                    ),
                  ),
                  const SizedBox(width: FlowSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          collection['name'] as String,
                          style: FlowType.title.copyWith(fontSize: 15),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${flowNumber(collection['questionCount'] as num? ?? 0)} preguntas · ${((collection['topics'] as List?) ?? const []).length} subtemas',
                          style: FlowType.caption,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: FlowColors.mist,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
    return PageBody(
      children: [
        const Text('Elige una materia', style: FlowType.headline),
        const SizedBox(height: FlowSpace.xs),
        const Text(
          'El tamaño de cada materia refleja su peso en el banco.',
          style: FlowType.body,
        ),
        const SizedBox(height: FlowSpace.xl),
        LayoutBuilder(
          builder: (context, constraints) {
            if (studyCollections.isEmpty) return subjects;
            final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
            if (constraints.maxWidth >= 760 && textScale <= 1.3) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: subjects),
                  const SizedBox(width: AppSpace.xl),
                  Expanded(flex: 4, child: review),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                subjects,
                const SizedBox(height: AppSpace.xl),
                review,
              ],
            );
          },
        ),
      ],
    );
  }
}

/// A subject sized by its weight in the bank. The largest leads as a wide
/// tile with a protagonist figure; the rest share a two-column grid.
class _SubjectTile extends StatelessWidget {
  const _SubjectTile({
    super.key,
    required this.name,
    required this.count,
    required this.share,
    required this.onTap,
    this.lead = false,
  });
  final String name;
  final int count;
  final double share;
  final bool lead;
  final VoidCallback onTap;

  static IconData iconFor(String name) => flowTopicIcon(name);

  /// Each subject keeps one hue from the brand set, so the grid reads as a
  /// family rather than a column of identical blue cards.
  static Color accentFor(String name) {
    final n = name.toLowerCase();
    if (n.contains('interna')) return FlowColors.blueBright;
    if (n.contains('especialidad')) return FlowColors.lilac;
    if (n.contains('pediatr')) return FlowColors.amber;
    if (n.contains('gine') || n.contains('obst')) return FlowColors.salmon;
    if (n.contains('cirug')) return FlowColors.peach;
    const hues = [FlowColors.ice, FlowColors.lilac, FlowColors.peach];
    return hues[name.length % hues.length];
  }

  @override
  Widget build(BuildContext context) {
    final accent = accentFor(name);
    final glyph = Container(
      width: lead ? 48 : 36,
      height: lead ? 48 : 36,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(lead ? 15 : 11),
        color: accent.withValues(alpha: .16),
        border: Border.all(color: accent.withValues(alpha: .3)),
      ),
      child: Icon(iconFor(name), color: accent, size: lead ? 26 : 20),
    );
    return FlowSurface(
      level: lead ? FlowLevel.hero : FlowLevel.raised,
      glow: accent,
      onTap: onTap,
      semanticLabel: '$name, $count preguntas',
      padding: EdgeInsets.all(lead ? FlowSpace.xl : FlowSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              glyph,
              const Spacer(),
              if (lead)
                FlowFigure(
                  value: flowNumber(count),
                  label: 'preguntas',
                  size: 36,
                  crossAxisAlignment: CrossAxisAlignment.end,
                ),
            ],
          ),
          SizedBox(height: lead ? FlowSpace.lg : FlowSpace.md),
          Text(
            name,
            style: lead
                ? FlowType.headline.copyWith(fontSize: 24)
                : FlowType.title.copyWith(fontSize: 16),
          ),
          if (!lead) ...[
            const SizedBox(height: FlowSpace.xxs),
            Text('${flowNumber(count)} preguntas', style: FlowType.caption),
          ],
          SizedBox(height: lead ? FlowSpace.md : FlowSpace.sm),
          FlowMeter(
            value: share,
            height: 4,
            colors: [accent.withValues(alpha: .7), accent],
            semanticsLabel: 'Proporción del banco',
          ),
        ],
      ),
    );
  }
}

/// An icon set in a small lit tile: the glyph carries the accent.
class _AccentGlyph extends StatelessWidget {
  const _AccentGlyph({required this.icon, required this.accent});
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 48,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(15),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [accent.withValues(alpha: .26), accent.withValues(alpha: .06)],
      ),
      border: Border.all(color: accent.withValues(alpha: .3)),
    ),
    child: Icon(icon, color: accent, size: 25),
  );
}

/// Progress before the first answer: a composed invitation, not a wall of
/// zeros and dashes.
class _ProgressEmpty extends StatelessWidget {
  const _ProgressEmpty();

  @override
  Widget build(BuildContext context) => FlowSurface(
    level: FlowLevel.hero,
    glow: FlowColors.violet,
    padding: const EdgeInsets.all(FlowSpace.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(
          height: 120,
          child: ExcludeSemantics(child: FlowHelix(progress: 0, pairs: 22)),
        ),
        const SizedBox(height: FlowSpace.md),
        const FlowEyebrow('Aún sin datos'),
        const SizedBox(height: FlowSpace.sm),
        const Text('Tu progreso aparecerá aquí', style: FlowType.title),
        const SizedBox(height: FlowSpace.xs),
        Text(
          'Cada respuesta ordena una partícula. Después de tu primera sesión verás precisión, fluidez y retención por tipo de práctica.',
          style: FlowType.body,
        ),
      ],
    ),
  );
}

class _ClinicalRoute extends StatelessWidget {
  final String title;
  final String areaId;
  final String? collectionId;
  const _ClinicalRoute({
    required this.title,
    required this.areaId,
    this.collectionId,
  });

  @override
  Widget build(BuildContext context) => Theme(
    data: navigationTheme(accent: accentViolet),
    child: Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ClinicalScreen(areaId: areaId, collectionId: collectionId),
    ),
  );
}

class ClinicalScreen extends ConsumerStatefulWidget {
  final String areaId;
  final String? collectionId;
  const ClinicalScreen({super.key, this.areaId = 'todo', this.collectionId});

  @override
  ConsumerState<ClinicalScreen> createState() => _ClinicalScreenState();
}

class _ClinicalScreenState extends ConsumerState<ClinicalScreen> {
  final selectedThemes = <String>{};
  final selectedStudyTopics = <String>{};
  String sessionType = 'ten';
  bool _loading = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadArea());
  }

  Future<void> _loadArea() async {
    final controller = ref.read(studyProvider);
    final bank = controller.bank;
    final areas = bank.clinicalAreas;
    if (areas.isEmpty) {
      return; // Compatibilidad con bancos completos de pruebas.
    }
    Map<String, dynamic>? selectedCollection;
    if (widget.collectionId != null) {
      for (final collection in bank.clinicalStudyCollections) {
        if (collection['id'] == widget.collectionId) {
          selectedCollection = collection;
          break;
        }
      }
    }
    final collectionAreas = selectedCollection == null
        ? const <String>{}
        : Set<String>.from(
            selectedCollection['assetAreas'] as List? ?? const [],
          );
    final requested = selectedCollection != null
        ? areas.where((area) => collectionAreas.contains(area['id'])).toList()
        : widget.areaId == 'todo'
        ? areas
        : areas.where((area) => area['id'] == widget.areaId).toList();
    if (requested.isEmpty) {
      setState(
        () => _loadError = 'No encontramos las preguntas de esta materia.',
      );
      return;
    }
    final missing = requested
        .where((area) => !bank.loadedClinicalCategories.contains(area['id']))
        .toList();
    if (missing.isEmpty) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      for (final area in missing) {
        final id = area['id'] as String;
        final asset = area['asset'] as String;
        final source = await rootBundle.loadString(asset);
        final chunk = await decodeClinicalChunkInBackground(source);
        bank.installClinicalChunk(id, chunk);
      }
      await controller.onClinicalBankLoaded();
    } catch (_) {
      if (mounted) {
        setState(
          () => _loadError =
              'No pudimos abrir esta materia. Puedes intentarlo de nuevo.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _themeName(String id) => switch (id) {
    'asma' => 'Asma',
    'epoc' => 'EPOC',
    'diagnostico_funcional' => 'Diagnóstico funcional',
    _ => id,
  };

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(studyProvider);
    if (_loading || _loadError != null) {
      return PageBody(
        children: [
          Text('Clínica', style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: AppSpace.lg),
          if (_loading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(AppSpace.xl),
                child: CircularProgressIndicator(),
              ),
            )
          else ...[
            Text(_loadError!),
            const SizedBox(height: AppSpace.md),
            FilledButton.icon(
              onPressed: _loadArea,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Reintentar'),
            ),
          ],
        ],
      );
    }
    final allClinical = c.bank.clinicalTemplates;
    final hidden = c.hiddenQuestionIds;
    final mastery = clinicalMasteryByQuestion(c.history);
    final idsByTheme = <String, Set<String>>{};
    for (final item in allClinical) {
      if (item['status'] != 'personal_use' || hidden.contains(item['id'])) {
        continue;
      }
      final id = item['id'] as String;
      final themes = <String>{
        if (item['clinicalTheme'] case final String theme) theme,
        ...List<String>.from(item['clinicalThemes'] ?? const []),
      };
      for (final theme in themes) {
        (idsByTheme[theme] ??= <String>{}).add(id);
      }
    }
    Map<ClinicalMastery, int> progressFor(Iterable<String> themes) {
      final ids = <String>{};
      for (final theme in themes) {
        ids.addAll(idsByTheme[theme] ?? const <String>{});
      }
      final counts = {for (final state in ClinicalMastery.values) state: 0};
      for (final id in ids) {
        final state = mastery[id] ?? ClinicalMastery.unpracticed;
        counts[state] = counts[state]! + 1;
      }
      return counts;
    }

    bool belongsToTheme(Map<String, dynamic> item, String theme) =>
        item['clinicalTheme'] == theme ||
        (item['clinicalThemes'] as List? ?? const []).contains(theme);
    final themeNames = {
      for (final theme in c.bank.clinicalThemes)
        theme['id'] as String:
            theme['name'] as String? ?? theme['id'] as String,
    };
    String themeName(String id) => themeNames[id] ?? _themeName(id);
    Map<String, dynamic>? studyCollection;
    if (widget.collectionId != null) {
      for (final item in c.bank.clinicalStudyCollections) {
        if (item['id'] == widget.collectionId) {
          studyCollection = item;
          break;
        }
      }
    }
    final studyTopics = List<Map<String, dynamic>>.from(
      studyCollection?['topics'] ?? const [],
    );
    final practiceThemes = <String>{...selectedThemes};
    if (studyCollection != null) {
      for (final topic in studyTopics) {
        if (selectedStudyTopics.contains(topic['id'])) {
          practiceThemes.addAll(
            List<String>.from(topic['themeIds'] ?? const []),
          );
        }
      }
    }
    Map<String, dynamic>? area;
    for (final item in c.bank.clinicalAreas) {
      if (item['id'] == widget.areaId) {
        area = item;
        break;
      }
    }
    final folders = c.bank.clinicalFolders.where((folder) {
      final ids = List<String>.from(area?['folderIds'] ?? const []);
      return widget.areaId == 'todo' || ids.contains(folder['id']);
    }).toList();
    final selectableTemplates = c.bank.templates
        .where(
          (item) =>
              item['moduleId'] == 'clinical' &&
              !hidden.contains(item['id']) &&
              practiceThemes.any((theme) => belongsToTheme(item, theme)),
        )
        .toList();
    final concepts = selectableTemplates
        .map((item) => item['conceptId'] as String)
        .toSet();

    final topics = selectableTemplates
        .map((item) => item['topic'] as String? ?? 'respiratorio')
        .toSet();
    final timedUnpracticed = sessionType == 'timed_unpracticed';
    final timed = sessionType == 'timed' || timedUnpracticed;
    final review = sessionType == 'errors';
    final unpracticed = sessionType == 'unpracticed' || timedUnpracticed;
    final filter = review
        ? 'errors'
        : unpracticed
        ? 'unpracticed'
        : null;
    final history = c.history
        .where((a) => a.question.moduleId == 'clinical')
        .toList();
    final availableCount = concepts.isEmpty
        ? 0
        : c.selector
              .candidates(
                history,
                topics: topics,
                concepts: concepts,
                performanceFilter: filter,
                moduleId: 'clinical',
              )
              .length;
    final activeClinical =
        c.session?.moduleId == 'clinical' && c.session?.completed == false;
    final chosenLimit = timed
        ? availableCount
        : availableCount.clamp(0, 10).toInt();

    final topicPanel = Panel(
      padding: const EdgeInsets.fromLTRB(
        FlowSpace.sm,
        FlowSpace.lg,
        FlowSpace.sm,
        FlowSpace.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: FlowSpace.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  studyCollection == null ? 'Carpetas' : 'Subtemas',
                  style: FlowType.title,
                ),
                if (studyCollection == null) ...[
                  const SizedBox(height: FlowSpace.xxs),
                  Text(
                    selectedThemes.isEmpty
                        ? 'Abre una carpeta y marca los temas que quieres practicar.'
                        : '${selectedThemes.length} ${selectedThemes.length == 1 ? 'tema elegido' : 'temas elegidos'}',
                    style: FlowType.caption.copyWith(
                      color: selectedThemes.isEmpty
                          ? FlowColors.mist
                          : FlowColors.ice,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xs),
          if (studyCollection != null) ...[
            const Text(
              'Estos accesos reúnen etiquetas clínicas existentes y conservan la clasificación original. Si una pregunta aparece en más de un subtema, se cuenta una sola vez en la sesión.',
            ),
            const SizedBox(height: AppSpace.sm),
            for (final topic in studyTopics)
              Builder(
                builder: (context) {
                  final ids = List<String>.from(
                    topic['themeIds'] ?? const [],
                  ).where(themeNames.containsKey).toSet();
                  final counts = progressFor(ids);
                  final topicId = topic['id'] as String;
                  return CheckboxListTile(
                    key: Key('clinical-study-topic-$topicId'),
                    contentPadding: const EdgeInsets.only(left: 8),
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: accentViolet,
                    value: selectedStudyTopics.contains(topicId),
                    onChanged: (selected) => setState(() {
                      if (selected == true) {
                        selectedStudyTopics.add(topicId);
                      } else {
                        selectedStudyTopics.remove(topicId);
                      }
                    }),
                    title: _ClinicalTopicTitle(
                      title: topic['name'] as String,
                      color: accentCyan,
                      counts: counts,
                    ),
                    subtitle: _ClinicalMasteryBar(counts: counts),
                  );
                },
              ),
          ],
          for (final folder in folders)
            Builder(
              builder: (context) {
                final folderThemes =
                    List<String>.from(
                        folder['themeIds'] ?? const [],
                      ).where(themeNames.containsKey).toList()
                      ..sort((a, b) => themeName(a).compareTo(themeName(b)));
                if (folderThemes.isEmpty) return const SizedBox.shrink();
                final selectedInFolder = folderThemes
                    .where(selectedThemes.contains)
                    .length;
                final folderProgress = progressFor(folderThemes);
                const folderColor = FlowColors.white;
                final subfolders = List<Map<String, dynamic>>.from(
                  folder['subfolders'] ?? const [],
                );
                final nestedThemes = subfolders
                    .expand(
                      (folder) =>
                          List<String>.from(folder['themeIds'] ?? const []),
                    )
                    .toSet();
                Widget themeTile(String theme, {double indent = 24}) {
                  final counts = progressFor([theme]);
                  return CheckboxListTile(
                    key: Key('clinical-theme-$theme'),
                    contentPadding: EdgeInsets.only(left: indent),
                    controlAffinity: ListTileControlAffinity.leading,
                    activeColor: accentViolet,
                    value: selectedThemes.contains(theme),
                    onChanged: (selected) => setState(() {
                      if (selected == true) {
                        selectedThemes.add(theme);
                      } else {
                        selectedThemes.remove(theme);
                      }
                    }),
                    title: _ClinicalTopicTitle(
                      title: themeName(theme),
                      color: folderColor,
                      counts: counts,
                    ),
                    subtitle: _ClinicalMasteryBar(counts: counts),
                  );
                }

                final hue = FlowColors.familyAt(folders.indexOf(folder));
                // A tight leading slot: the default left a wide empty gutter.
                return ListTileTheme.merge(
                  minLeadingWidth: 24,
                  horizontalTitleGap: 12,
                  child: ExpansionTile(
                    key: PageStorageKey('clinical-folder-${folder['id']}'),
                    initiallyExpanded: false,
                    shape: const Border(),
                    collapsedShape: const Border(),
                    tilePadding: const EdgeInsets.only(left: 8, right: 12),
                    // The folder's dot becomes a count once topics are picked.
                    leading: AnimatedContainer(
                      duration: FlowMotion.of(context, FlowMotion.standard),
                      curve: FlowMotion.settle,
                      width: selectedInFolder > 0 ? 24 : 12,
                      height: selectedInFolder > 0 ? 24 : 12,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: hue,
                        boxShadow: [
                          BoxShadow(
                            color: hue.withValues(alpha: .5),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                      child: selectedInFolder > 0
                          ? Text(
                              '$selectedInFolder',
                              style: const TextStyle(
                                fontFamily: 'Elemental',
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                color: FlowColors.abyss,
                              ),
                            )
                          : null,
                    ),
                    title: _ClinicalTopicTitle(
                      title: folder['name'] as String? ?? 'Temas',
                      counts: folderProgress,
                      color: folderColor,
                    ),
                    subtitle: _ClinicalMasteryBar(counts: folderProgress),
                    children: [
                      CheckboxListTile(
                        key: Key('clinical-folder-all-${folder['id']}'),
                        contentPadding: const EdgeInsets.only(left: 8),
                        controlAffinity: ListTileControlAffinity.leading,
                        activeColor: accentViolet,
                        value: selectedInFolder > 0,
                        onChanged: (value) => setState(() {
                          if (value != true) {
                            selectedThemes.removeAll(folderThemes);
                          } else {
                            selectedThemes.addAll(folderThemes);
                          }
                        }),
                        title: Text(
                          selectedInFolder == folderThemes.length
                              ? 'Seleccionar todos'
                              : 'Seleccionar todos ($selectedInFolder/${folderThemes.length})',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: FlowColors.mist,
                          ),
                        ),
                      ),
                      for (final theme in folderThemes.where(
                        (id) => !nestedThemes.contains(id),
                      ))
                        themeTile(theme),
                      for (final subfolder in subfolders)
                        Builder(
                          builder: (context) {
                            final ids =
                                List<String>.from(
                                  subfolder['themeIds'] ?? const [],
                                ).where(themeNames.containsKey).toList()..sort(
                                  (a, b) =>
                                      themeName(a).compareTo(themeName(b)),
                                );
                            final selected = ids
                                .where(selectedThemes.contains)
                                .length;
                            final counts = progressFor(ids);
                            return ExpansionTile(
                              key: PageStorageKey(
                                'clinical-folder-${subfolder['id']}',
                              ),
                              initiallyExpanded: false,
                              shape: const Border(),
                              collapsedShape: const Border(),
                              tilePadding: const EdgeInsets.only(
                                left: 32,
                                right: 16,
                              ),
                              leading: Icon(
                                Icons.folder_open_rounded,
                                size: 20,
                                color: hue,
                              ),
                              title: _ClinicalTopicTitle(
                                title: subfolder['name'] as String? ?? 'Temas',
                                color: folderColor,
                                counts: counts,
                              ),
                              subtitle: _ClinicalMasteryBar(counts: counts),
                              children: [
                                CheckboxListTile(
                                  key: Key(
                                    'clinical-folder-all-${subfolder['id']}',
                                  ),
                                  contentPadding: const EdgeInsets.only(
                                    left: 32,
                                  ),
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  activeColor: accentViolet,
                                  value: selected > 0,
                                  onChanged: (value) => setState(() {
                                    if (value != true) {
                                      selectedThemes.removeAll(ids);
                                    } else {
                                      selectedThemes.addAll(ids);
                                    }
                                  }),
                                  title: Text(
                                    selected == ids.length
                                        ? 'Seleccionar todos'
                                        : 'Seleccionar todos ($selected/${ids.length})',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: FlowColors.mist,
                                    ),
                                  ),
                                ),
                                for (final theme in ids)
                                  themeTile(theme, indent: 48),
                              ],
                            );
                          },
                        ),
                    ],
                  ),
                );
              },
            ),
        ],
      ),
    );
    final sessionPanel = FlowReadingSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Tipo de sesión', style: FlowType.title),
              const SizedBox(height: AppSpace.md),
              for (final (key, icon, title, description) in const [
                (
                  'ten',
                  Icons.bolt_rounded,
                  '10 preguntas',
                  'Una sesión corta con tus temas',
                ),
                (
                  'unpracticed',
                  Icons.fiber_new_outlined,
                  'Preguntas sin practicar',
                  'Solo lo que aún no has visto',
                ),
                (
                  'timed_unpracticed',
                  Icons.timer_outlined,
                  '10 minutos sin practicar',
                  'Preguntas nuevas contra reloj',
                ),
                (
                  'errors',
                  Icons.replay_rounded,
                  'Repaso adaptativo',
                  'Prioriza errores y lo pendiente',
                ),
                (
                  'timed',
                  Icons.hourglass_bottom_rounded,
                  '15 minutos de preguntas',
                  'Un bloque continuo con reloj',
                ),
              ]) ...[
                FlowOptionTile(
                  key: Key('clinical-session-$key'),
                  icon: icon,
                  title: title,
                  description: description,
                  selected: sessionType == key,
                  onTap: () => setState(() => sessionType = key),
                ),
                const SizedBox(height: AppSpace.sm),
              ],
            ],
          ),

          const SizedBox(height: AppSpace.lg),
          FilledButton.icon(
            key: const Key('clinical-start'),
            onPressed: c.busy || (!activeClinical && availableCount == 0)
                ? null
                : () => openSession(
                    context,
                    c,
                    moduleId: 'clinical',
                    topics: topics,
                    concepts: concepts,
                    performanceFilter: filter,
                    practiceDurationMs: timed
                        ? Duration(
                            minutes: timedUnpracticed ? 10 : 15,
                          ).inMilliseconds
                        : null,
                    sessionLimit: chosenLimit,
                  ),
            icon: Icon(
              activeClinical ? Icons.play_arrow_rounded : Icons.bolt_rounded,
            ),
            label: Text(
              activeClinical ? 'Continuar sesión pendiente' : 'Comenzar sesión',
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            availableCount == 0
                ? (practiceThemes.isNotEmpty && concepts.isEmpty
                      ? 'No hay preguntas disponibles en los temas seleccionados.'
                      : unpracticed && concepts.isNotEmpty
                      ? 'Ya practicaste todas las preguntas disponibles de estos temas.'
                      : review && concepts.isNotEmpty
                      ? 'Aún no tienes preguntas para repasar en estos temas.'
                      : 'Selecciona un tema con preguntas evaluables.')
                : (timedUnpracticed
                      ? '$availableCount preguntas sin practicar · el reloj se detiene durante la corrección y la pausa.'
                      : timed
                      ? 'El reloj se detiene durante la corrección y la pausa.'
                      : unpracticed
                      ? '$availableCount preguntas sin practicar · hasta $chosenLimit por sesión'
                      : 'Hasta $chosenLimit preguntas'),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
    return Theme(
      data: navigationTheme(accent: flowBlue),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
          if (constraints.maxWidth < 860 || textScale > 1.3) {
            return PageBody(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    topicPanel,
                    const SizedBox(height: AppSpace.lg),
                    sessionPanel,
                  ],
                ),
              ],
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.xl),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 7,
                      child: SingleChildScrollView(child: topicPanel),
                    ),
                    const SizedBox(width: AppSpace.xl),
                    Expanded(
                      flex: 4,
                      child: SingleChildScrollView(child: sessionPanel),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ClinicalTopicTitle extends StatelessWidget {
  final String title;
  final Map<ClinicalMastery, int> counts;
  final Color color;

  const _ClinicalTopicTitle({
    required this.title,
    required this.counts,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        title,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w800,
          fontSize: 15,
          height: 1.25,
        ),
      ),
      const SizedBox(height: FlowSpace.xxs),
      Text(
        '${_clinicalMasteryPercent(counts)} % · ${counts.values.fold(0, (sum, count) => sum + count)} preguntas',
        style: FlowType.caption,
      ),
    ],
  );
}

int _clinicalMasteryPercent(Map<ClinicalMastery, int> counts) {
  final total = counts.values.fold(0, (sum, count) => sum + count);
  if (total == 0) return 0;
  return ((counts[ClinicalMastery.learned]! +
              counts[ClinicalMastery.consolidated]!) *
          100 /
          total)
      .floor();
}

class _ClinicalMasteryBar extends StatelessWidget {
  final Map<ClinicalMastery, int> counts;

  const _ClinicalMasteryBar({required this.counts});

  @override
  Widget build(BuildContext context) {
    final total = counts.values.fold(0, (sum, count) => sum + count);
    const labels = {
      ClinicalMastery.learned: 'aprendidas',
      ClinicalMastery.consolidated: 'consolidadas',
      ClinicalMastery.learning: 'en aprendizaje',
      ClinicalMastery.unpracticed: 'sin practicar',
    };
    const colors = {
      ClinicalMastery.learned: FlowColors.success,
      ClinicalMastery.consolidated: FlowColors.amber,
      ClinicalMastery.learning: FlowColors.blueBright,
      ClinicalMastery.unpracticed: Color(0xFF1A2C52),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (total > 0)
                Expanded(
                  child: ExcludeSemantics(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: Row(
                          children: [
                            for (final state in labels.keys)
                              if (counts[state]! > 0)
                                Expanded(
                                  flex: counts[state]!,
                                  child: ColoredBox(
                                    color: colors[state]!,
                                    child: const SizedBox(height: 6),
                                  ),
                                ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          // The four-way breakdown only once there is something to break down.
          if (total > (counts[ClinicalMastery.unpracticed] ?? 0))
            Text(
              labels.entries
                  .where((entry) => counts[entry.key]! > 0)
                  .map((entry) => '${counts[entry.key]} ${entry.value}')
                  .join(' · '),
              style: FlowType.caption,
            ),
        ],
      ),
    );
  }
}

class LaboratoryScreen extends ConsumerStatefulWidget {
  const LaboratoryScreen({super.key});
  @override
  ConsumerState<LaboratoryScreen> createState() => _LaboratoryScreenState();
}

class _LaboratoryScreenState extends ConsumerState<LaboratoryScreen> {
  String? topic;
  final selectedTopics = <String>{};
  final selectedConcepts = <String>{};
  int? level;
  int clinicalPriorityLevel = ClinicalPriority.basic.value;
  String mode = 'quick';
  String manualFilter = 'all';
  bool showTopicOptions = false;

  @override
  void initState() {
    super.initState();
    clinicalPriorityLevel = ref
        .read(studyProvider)
        .preferredClinicalPriorityLevel;
  }

  String _conceptId(Map<String, dynamic> template) =>
      template['kind'] == 'clinical_pattern'
      ? 'pattern:${template['category']}'
      : template['kind'] == 'reference'
      ? (template['concept'] as String? ??
            'reference:${template['referenceId']}')
      : 'lab:${template['analyte']}';

  String _conceptLabel(StudyController c, Map<String, dynamic> template) {
    if (template['kind'] == 'clinical_pattern') {
      return template['category'] as String;
    }
    if (template['kind'] == 'reference') {
      final referenceId = template['referenceId'] as String?;
      final matches = referenceId == null
          ? const []
          : c.bank.referenceCatalog?.references
                    .where((item) => item.id == referenceId)
                    .toList() ??
                const [];
      return matches.isEmpty
          ? 'Referencia de laboratorio'
          : matches.first.displayName;
    }
    return c.bank.analyte(template['analyte'])['name'] as String;
  }

  String _levelConceptName(StudyController c, String conceptId) {
    if (conceptId.startsWith('lab:')) {
      return c.bank.analyte(conceptId.substring(4))['name'] as String;
    }
    if (conceptId.startsWith('pattern:')) return conceptId.substring(8);
    if (conceptId.startsWith('reference:')) {
      final id = conceptId.substring(10);
      final catalog = c.bank.referenceCatalog;
      final analyte = catalog?.analyte(id);
      if (analyte != null) return analyte.displayName;
      if (catalog != null) {
        for (final reference in catalog.references) {
          if (reference.id == id) return reference.displayName;
        }
      }
      return 'Referencia de laboratorio';
    }
    return conceptId;
  }

  String? _topicForTemplate(StudyController c, Map<String, dynamic> template) {
    if (template['kind'] == 'reference' ||
        template['kind'] == 'clinical_pattern') {
      return template['topic'] as String?;
    }
    final id = template['analyte'] as String?;
    return id == null ? null : c.bank.analyte(id)['topic'] as String?;
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(studyProvider);
    final topicFilter = selectedTopics.isEmpty ? null : selectedTopics;
    final levelProgress = c.levelProgressSnapshot(
      topics: topicFilter,
      conceptIds: selectedConcepts.isEmpty ? null : selectedConcepts,
      clinicalPriorityLevel: clinicalPriorityLevel,
    );
    final priorityCandidates = c.selector.candidates(
      c.history,
      clinicalPriorityLevel: clinicalPriorityLevel,
    );
    final availableTopics = topicNames.entries
        .where(
          (entry) => priorityCandidates.any(
            (template) => _topicForTemplate(c, template) == entry.key,
          ),
        )
        .toList();
    final conceptPool = mode == 'manual'
        ? c.selector.candidates(
            c.history,
            topic: selectedTopics.length == 1 ? selectedTopics.first : null,
            topics: topicFilter,
            level: level,
            performanceFilter: manualFilter,
            clinicalPriorityLevel: clinicalPriorityLevel,
          )
        : const <Map<String, dynamic>>[];
    final conceptOptions = <String, String>{};
    for (final template in conceptPool) {
      conceptOptions[_conceptId(template)] = _conceptLabel(c, template);
    }
    final availableCount = c.selector
        .candidates(
          c.history,
          topic: selectedTopics.length == 1 ? selectedTopics.first : null,
          topics: topicFilter,
          concepts: selectedConcepts.isEmpty ? null : selectedConcepts,
          level: level,
          zombie: mode == 'zombie',
          performanceFilter: mode == 'manual' ? manualFilter : null,
          clinicalPriorityLevel: clinicalPriorityLevel,
        )
        .length;
    final count = mode == 'manual' && selectedTopics.isEmpty
        ? 0
        : availableCount;
    return PageBody(
      children: [
        FlowReveal(
          child: FlowSurface(
            level: FlowLevel.hero,
            glow: FlowColors.violet,
            tint: FlowColors.plum,
            padding: const EdgeInsets.all(FlowSpace.xl),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _AccentGlyph(
                        icon: Icons.science_outlined,
                        accent: FlowColors.lilac,
                      ),
                      const SizedBox(height: FlowSpace.lg),
                      Text(
                        mode == 'manual'
                            ? 'Dirige tu repaso'
                            : '¿Qué quieres practicar?',
                        style: FlowType.headline.copyWith(fontSize: 24),
                      ),
                      const SizedBox(height: AppSpace.xs),
                      Text(
                        mode == 'manual'
                            ? 'Elige los temas y conceptos de esta sesión.'
                            : 'Practica valores de referencia e interpretación de resultados.',
                        style: FlowType.body,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: FlowSpace.md),
                FlowFigure(
                  value: '$count',
                  label: 'disponibles',
                  size: 36,
                  color: FlowColors.lilac,
                  crossAxisAlignment: CrossAxisAlignment.end,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FlowEyebrow('Prioridad clínica'),
              const SizedBox(height: FlowSpace.md),
              FlowSegmented<ClinicalPriority>(
                options: ClinicalPriority.values,
                selected: ClinicalPriority.fromValue(clinicalPriorityLevel),
                label: (priority) => priority.label,
                minSegment: 88,
                onChanged: (priority) {
                  setState(() {
                    clinicalPriorityLevel = priority.value;
                    final validTopics = c.selector
                        .candidates(
                          c.history,
                          clinicalPriorityLevel: clinicalPriorityLevel,
                        )
                        .map((template) => _topicForTemplate(c, template))
                        .toSet();
                    selectedTopics.removeWhere(
                      (item) => !validTopics.contains(item),
                    );
                    selectedConcepts.clear();
                    topic = selectedTopics.length == 1
                        ? selectedTopics.first
                        : null;
                  });
                  unawaited(c.rememberClinicalPriority(priority.value));
                },
              ),
              const SizedBox(height: FlowSpace.sm),
              const Text(
                'Intermedio incluye Básico; Avanzado incluye ambos grupos.',
                style: FlowType.caption,
              ),
              const SizedBox(height: FlowSpace.xl),
              // Wraps under large text instead of overflowing.
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: FlowSpace.sm,
                children: [
                  const FlowEyebrow('Laboratorios'),
                  if (selectedTopics.isEmpty && mode != 'manual')
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        foregroundColor: FlowColors.lilac,
                      ),
                      onPressed: () =>
                          setState(() => showTopicOptions = !showTopicOptions),
                      icon: Icon(
                        showTopicOptions
                            ? Icons.expand_less_rounded
                            : Icons.tune_rounded,
                        size: 18,
                      ),
                      label: Text(
                        showTopicOptions
                            ? 'Ocultar temas'
                            : 'Elegir un laboratorio',
                        style: const TextStyle(fontFamily: 'Elemental'),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: FlowSpace.sm),
              AnimatedSize(
                // Never zero: AnimatedSize relayouts itself when the duration is.
                duration: FlowMotion.reduced(context)
                    ? const Duration(milliseconds: 1)
                    : FlowMotion.emphasized,
                curve: FlowMotion.enter,
                alignment: Alignment.topLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: Text(
                        mode == 'manual'
                            ? 'Limpiar selección'
                            : 'Repaso recomendado',
                        style: const TextStyle(fontFamily: 'Elemental'),
                      ),
                      selected: selectedTopics.isEmpty,
                      onSelected: (_) => setState(() {
                        selectedTopics.clear();
                        selectedConcepts.clear();
                        topic = null;
                        showTopicOptions = false;
                      }),
                    ),
                    if (showTopicOptions ||
                        selectedTopics.isNotEmpty ||
                        mode == 'manual')
                      ...availableTopics.map(
                        (e) => ChoiceChip(
                          label: Text(e.value),
                          selected: selectedTopics.contains(e.key),
                          onSelected: (_) => setState(() {
                            showTopicOptions = true;
                            if (selectedTopics.contains(e.key)) {
                              selectedTopics.remove(e.key);
                            } else {
                              selectedTopics.add(e.key);
                            }
                            topic = selectedTopics.length == 1
                                ? selectedTopics.first
                                : null;
                            selectedConcepts.clear();
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: FlowSpace.xl),
              const FlowEyebrow('Nivel de práctica'),
              const SizedBox(height: FlowSpace.md),
              FlowSegmented<int>(
                options: const [-1, 0, 1, 2, 3, 4, 5, 6],
                selected: level ?? -1,
                label: (v) => v == -1 ? 'Auto' : 'N$v',
                minSegment: 34,
                onChanged: (v) => setState(() {
                  level = v == -1 ? null : v;
                  selectedConcepts.clear();
                }),
              ),
              const SizedBox(height: FlowSpace.sm),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: level == null
                          ? 'Adaptativo'
                          : 'N$level · ${levelNames[level!]}',
                      style: const TextStyle(
                        color: FlowColors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(
                      text:
                          ' · sugerido: nivel ${recommendedLevel(c.history, topic: topic)}',
                    ),
                  ],
                ),
                style: FlowType.caption,
              ),
              if (mode == 'manual' && conceptOptions.isNotEmpty) ...[
                const SizedBox(height: FlowSpace.xl),
                const FlowEyebrow('Conceptos'),
                const SizedBox(height: FlowSpace.md),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: conceptOptions.entries
                      .map(
                        (entry) => ChoiceChip(
                          label: Text(entry.value),
                          selected: selectedConcepts.contains(entry.key),
                          onSelected: (_) => setState(() {
                            if (selectedConcepts.contains(entry.key)) {
                              selectedConcepts.remove(entry.key);
                            } else {
                              selectedConcepts.add(entry.key);
                            }
                          }),
                        ),
                      )
                      .toList(),
                ),
              ],
              if (mode == 'manual') ...[
                const SizedBox(height: FlowSpace.xl),
                const FlowEyebrow('Priorizar'),
                const SizedBox(height: FlowSpace.md),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      [
                            ('all', 'Todos'),
                            ('learning', 'En aprendizaje'),
                            ('slow', 'Lentos'),
                            ('errors', 'Errores frecuentes'),
                          ]
                          .map(
                            (f) => ChoiceChip(
                              label: Text(f.$2),
                              selected: manualFilter == f.$1,
                              onSelected: (_) =>
                                  setState(() => manualFilter = f.$1),
                            ),
                          )
                          .toList(),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        LevelProgressBar(
          snapshot: levelProgress,
          onTap: () => showLevelProgressDetails(
            context,
            snapshot: levelProgress,
            policy: c.levelProgressPolicy,
            conceptName: (id) => _levelConceptName(c, id),
          ),
        ),
        const SizedBox(height: FlowSpace.xl),
        Text('Elige tu momento', style: FlowType.title),
        const SizedBox(height: FlowSpace.md),
        ...[
          (
            'quick',
            'Repaso rápido',
            '10 tareas · para un tiempo muerto',
            Icons.bolt_rounded,
          ),
          (
            'study',
            'Modo estudio',
            '30 tareas · para afianzar conceptos',
            Icons.menu_book_outlined,
          ),
          (
            'manual',
            'Repaso dirigido',
            '10 tareas · elige tema y nivel',
            Icons.tune_rounded,
          ),
          (
            'zombie',
            '¡Zombiecitos!',
            'Hasta 20 tareas · 3 vidas',
            Icons.sports_esports_outlined,
          ),
        ].map(
          (m) => Padding(
            padding: const EdgeInsets.only(bottom: FlowSpace.sm),
            child: FlowOptionTile(
              icon: m.$4,
              title: m.$2,
              description: m.$3,
              selected: mode == m.$1,
              onTap: () => setState(() => mode = m.$1),
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: count == 0 || c.busy
              ? null
              : () => openSession(
                  context,
                  c,
                  mode: mode,
                  topic: topic,
                  level: level,
                  topics: selectedTopics.isEmpty ? null : selectedTopics,
                  concepts: selectedConcepts.isEmpty ? null : selectedConcepts,
                  performanceFilter: mode == 'manual' ? manualFilter : null,
                  clinicalPriorityLevel: clinicalPriorityLevel,
                ),
          icon: const Icon(Icons.arrow_forward_rounded),
          label: Text(
            resumesPendingSession(c, 'laboratory', mode)
                ? 'Continuar sesión pendiente'
                : 'Comenzar sesión',
          ),
        ),
        const SizedBox(height: 12),
        Text(
          mode == 'manual' && selectedTopics.isEmpty
              ? 'Selecciona al menos un laboratorio para dirigir el repaso.'
              : count == 0
              ? 'No hay tareas disponibles para esta combinación. Prueba otro tema o nivel.'
              : '$count plantillas disponibles · progreso guardado en este dispositivo',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpace.xl),
      ],
    );
  }
}

class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});
  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  String origin = 'adaptive';
  @override
  Widget build(BuildContext context) {
    final c = ref.watch(studyProvider);
    final attempts = c.history.where((a) {
      return switch (origin) {
        'pharmacology' => a.question.moduleId == 'pharmacology',
        'clinical' => a.question.moduleId == 'clinical',
        'directed' =>
          a.question.moduleId == 'laboratory' && a.sessionOrigin == 'manual',
        'zombie' => a.mode == 'zombie',
        'all' => true,
        _ =>
          a.question.moduleId == 'laboratory' &&
              (a.mode == 'quick' || a.mode == 'study'),
      };
    }).toList();
    final correct = attempts.where((a) => a.correct).length;
    final time = medianTime(attempts);
    final performance = ConceptSkillPerformance.index(attempts);
    final retentionValues = performance.values.toList();
    final stateLabels = <PerformanceState, String>{
      PerformanceState.learning: 'En aprendizaje',
      PerformanceState.acquisition: 'En adquisición',
      PerformanceState.mastered: 'Dominado',
      PerformanceState.automated: 'Automatizado',
      PerformanceState.consolidated: 'Consolidado',
    };
    final stateColors = <PerformanceState, Color>{
      // Ordinal ramp: grey → lilac → blue → ice → green (final state only).
      PerformanceState.learning: FlowColors.slate,
      PerformanceState.acquisition: FlowColors.lilac,
      PerformanceState.mastered: FlowColors.blueBright,
      PerformanceState.automated: FlowColors.ice,
      PerformanceState.consolidated: FlowColors.success,
    };
    final stateCounts = <PerformanceState, int>{
      for (final state in PerformanceState.values)
        state: performance.values.where((p) => p.state == state).length,
    };
    final footprintCounts = <String, int>{};
    for (final item in performance.values) {
      for (final entry in item.errorFootprints.entries) {
        footprintCounts[entry.key] =
            (footprintCounts[entry.key] ?? 0) + entry.value;
      }
    }
    final footprintEntries = footprintCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final retentionConfirmed = retentionValues
        .where((p) => p.retention == RetentionState.confirmed)
        .length;
    final fluencyCandidates = attempts.where((a) => a.correct).toList();
    final fluent = fluencyCandidates
        .where(
          (a) =>
              a.elapsedMs != null &&
              a.elapsedMs! <= c.policy.targetMsFor(a.question.level),
        )
        .length;
    final achievementTitle = attempts.length >= 30
        ? 'Ritmo elemental'
        : attempts.length >= 10
        ? 'Primer flujo'
        : 'Tu primer logro';
    final achievementBody = attempts.isEmpty
        ? 'Completa una tarea para encender tu primer logro.'
        : '${attempts.length} tareas registradas. Cada respuesta suma una partícula a tu flujo.';
    return Theme(
      data: navigationTheme(),
      child: PageBody(
        children: [
          const Text('Progreso de aprendizaje', style: FlowType.headline),
          const SizedBox(height: FlowSpace.xs),
          const Text(
            'Revisa tus resultados por tipo de práctica.',
            style: FlowType.body,
          ),
          const SizedBox(height: FlowSpace.lg),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              children: [
                for (final (key, label) in const [
                  ('adaptive', 'Adaptativa'),
                  ('directed', 'Repaso dirigido'),
                  ('zombie', '¡Zombiecitos!'),
                  ('pharmacology', 'Fármacos'),
                  ('clinical', 'Clínica'),
                  ('all', 'Todo'),
                ]) ...[
                  ChoiceChip(
                    label: Text(label),
                    selected: origin == key,
                    onSelected: (_) {
                      FlowHaptics.select(FlowSound.select);
                      setState(() => origin = key);
                    },
                  ),
                  const SizedBox(width: FlowSpace.sm),
                ],
              ],
            ),
          ),
          const SizedBox(height: FlowSpace.lg),
          if (attempts.isEmpty)
            const FlowReveal(child: _ProgressEmpty())
          else ...[
            FlowReveal(
              child: FlowSurface(
                level: FlowLevel.hero,
                glow: FlowColors.blueBright,
                padding: const EdgeInsets.all(FlowSpace.xl),
                child: Wrap(
                  spacing: FlowSpace.xl,
                  runSpacing: FlowSpace.lg,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FlowResultRing(
                      key: ValueKey(origin),
                      correct: correct,
                      errors: attempts.length - correct,
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const FlowEyebrow('Precisión total'),
                        const SizedBox(height: FlowSpace.sm),
                        FlowFigure(
                          value: '${attempts.length}',
                          label: 'tareas registradas',
                          size: 36,
                        ),
                        const SizedBox(height: FlowSpace.md),
                        Wrap(
                          spacing: FlowSpace.sm,
                          runSpacing: FlowSpace.sm,
                          children: [
                            FlowChip(
                              '$correct correctas',
                              icon: Icons.check_rounded,
                              color: FlowColors.success,
                            ),
                            FlowChip(
                              '${attempts.length - correct} incorrectas',
                              icon: Icons.close_rounded,
                              color: FlowColors.danger,
                            ),
                          ],
                        ),
                      ],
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
                    Stat(
                      time == null ? '—' : '${time.toStringAsFixed(1)} s',
                      'mediana de aciertos',
                    ),
                    Stat(
                      fluencyCandidates.isEmpty
                          ? '—'
                          : '${(fluent / fluencyCandidates.length * 100).round()}%',
                      'fluidez en objetivo',
                    ),
                    Stat(
                      retentionValues.isEmpty
                          ? '—'
                          : '$retentionConfirmed/${retentionValues.length}',
                      'retención confirmada',
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: FlowSpace.md),
          FlowReveal(
            index: 2,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final pending = c.flags
                    .where((f) => f.status == 'pending')
                    .length;
                final links = [
                  (
                    Icons.insights_outlined,
                    'Informes de aprendizaje',
                    FlowColors.lilac,
                    () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LearningReportsScreen(),
                      ),
                    ),
                  ),
                  (
                    Icons.emoji_events_outlined,
                    'Mejores puntajes',
                    FlowColors.amber,
                    () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PersonalScoresScreen(),
                      ),
                    ),
                  ),
                  if (c.flags.isNotEmpty)
                    (
                      Icons.flag_outlined,
                      '$pending observaciones médicas pendientes',
                      FlowColors.peach,
                      () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ReviewFlagsScreen(),
                        ),
                      ),
                    ),
                ];
                final columns = constraints.maxWidth >= 520 ? links.length : 2;
                final width =
                    (constraints.maxWidth - FlowSpace.md * (columns - 1)) /
                    columns;
                return Wrap(
                  spacing: FlowSpace.md,
                  runSpacing: FlowSpace.md,
                  children: [
                    for (final (icon, label, accent, onTap) in links)
                      SizedBox(
                        width: width,
                        child: FlowSurface(
                          onTap: onTap,
                          semanticLabel: label,
                          child: ConstrainedBox(
                            // Two title lines, so side-by-side tiles match.
                            constraints: BoxConstraints(
                              minHeight:
                                  76 *
                                  MediaQuery.textScalerOf(context).scale(1),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(icon, color: accent),
                                    const Spacer(),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 18,
                                      color: accent.withValues(alpha: .7),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: FlowSpace.md),
                                Text(
                                  label,
                                  style: FlowType.title.copyWith(fontSize: 15),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: FlowSpace.md),
          const _QuietNote(
            icon: Icons.info_outline_rounded,
            text:
                'La precisión y la fluidez se muestran por separado. La retención solo se confirma con una recuperación correcta después de una pausa de al menos 7 días. Los intentos interrumpidos no cuentan para la velocidad.',
          ),
          const SizedBox(height: AppSpace.lg),
          if (footprintEntries.isNotEmpty)
            Panel(
              color: nightSurface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const FlowEyebrow('Aspectos para reforzar'),
                  const SizedBox(height: AppSpace.xs),
                  const Text(
                    'El número indica cuántas respuestas evaluables se asociaron a cada aspecto.',
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final entry in footprintEntries)
                        Tag(
                          entry.key == 'speed'
                              ? 'Aumentar velocidad · ${entry.value} ${entry.value == 1 ? 'respuesta' : 'respuestas'}'
                              : '${errorFootprintNames[entry.key] ?? entry.key} · ${entry.value} ${entry.value == 1 ? 'respuesta' : 'respuestas'}',
                          color: entry.key == 'speed' ? errorCoral : accentCyan,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          if (footprintEntries.isNotEmpty) const SizedBox(height: AppSpace.lg),
          Panel(
            color: nightSurface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const FlowEyebrow('Estado del conocimiento'),
                const SizedBox(height: AppSpace.xs),
                const Text(
                  'Cada concepto avanza por evidencia de precisión, variantes y sesiones separadas. No es una certificación clínica.',
                ),
                const SizedBox(height: AppSpace.lg),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final state in PerformanceState.values)
                      Tag(
                        '${stateCounts[state]} · ${stateLabels[state]}',
                        color: stateColors[state]!,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Panel(
            color: nightSurface,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const FlowMark(size: 64),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FlowEyebrow('Logros de flujo'),
                      const SizedBox(height: 4),
                      Text(
                        achievementTitle,
                        style: const TextStyle(
                          color: nightText,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(achievementBody),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xl),
          const Text('Por tema y nivel', style: FlowType.title),
          const SizedBox(height: AppSpace.lg),
          ...topicNames.entries.map((topic) {
            final list = attempts
                .where((a) => a.question.topic == topic.key)
                .toList();
            final hits = list.where((a) => a.correct).length;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            topic.value,
                            style: FlowType.title.copyWith(fontSize: 17),
                          ),
                        ),
                        Tag(
                          list.isEmpty
                              ? 'Por comenzar'
                              : '${(hits / list.length * 100).round()}%',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FlowMeter(value: list.isEmpty ? 0 : hits / list.length),
                    const SizedBox(height: AppSpace.lg),
                    ...List.generate(7, (i) {
                      final subset = list
                          .where((a) => a.question.level == i)
                          .toList();
                      final median = medianTime(subset);
                      final mastered = subset
                          .map(
                            (a) =>
                                '${a.question.conceptId}|${a.question.skillId}',
                          )
                          .map((key) => performance[key])
                          .whereType<ConceptSkillPerformance>()
                          .where(
                            (p) =>
                                p.state == PerformanceState.automated ||
                                p.state == PerformanceState.consolidated,
                          )
                          .length;
                      final retained = subset
                          .map(
                            (a) =>
                                '${a.question.conceptId}|${a.question.skillId}',
                          )
                          .map((key) => performance[key])
                          .whereType<ConceptSkillPerformance>()
                          .where((p) => p.retention == RetentionState.confirmed)
                          .length;
                      final tried = subset.isNotEmpty;
                      return Semantics(
                        container: true,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 7),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 34,
                                child: Text(
                                  'N$i',
                                  style: FlowType.caption.copyWith(
                                    fontWeight: FontWeight.w800,
                                    color: tried
                                        ? FlowColors.lilac
                                        : FlowColors.slate,
                                    height: 1.55,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      levelNames[i],
                                      style: TextStyle(
                                        fontFamily: 'Elemental',
                                        fontSize: 14,
                                        height: 1.35,
                                        color: tried
                                            ? FlowColors.white
                                            : FlowColors.mist,
                                      ),
                                    ),
                                    if (tried)
                                      Text(
                                        [
                                          median == null
                                              ? 'sin tiempo'
                                              : 'mediana ${median.toStringAsFixed(1)} s',
                                          if (mastered > 0)
                                            '$mastered automatizados',
                                          if (retained > 0)
                                            '$retained con retención confirmada',
                                        ].join(' · '),
                                        style: FlowType.caption,
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: FlowSpace.md),
                              Text(
                                tried
                                    ? '${subset.where((a) => a.correct).length}/${subset.length}'
                                    : 'Sin intentos',
                                style: tried
                                    ? FlowType.figure.copyWith(fontSize: 15)
                                    : FlowType.caption.copyWith(height: 1.55),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ),
              ),
            );
          }),
          if (attempts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Text(
                'Tu primer repaso inicia este recorrido. No necesitas completar una sesión para guardar progreso.',
              ),
            ),
        ],
      ),
    );
  }
}

class LearningReportsScreen extends ConsumerStatefulWidget {
  const LearningReportsScreen({super.key});
  @override
  ConsumerState<LearningReportsScreen> createState() =>
      _LearningReportsScreenState();
}

class _LearningReportsScreenState extends ConsumerState<LearningReportsScreen> {
  static const _exportChannel = MethodChannel('elementary/learning_reports');
  late Future<Map<String, dynamic>> _state;
  bool _busy = false;
  bool? _alertsEnabled;
  bool _changingAlerts = false;

  @override
  void initState() {
    super.initState();
    _state = _load();
    if (defaultTargetPlatform == TargetPlatform.android) {
      unawaited(_loadAlertPreference());
    }
  }

  Future<void> _loadAlertPreference() async {
    final enabled = await reportAlertFlag('enabled');
    if (mounted) setState(() => _alertsEnabled = enabled);
  }

  Future<void> _setAlerts(bool value) async {
    setState(() => _changingAlerts = true);
    final enabled = await reportAlertFlag('setEnabled', value);
    if (!mounted) return;
    setState(() {
      _alertsEnabled = enabled;
      _changingAlerts = false;
    });
    if (value && !enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Revisa el permiso de notificaciones en Ajustes de Android.',
          ),
        ),
      );
    }
  }

  Future<Map<String, dynamic>> _load() =>
      (ref.read(studyProvider).repository as AppDatabase).learningReportState();

  Future<void> _refresh() async {
    final next = _load();
    if (mounted) {
      setState(() => _state = next);
    } else {
      _state = next;
    }
    await _state;
  }

  Future<void> _togglePeriod(bool active) async {
    setState(() => _busy = true);
    final db = ref.read(studyProvider).repository as AppDatabase;
    if (active) {
      await db.stopLearningReportPeriod();
    } else {
      await db.startLearningReportPeriod();
    }
    await _refresh();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save(String filename, String mimeType, String content) async {
    try {
      setState(() => _busy = true);
      await _exportChannel.invokeMethod<String>('saveTextDocument', {
        'filename': filename,
        'mimeType': mimeType,
        'content': content,
      });
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo exportar: ${error.message ?? error.code}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _filename(String label, String extension) =>
      'elementary_clinica_${label.replaceAll(RegExp(r'[^a-zA-Z0-9_-]+'), '_')}.$extension';

  Future<void> _exportReport(Map<String, dynamic> json, String format) async {
    final report = ClinicalLearningReport.fromJson(json);
    final isJson = format == 'json';
    await _save(
      _filename(report.id, format),
      isJson ? 'application/json' : 'text/markdown',
      isJson
          ? const JsonEncoder.withIndent('  ').convert(report.toJson())
          : report.toMarkdown(),
    );
  }

  Future<void> _openLearningAnalysis() async {
    try {
      await _exportChannel.invokeMethod<void>('openLearningAnalysis');
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo abrir el enlace: ${error.message ?? error.code}',
            ),
          ),
        );
      }
    }
  }

  Future<void> _shareReport(Map<String, dynamic> json) async {
    final report = ClinicalLearningReport.fromJson(json);
    try {
      await _exportChannel.invokeMethod<void>(
        'shareLearningReport',
        report.toSharePayload(),
      );
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'No se pudo compartir el informe: ${error.message ?? error.code}',
            ),
          ),
        );
      }
    }
  }

  Future<void> _exportPeriod(String id, String format) async {
    final db = ref.read(studyProvider).repository as AppDatabase;
    final period = await db.learningPeriod(id);
    if (period == null) return;
    final reports = (period['reports'] as List).cast<Map>();
    final isJson = format == 'json';
    final content = isJson
        ? const JsonEncoder.withIndent(
            '  ',
          ).convert({'formatVersion': 1, 'period': period, 'reports': reports})
        : '# Período acumulativo de aprendizaje · Clínica\n\nInicio: ${period['startedAt'] ?? 'Sin dato'} · Cierre: ${period['endedAt'] ?? 'En curso'}\n\n${reports.map((r) => ClinicalLearningReport.fromJson(Map<String, dynamic>.from(r)).toMarkdown()).join('\n\n---\n\n')}';
    await _save(
      _filename(id, format),
      isJson ? 'application/json' : 'text/markdown',
      content,
    );
  }

  Widget _exportButtons(Future<void> Function(String) export) => Wrap(
    spacing: 8,
    children: [
      TextButton.icon(
        onPressed: _busy ? null : () => export('json'),
        icon: const Icon(Icons.data_object),
        label: const Text('JSON'),
      ),
      TextButton.icon(
        onPressed: _busy ? null : () => export('md'),
        icon: const Icon(Icons.description_outlined),
        label: const Text('Markdown'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => Theme(
    data: navigationTheme(accent: accentViolet),
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Informes de aprendizaje'),
        foregroundColor: nightText,
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _state,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'No se pudieron cargar los informes: ${snapshot.error}',
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final state = snapshot.data!;
          final reports = (state['reports'] as List).cast<Map>();
          final periods = (state['periods'] as List).cast<Map>();
          final active = state['accumulativeActive'] == true;
          final towardNext = (state['completedTowardNext'] as num? ?? 0)
              .toInt()
              .clamp(0, 10);
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              FlowSpace.lg,
              FlowSpace.sm,
              FlowSpace.lg,
              FlowSpace.xxl,
            ),
            children: [
              FlowReveal(
                child: FlowSurface(
                  level: FlowLevel.hero,
                  glow: FlowColors.violet,
                  padding: const EdgeInsets.all(FlowSpace.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FlowEyebrow('Práctica · Clínica'),
                      const SizedBox(height: FlowSpace.md),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          FlowFigure(
                            value: '$towardNext',
                            label: 'de 10 sesiones',
                            size: 44,
                          ),
                          const SizedBox(width: FlowSpace.lg),
                          const Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(bottom: 4),
                              child: Text(
                                'Cada diez sesiones clínicas completas se genera un informe nuevo.',
                                style: FlowType.caption,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: FlowSpace.lg),
                      FlowMeter(
                        value: towardNext / 10,
                        semanticsLabel:
                            '$towardNext de 10 sesiones para el próximo informe',
                      ),
                      if (_alertsEnabled case final enabled?) ...[
                        const SizedBox(height: FlowSpace.md),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text(
                            'Avisarme cuando esté listo el informe',
                            style: TextStyle(fontSize: 14),
                          ),
                          value: enabled,
                          onChanged: _changingAlerts ? null : _setAlerts,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: FlowSpace.md),
              FlowReveal(
                index: 1,
                child: FlowSurface(
                  level: FlowLevel.sunken,
                  padding: const EdgeInsets.all(FlowSpace.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            active
                                ? Icons.all_inclusive_rounded
                                : Icons.history_rounded,
                            size: 18,
                            color: active ? FlowColors.lilac : FlowColors.mist,
                          ),
                          const SizedBox(width: FlowSpace.sm),
                          Expanded(
                            child: Text(
                              active
                                  ? 'Modo acumulativo activo. Los informes nuevos se guardarán en el período abierto.'
                                  : 'Se conservan los dos informes más recientes.',
                              style: FlowType.caption,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: FlowSpace.md),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: _busy ? null : () => _togglePeriod(active),
                          child: Text(
                            active
                                ? 'Detener informe acumulativo'
                                : 'Iniciar informe acumulativo',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: FlowSpace.xl),
              const Text('Últimos informes', style: FlowType.title),
              const SizedBox(height: FlowSpace.md),
              if (reports.isEmpty)
                const _QuietNote(
                  icon: Icons.insights_rounded,
                  text:
                      'Aún no hay diez sesiones clínicas completas. El contador se inicia con las sesiones guardadas que contienen intentos.',
                )
              else
                for (final entry in reports) ...[
                  _reportCard(Map<String, dynamic>.from(entry)),
                  const SizedBox(height: FlowSpace.sm),
                  if (defaultTargetPlatform == TargetPlatform.android) ...[
                    Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _shareReport(
                                  Map<String, dynamic>.from(entry),
                                ),
                          icon: const Icon(Icons.share_outlined),
                          label: const Text('Compartir informe'),
                        ),
                        TextButton.icon(
                          onPressed: _busy ? null : _openLearningAnalysis,
                          icon: const Icon(Icons.open_in_new),
                          label: const Text('Abrir Análisis de aprendizaje'),
                        ),
                      ],
                    ),
                    const Text(
                      'Comparte los archivos JSON y Markdown o guárdalos para adjuntarlos en Análisis de aprendizaje.',
                      style: FlowType.caption,
                    ),
                  ],
                  _exportButtons(
                    (format) =>
                        _exportReport(Map<String, dynamic>.from(entry), format),
                  ),
                  const SizedBox(height: FlowSpace.lg),
                ],
              const SizedBox(height: FlowSpace.xl),
              const Text('Períodos acumulativos', style: FlowType.title),
              const SizedBox(height: FlowSpace.md),
              if (periods.isEmpty)
                const _QuietNote(
                  icon: Icons.all_inclusive_rounded,
                  text: 'Todavía no has guardado períodos acumulativos.',
                ),
              for (final period in periods) ...[
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              period['ended'] == true
                                  ? 'Período cerrado'
                                  : 'Período en curso',
                              style: FlowType.title.copyWith(fontSize: 16),
                            ),
                          ),
                          FlowChip(
                            '${(period['reportIds'] as List? ?? const []).length} informes',
                            color: period['ended'] == true
                                ? FlowColors.mist
                                : FlowColors.lilac,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _exportButtons(
                        (format) =>
                            _exportPeriod(period['id'].toString(), format),
                      ),
                      for (final reportId
                          in (period['reportIds'] as List? ?? const []))
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(
                            'Informe ${reportId.toString().replaceFirst('clinical-block-', '')}',
                          ),
                          children: [
                            _exportButtons((format) async {
                              final report =
                                  await (ref.read(studyProvider).repository
                                          as AppDatabase)
                                      .learningReport(reportId.toString());
                              if (report != null) {
                                await _exportReport(report, format);
                              }
                            }),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (_busy) const LinearProgressIndicator(),
            ],
          );
        },
      ),
    ),
  );

  // Stored as ISO timestamps; people read dd/mm/aaaa.
  String _day(Object? iso) {
    final date = DateTime.tryParse('$iso')?.toLocal();
    if (date == null) return '$iso';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(date.day)}/${two(date.month)}/${date.year}';
  }

  Widget _reportCard(Map<String, dynamic> report) {
    final metrics = Map<String, dynamic>.from(report['metrics'] as Map);
    final categories = report['byAnalysisCategory'] as Map? ?? const {};
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FlowFigureGroup(
            children: [
              FlowFigure(
                value: '${metrics['accuracyPercent']}%',
                label: 'aciertos',
                size: 32,
                color: FlowColors.success,
              ),
              FlowFigure(
                value: '${metrics['attempts']}',
                label: 'intentos',
                size: 32,
              ),
              FlowFigure(
                value: '${metrics['uniqueQuestions']}',
                label: 'preguntas únicas',
                size: 32,
              ),
            ],
          ),
          const SizedBox(height: FlowSpace.lg),
          Wrap(
            spacing: FlowSpace.sm,
            runSpacing: FlowSpace.sm,
            children: [
              FlowChip(
                '${metrics['correct']} correctas',
                icon: Icons.check_rounded,
                color: FlowColors.success,
              ),
              FlowChip(
                '${metrics['incorrect']} incorrectas',
                icon: Icons.close_rounded,
                color: FlowColors.danger,
              ),
              FlowChip(
                '${metrics['repeats']} repeticiones',
                color: FlowColors.mist,
              ),
              FlowChip(
                '${metrics['noRecall']} «No recuerdo»',
                color: FlowColors.mist,
              ),
              FlowChip(
                '${metrics['timeouts']} tiempos agotados',
                icon: Icons.timer_off_outlined,
                color: FlowColors.mist,
              ),
            ],
          ),
          const SizedBox(height: FlowSpace.md),
          Text(
            'Sesiones del ${_day(report['periodStart'])} al ${_day(report['periodEnd'])}',
            style: FlowType.caption,
          ),
          if (categories.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Rendimiento por categoría'),
              children: [
                for (final category in categories.entries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(category.key.toString()),
                    subtitle: Text(
                      '${category.value['correct']}/${category.value['attempts']} aciertos · '
                      '${category.value['incorrect']} errores',
                    ),
                    trailing: Text(
                      '${category.value['accuracyPercent']}%',
                      style: FlowType.figure.copyWith(fontSize: 18),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

/// A calm inline note for empty sections: icon and caption on a sunken well.
class _QuietNote extends StatelessWidget {
  const _QuietNote({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => FlowSurface(
    level: FlowLevel.sunken,
    padding: const EdgeInsets.all(FlowSpace.lg),
    child: Row(
      children: [
        Icon(icon, size: 20, color: FlowColors.slate),
        const SizedBox(width: FlowSpace.md),
        Expanded(child: Text(text, style: FlowType.caption)),
      ],
    ),
  );
}

class PersonalScoresScreen extends ConsumerWidget {
  const PersonalScoresScreen({super.key});

  String _date(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} · ${two(local.hour)}:${two(local.minute)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final records = [...ref.watch(studyProvider).personalScores];
    final groups = <String, List<PersonalScoreRecord>>{};
    for (final record in records) {
      groups.putIfAbsent(record.categoryKey, () => []).add(record);
    }
    return Theme(
      data: navigationTheme(accent: accentViolet),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Mejores puntajes'),
          foregroundColor: nightText,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              FlowSpace.lg,
              FlowSpace.sm,
              FlowSpace.lg,
              FlowSpace.xxl,
            ),
            children: [
              const Text(
                'Tus 10 mejores por nivel, modalidad y tamaño de sesión.',
                style: FlowType.body,
              ),
              const SizedBox(height: FlowSpace.lg),
              if (records.isEmpty)
                FlowReveal(
                  child: FlowSurface(
                    level: FlowLevel.hero,
                    glow: FlowColors.amber,
                    tint: Color.lerp(FlowColors.deep, FlowColors.amber, .06),
                    padding: const EdgeInsets.all(FlowSpace.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const _AccentGlyph(
                          icon: Icons.emoji_events_outlined,
                          accent: FlowColors.amber,
                        ),
                        const SizedBox(height: FlowSpace.lg),
                        Text(
                          'Tu primer récord te espera',
                          style: FlowType.headline.copyWith(fontSize: 24),
                        ),
                        const SizedBox(height: FlowSpace.xs),
                        const Text(
                          'Completa una sesión puntuable y tu marca aparecerá en este podio.',
                          style: FlowType.body,
                        ),
                        const SizedBox(height: FlowSpace.lg),
                        ExcludeSemantics(
                          child: Opacity(
                            opacity: .38,
                            child: Column(
                              children: [
                                for (var rank = 1; rank <= 3; rank++)
                                  _ScoreRow(rank: rank, score: null, date: '—'),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              for (final (index, group) in groups.entries.indexed) ...[
                FlowReveal(
                  index: index,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FlowEyebrow(_categoryLabel(group.value.first)),
                      const SizedBox(height: FlowSpace.md),
                      Panel(
                        child: Column(
                          children: [
                            for (var i = 0; i < group.value.length; i++)
                              _ScoreRow(
                                rank: i + 1,
                                score: group.value[i].score,
                                date: _date(group.value[i].completedAt),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: FlowSpace.xl),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _categoryLabel(PersonalScoreRecord r) {
    final mode = r.mode == 'zombie' ? '¡Zombiecitos!' : 'Práctica';
    return 'N${r.level} · $mode · ${r.questionLimit} preguntas';
  }
}

/// One leaderboard row: the podium ranks get a metal, the rest a quiet well.
class _ScoreRow extends StatelessWidget {
  const _ScoreRow({
    required this.rank,
    required this.score,
    required this.date,
  });
  final int rank;
  final int? score;
  final String date;

  @override
  Widget build(BuildContext context) {
    final medal = switch (rank) {
      1 => const [FlowColors.amber, FlowColors.peach],
      2 => const [FlowColors.ice, FlowColors.lilac],
      3 => const [FlowColors.peach, FlowColors.salmon],
      _ => null,
    };
    final lead = rank == 1;
    return Semantics(
      label: 'Puesto $rank: ${score ?? 0} puntos, $date',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: FlowSpace.sm),
        child: Row(
          children: [
            SizedBox(
              width: 40,
              child: Center(
                child: Container(
                  width: lead ? 40 : 32,
                  height: lead ? 40 : 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: medal == null ? FlowColors.raised : null,
                    gradient: medal == null
                        ? null
                        : LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: medal,
                          ),
                    boxShadow: lead
                        ? [
                            BoxShadow(
                              color: FlowColors.amber.withValues(alpha: .3),
                              blurRadius: 16,
                              spreadRadius: -4,
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      fontFamily: 'Elemental',
                      fontWeight: FontWeight.w900,
                      fontSize: lead ? 16 : 13,
                      color: medal == null ? FlowColors.mist : FlowColors.abyss,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: FlowSpace.lg),
            Expanded(child: Text(date, style: FlowType.caption)),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: score == null ? '—' : flowNumber(score!)),
                  const TextSpan(
                    text: ' pts',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: FlowColors.slate,
                      letterSpacing: 0,
                    ),
                  ),
                ],
              ),
              style: FlowType.figure.copyWith(
                fontSize: lead ? 24 : 18,
                color: lead ? FlowColors.amber : FlowColors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ReviewFlagsScreen extends ConsumerStatefulWidget {
  const ReviewFlagsScreen({super.key});
  @override
  ConsumerState<ReviewFlagsScreen> createState() => _ReviewFlagsScreenState();
}

/// Ajustes locales para calibrar el entrenamiento durante el piloto. No son
/// umbrales de competencia clínica y cada sesión conserva la versión usada.
class LearningSettingsScreen extends ConsumerStatefulWidget {
  const LearningSettingsScreen({super.key});

  @override
  ConsumerState<LearningSettingsScreen> createState() =>
      _LearningSettingsScreenState();
}

class _LearningSettingsScreenState
    extends ConsumerState<LearningSettingsScreen> {
  late LearningPolicy draft;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    draft = ref.read(studyProvider).policy;
  }

  Future<void> _save() async {
    setState(() => saving = true);
    final ok = await ref.read(studyProvider).updatePolicy(draft);
    if (!mounted) return;
    setState(() => saving = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Configuración guardada en este dispositivo.'),
        ),
      );
    }
  }

  void _reset() => setState(() => draft = LearningPolicy.defaults);

  @override
  Widget build(BuildContext context) {
    final spacingLabel = draft.spacingDays.join(' · ');
    return Theme(
      data: navigationTheme(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Ajustes'),
          actions: [
            IconButton(
              tooltip: 'Progreso detallado',
              icon: const Icon(Icons.insights_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => Theme(
                    data: navigationTheme(),
                    child: Scaffold(
                      // The screen opens with its own large title.
                      appBar: AppBar(foregroundColor: nightText),
                      body: const ProgressScreen(),
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Restablecer valores iniciales',
              onPressed: saving ? null : _reset,
              icon: const Icon(Icons.restart_alt_rounded),
            ),
          ],
        ),
        body: PageBody(
          children: [
            FlowReveal(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: FlowColors.blue.withValues(alpha: .14),
                      border: Border.all(
                        color: FlowColors.blue.withValues(alpha: .3),
                      ),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      color: FlowColors.ice,
                    ),
                  ),
                  const SizedBox(width: FlowSpace.lg),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FlowEyebrow('Repaso adaptativo'),
                        SizedBox(height: FlowSpace.sm),
                        Text(
                          'Configuración de aprendizaje',
                          style: FlowType.headline,
                        ),
                        SizedBox(height: FlowSpace.xs),
                        Text(
                          'Ajusta los criterios de dominio y los intervalos de repaso. Los cambios se guardan en este dispositivo.',
                          style: FlowType.body,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: FlowSpace.xl),
            FlowReveal(
              index: 1,
              child: _group('Dominio y automatización', [
                _setting(
                  title: 'Precisión mínima para considerar “dominado”',
                  child: _percentChoice(
                    draft.masteryAccuracyCutoff,
                    const [0.80, 0.85, 0.90, 0.95],
                    (value) =>
                        draft = draft.copyWith(masteryAccuracyCutoff: value),
                  ),
                ),
                _setting(
                  title: 'Precisión mínima para “automatizado”',
                  child: _percentChoice(
                    draft.automatedAccuracyCutoff,
                    const [0.90, 0.95, 0.98],
                    (value) =>
                        draft = draft.copyWith(automatedAccuracyCutoff: value),
                  ),
                ),
                _setting(
                  title: 'Aciertos dentro del objetivo de tiempo',
                  child: _percentChoice(
                    draft.automatedWithinTarget,
                    const [0.60, 0.80, 0.90],
                    (value) =>
                        draft = draft.copyWith(automatedWithinTarget: value),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: FlowSpace.lg),
            FlowReveal(
              index: 2,
              child: _group('Espaciamiento y evidencia', [
                _setting(
                  title: 'Secuencia de revisión (días)',
                  detail: spacingLabel,
                  child: FlowSegmented<String>(
                    options: const [
                      '1,3,7,14,30',
                      '1,2,4,7,14',
                      '1,3,10,21,45',
                    ],
                    selected: draft.spacingDays.join(','),
                    minSegment: 96,
                    // Tight: the spaced sequence is in the detail line above.
                    label: (value) => value.split(',').join('·'),
                    onChanged: (value) => setState(
                      () => draft = draft.copyWith(
                        spacingDays: value.split(',').map(int.parse).toList(),
                      ),
                    ),
                  ),
                ),
                _setting(
                  title: 'Días mínimos para confirmar retención',
                  child: FlowSegmented<int>(
                    options: const [3, 7, 14],
                    selected: draft.retentionGapDays,
                    label: (value) => '$value días',
                    onChanged: (value) => setState(
                      () => draft = draft.copyWith(retentionGapDays: value),
                    ),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: FlowSpace.md),
            Text(
              'Política ${draft.version} · las sesiones nuevas guardarán esta versión. Las sesiones ya iniciadas conservan su configuración original.',
              style: FlowType.caption,
            ),
            const SizedBox(height: FlowSpace.xl),
            FilledButton.icon(
              onPressed: saving ? null : _save,
              icon: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(saving ? 'Guardando…' : 'Guardar configuración'),
            ),
            // Sounds are an Android SoundPool; elsewhere the switch would do nothing.
            if (defaultTargetPlatform == TargetPlatform.android) ...[
              const SizedBox(height: FlowSpace.xxl),
              _group('Sonido', [
                SwitchListTile(
                  key: const Key('ui-sounds-switch'),
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: FlowSpace.sm,
                  ),
                  title: const Text(
                    'Sonidos de la interfaz',
                    style: TextStyle(
                      color: FlowColors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  subtitle: const Text(
                    'Toques suaves al elegir y al responder. Callan en modo silencio o vibración.',
                    style: FlowType.caption,
                  ),
                  value: FlowSounds.enabled,
                  onChanged: (on) {
                    setState(() => FlowSounds.enabled = on);
                    if (on) FlowSounds.play(FlowSound.select);
                    final repository = ref.read(studyProvider).repository;
                    if (repository is AppDatabase) {
                      unawaited(
                        repository.writeConfig('ui_sounds', on ? 'on' : 'off'),
                      );
                    }
                  },
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }

  Widget _group(String title, List<Widget> settings) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(
          left: FlowSpace.xs,
          bottom: FlowSpace.md,
        ),
        child: FlowEyebrow(title),
      ),
      Panel(
        padding: const EdgeInsets.symmetric(horizontal: FlowSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, setting) in settings.indexed) ...[
              if (i > 0) const Divider(height: 1),
              setting,
            ],
          ],
        ),
      ),
    ],
  );

  Widget _setting({
    required String title,
    String? detail,
    required Widget child,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: FlowSpace.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: FlowColors.white,
            fontWeight: FontWeight.w700,
            fontSize: 15,
          ),
        ),
        if (detail != null) ...[
          const SizedBox(height: FlowSpace.xxs),
          Text(detail, style: FlowType.caption),
        ],
        const SizedBox(height: FlowSpace.md),
        child,
      ],
    ),
  );

  Widget _percentChoice(
    double value,
    List<double> choices,
    void Function(double) apply,
  ) => FlowSegmented<double>(
    options: choices,
    selected: choices
        .where((choice) => (choice - value).abs() < .001)
        .firstOrNull,
    label: (choice) => '${(choice * 100).round()}%',
    onChanged: (choice) => setState(() => apply(choice)),
  );
}

class _ReviewFlagsScreenState extends ConsumerState<ReviewFlagsScreen> {
  String filter = 'pending';

  String _reasonLabel(String reason) => reason;

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(studyProvider);
    final flags = c.flags
        .where((flag) => filter == 'all' || flag.status == filter)
        .toList();
    return Theme(
      data: navigationTheme(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Pendientes de revisión médica')),
        body: PageBody(
          children: [
            const _QuietNote(
              icon: Icons.visibility_off_outlined,
              text:
                  'Las preguntas con reportes pendientes se ocultan de la práctica. Las correcciones de contenido en Clínica pueden reactivarlas automáticamente. También puedes marcar un reporte como resuelto.',
            ),
            const SizedBox(height: FlowSpace.lg),
            FlowSegmented<String>(
              options: const ['pending', 'resolved', 'all'],
              selected: filter,
              label: (value) {
                final count = value == 'all'
                    ? c.flags.length
                    : c.flags.where((flag) => flag.status == value).length;
                final name = switch (value) {
                  'pending' => 'Pendientes',
                  'resolved' => 'Resueltas',
                  _ => 'Todas',
                };
                return '$name · $count';
              },
              minSegment: 96,
              onChanged: (value) => setState(() => filter = value),
            ),
            const SizedBox(height: FlowSpace.lg),
            if (flags.isEmpty)
              const _QuietNote(
                icon: Icons.task_alt_rounded,
                text: 'No hay observaciones en este filtro.',
              )
            else
              for (final (index, flag) in flags.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: FlowSpace.md),
                  child: FlowReveal(
                    index: index.clamp(0, 6),
                    child: _FlagCard(
                      reason: _reasonLabel(flag.reason),
                      level: flag.level,
                      prompt: flag.prompt,
                      code: c.bank.questionCode(flag.taskId),
                      considered: flag.consideredAnswer,
                      userAnswer: flag.userAnswer,
                      note: flag.note,
                      pending: flag.status == 'pending',
                      onToggle: () => c.updateReviewFlagStatus(
                        flag,
                        flag.status == 'pending' ? 'resolved' : 'pending',
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

class _FlagCard extends StatelessWidget {
  const _FlagCard({
    required this.reason,
    required this.level,
    required this.prompt,
    required this.code,
    required this.considered,
    required this.userAnswer,
    required this.note,
    required this.pending,
    required this.onToggle,
  });
  final String reason, prompt, code, considered;
  final String? userAnswer, note;
  final int level;
  final bool pending;
  final Future<void> Function() onToggle;

  @override
  Widget build(BuildContext context) {
    final tone = pending ? FlowColors.amber : FlowColors.success;
    Widget answer(String label, String value, Color color) => Padding(
      padding: const EdgeInsets.only(top: FlowSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FlowEyebrow(label, color: color),
          const SizedBox(height: 2),
          Text(value, style: FlowType.body.copyWith(color: FlowColors.white)),
        ],
      ),
    );
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: tone.withValues(alpha: .14),
                  border: Border.all(color: tone.withValues(alpha: .45)),
                ),
                child: Icon(
                  pending ? Icons.flag_rounded : Icons.check_rounded,
                  size: 16,
                  color: tone,
                ),
              ),
              const SizedBox(width: FlowSpace.md),
              Expanded(
                child: Text(
                  reason,
                  style: FlowType.title.copyWith(fontSize: 16),
                ),
              ),
              Tag('N$level', color: FlowColors.mist),
            ],
          ),
          const SizedBox(height: FlowSpace.lg),
          Text(
            prompt,
            style: const TextStyle(
              fontFamily: 'Elemental',
              fontSize: 15,
              height: 1.35,
              fontWeight: FontWeight.w700,
              color: FlowColors.white,
            ),
          ),
          const SizedBox(height: FlowSpace.md),
          FlowSurface(
            level: FlowLevel.sunken,
            padding: const EdgeInsets.fromLTRB(
              FlowSpace.lg,
              FlowSpace.sm,
              FlowSpace.lg,
              FlowSpace.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                answer('Respuesta considerada', considered, FlowColors.success),
                if (userAnswer != null)
                  answer(
                    'Respuesta del usuario',
                    userAnswer!,
                    FlowColors.lilac,
                  ),
                if (note?.trim().isNotEmpty == true)
                  answer('Nota', note!, FlowColors.mist),
              ],
            ),
          ),
          const SizedBox(height: FlowSpace.xs),
          SelectableText(
            'Código: $code',
            style: const TextStyle(
              color: FlowColors.slate,
              fontSize: 11,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: FlowSpace.xs),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: onToggle,
              icon: Icon(
                pending ? Icons.check_rounded : Icons.undo_rounded,
                size: 18,
              ),
              label: Text(
                pending ? 'Marcar como resuelta' : 'Volver a pendientes',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
