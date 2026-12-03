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
import 'practice.dart';
import 'level_progress.dart';
import 'story_screens.dart';
import 'home_experience.dart';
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
  Future<void> pushPractice() => Navigator.of(
    context,
  ).push(flowRoute(context, (_) => const PracticeScreen()));
  if (c.session != null && !c.session!.completed) {
    final active = c.session!;
    if (active.moduleId == moduleId) {
      c.resume();
      await pushPractice();
      return;
    }
    final moduleName = switch (active.moduleId) {
      'clinical' => 'Clínica',
      'pharmacology' => 'Fármacos',
      _ => 'Laboratorio',
    };
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hay una sesión en curso'),
        content: Text(
          'Puedes continuar $moduleName o finalizar esa sesión para iniciar otra. Las respuestas guardadas se conservarán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'continue'),
            child: const Text('Continuar sesión'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'finish'),
            child: const Text('Finalizar y abrir'),
          ),
        ],
      ),
    );
    if (!context.mounted || action == null) return;
    if (action == 'continue') {
      c.resume();
      await pushPractice();
      return;
    }
    if (!await c.finish()) return;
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
    await pushPractice();
  }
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
                        await openSession(context, c);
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
          child: Wrap(
            spacing: 18,
            runSpacing: 20,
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
    final active = c.session;
    if (active != null && !active.completed) {
      if (active.moduleId == 'pharmacology') {
        c.resume();
        if (context.mounted) {
          await Navigator.of(
            context,
          ).push(flowRoute(context, (_) => const PracticeScreen()));
        }
        return;
      }
      final action = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Hay una sesión en curso'),
          content: Text(
            active.moduleId == 'laboratory'
                ? 'Puedes continuar Laboratorio o finalizar esa sesión para empezar Urgencias. Tus respuestas ya guardadas se conservarán.'
                : 'Puedes continuar la sesión actual o finalizarla antes de empezar Urgencias. Tus respuestas ya guardadas se conservarán.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'continue'),
              child: const Text('Continuar sesión'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'finish'),
              child: const Text('Finalizar y abrir'),
            ),
          ],
        ),
      );
      if (!context.mounted || action == null) return;
      if (action == 'continue') {
        c.resume();
        await Navigator.of(
          context,
        ).push(flowRoute(context, (_) => const PracticeScreen()));
        return;
      }
      if (!await c.finish()) return;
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
    final activeDose =
        activePharm && c.session?.question.skillId == 'dose_recognition';
    return Theme(
      data: navigationTheme(accent: accentViolet),
      child: PageBody(
        children: [
          Row(
            children: [
              const Icon(
                Icons.medication_rounded,
                color: accentViolet,
                size: 32,
              ),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  'Fármacos',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: accentViolet,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.xs),
          Text('Urgencias · Adultos · nombres genéricos'),
          const SizedBox(height: AppSpace.lg),
          FlowReadingSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reconocer el tratamiento',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpace.xs),
                const Text(
                  'Elige el medicamento indicado para cada situación de urgencia.',
                ),
                const SizedBox(height: AppSpace.lg),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Tag('${concepts.length} objetivos de práctica'),
                    Tag('${moduleAttempts.length} respuestas guardadas'),
                  ],
                ),
                const SizedBox(height: AppSpace.lg),
                Row(
                  children: [
                    Expanded(child: Stat(accuracy, 'aciertos completos')),
                    Expanded(child: Stat('$partial', 'parciales')),
                    Expanded(
                      child: Stat(
                        '${concepts.length - moduleAttempts.map((a) => a.question.conceptId).toSet().length}',
                        'sin practicar',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.lg),
                FilledButton.icon(
                  onPressed: c.busy || templates.isEmpty
                      ? null
                      : () => _open(context, c, concepts: treatmentConcepts),
                  icon: Icon(
                    activePharm ? Icons.play_arrow_rounded : Icons.bolt_rounded,
                  ),
                  label: Text(
                    activePharm
                        ? activeDose
                              ? 'Continuar práctica de dosis'
                              : 'Continuar Urgencias'
                        : 'Repasar tratamientos',
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Panel(
            color: nightSurface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reconocer dosis habituales',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpace.xs),
                const Text(
                  'Elige la pauta asociada a una indicación y vía concretas. Son dosis transcritas del material docente que aportaste para estudiar; confirma el protocolo local antes de aplicarlas. Aún no incluye cálculos ni preparación de infusiones.',
                ),
                const SizedBox(height: AppSpace.sm),
                FilledButton.tonalIcon(
                  onPressed: c.busy || doseTemplates.isEmpty
                      ? null
                      : () => _open(context, c, concepts: doseConcepts),
                  icon: const Icon(Icons.straighten_rounded),
                  label: Text(
                    activePharm
                        ? activeDose
                              ? 'Continuar práctica de dosis'
                              : 'Continuar sesión activa'
                        : 'Practicar dosis',
                  ),
                ),
                Text(
                  '${doseTemplates.length} pautas · selección múltiple no requerida',
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Panel(
            color: nightSurface,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Escribir dosis',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpace.xs),
                const Text(
                  'Ingresa el número o los límites del rango. La unidad y la vía quedan visibles. Las pautas vienen del material aportado; confirma el protocolo local antes de aplicarlas. No hay cálculos ni diluciones.',
                ),
                const SizedBox(height: AppSpace.sm),
                FilledButton.tonalIcon(
                  onPressed: c.busy || doseEntryTemplates.isEmpty
                      ? null
                      : () => _open(context, c, concepts: doseEntryConcepts),
                  icon: const Icon(Icons.keyboard_alt_outlined),
                  label: Text(
                    activePharm
                        ? 'Continuar sesión activa'
                        : 'Practicar con teclado numérico',
                  ),
                ),
                Text('${doseEntryTemplates.length} pautas escritas'),
              ],
            ),
          ),
          OutlinedButton.icon(
            onPressed: c.busy || !errorsAvailable
                ? null
                : () => _open(context, c, performanceFilter: 'errors'),
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Repasar errores y respuestas parciales'),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cómo se corrige',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: AppSpace.xs),
                const Text(
                  'En las tarjetas de selección múltiple, elegir una parte de las respuestas correctas suma crédito parcial. Marcar una opción incorrecta deja esa tarjeta sin crédito. Las dosis no se evalúan todavía.',
                ),
              ],
            ),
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
    final theme = Theme.of(context);
    final subjects = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Materias', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpace.sm),
        for (final area in areas)
          Card(
            child: ListTile(
              key: Key('clinical-area-${area['id']}'),
              leading: const Icon(
                Icons.folder_open_rounded,
                color: accentViolet,
              ),
              title: Text(area['name'] as String),
              subtitle: Text('${area['questionCount']} preguntas'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                flowRoute(
                  context,
                  (_) => _ClinicalRoute(
                    title: area['name'] as String,
                    areaId: area['id'] as String,
                  ),
                ),
              ),
            ),
          ),
        Card(
          color: nightElevated,
          child: ListTile(
            key: const Key('clinical-area-all'),
            leading: const Icon(
              Icons.all_inclusive_rounded,
              color: accentViolet,
            ),
            title: const Text('Toda la materia'),
            subtitle: Text(
              '${bank.clinicalEligibleQuestionIds.length} preguntas · carga todos los bancos',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              flowRoute(
                context,
                (_) => const _ClinicalRoute(
                  title: 'Toda la materia',
                  areaId: 'todo',
                ),
              ),
            ),
          ),
        ),
      ],
    );
    final review = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Repaso por ensayos', style: theme.textTheme.titleLarge),
        const SizedBox(height: AppSpace.sm),
        for (final collection in studyCollections)
          Card(
            child: ListTile(
              key: Key('clinical-study-collection-${collection['id']}'),
              leading: const Icon(
                Icons.auto_awesome_rounded,
                color: accentCyan,
              ),
              title: Text(collection['name'] as String),
              subtitle: Text(
                '${collection['questionCount'] ?? 0} preguntas · ${((collection['topics'] as List?) ?? const []).length} subtemas',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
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
            ),
          ),
      ],
    );
    return PageBody(
      children: [
        FlowReadingSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.medical_services_outlined, color: flowBlue),
              const SizedBox(height: AppSpace.sm),
              Text('Elige una materia', style: theme.textTheme.headlineMedium),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.xl),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            studyCollection == null ? 'Carpetas' : 'Subtemas',
            style: Theme.of(context).textTheme.titleMedium,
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
                final folderColor = switch (folder['id']) {
                  'respiratorio' => frenchBlue,
                  'endocrinologia' => const Color(0xFFD7AEFF),
                  'infeccioso' => const Color(0xFFFFD49A),
                  _ => nightText,
                };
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

                return ExpansionTile(
                  key: PageStorageKey('clinical-folder-${folder['id']}'),
                  initiallyExpanded: false,
                  leading: Icon(Icons.folder_open_rounded, color: folderColor),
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
                                (a, b) => themeName(a).compareTo(themeName(b)),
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
                            tilePadding: const EdgeInsets.only(
                              left: 32,
                              right: 16,
                            ),
                            leading: Icon(
                              Icons.folder_open_rounded,
                              color: folderColor,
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
                                contentPadding: const EdgeInsets.only(left: 32),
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
                                ),
                              ),
                              for (final theme in ids)
                                themeTile(theme, indent: 48),
                            ],
                          );
                        },
                      ),
                  ],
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
              Text(
                'Tipo de sesión',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpace.xs),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final choice in const {
                    'ten': '10 preguntas',
                    'unpracticed': 'Preguntas sin practicar',
                    'timed_unpracticed': '10 minutos sin practicar',
                    'errors': 'Repaso adaptativo',
                    'timed': '15 minutos de preguntas',
                  }.entries)
                    ChoiceChip(
                      key: Key('clinical-session-${choice.key}'),
                      label: Text(
                        choice.value,
                        style: const TextStyle(fontFamily: 'Elemental'),
                      ),
                      selected: sessionType == choice.key,
                      onSelected: (_) =>
                          setState(() => sessionType = choice.key),
                    ),
                ],
              ),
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
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Row(
          children: [
            Flexible(
              child: Text(
                title,
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: AppSpace.xl),
            Text(
              '${_clinicalMasteryPercent(counts)} %',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      const SizedBox(width: AppSpace.sm),
      Flexible(
        child: Text(
          '${counts.values.fold(0, (sum, count) => sum + count)} preguntas',
          textAlign: TextAlign.end,
          style: Theme.of(context).textTheme.bodySmall,
        ),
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
      ClinicalMastery.learned: successBright,
      ClinicalMastery.consolidated: Color(0xFFF4C65E),
      ClinicalMastery.learning: Color(0xFF8363AE),
      ClinicalMastery.unpracticed: Color(0xFF2B3953),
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
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              labels.entries
                  .map((entry) => '${counts[entry.key]} ${entry.value}')
                  .join(' · '),
              textAlign: TextAlign.end,
            ),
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
        FlowReadingSurface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.science_outlined, color: flowBlue),
              const SizedBox(height: AppSpace.md),
              Text(
                mode == 'manual'
                    ? 'Dirige tu repaso'
                    : '¿Qué quieres practicar?',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                mode == 'manual'
                    ? 'Elige los temas y conceptos de esta sesión.'
                    : 'Practica valores de referencia e interpretación de resultados.',
                style: AppType.context,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Prioridad de automatización clínica',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ClinicalPriority.values.map((priority) {
                  return ChoiceChip(
                    label: Text(
                      priority.label,
                      style: const TextStyle(fontFamily: 'Elemental'),
                    ),
                    selected: clinicalPriorityLevel == priority.value,
                    onSelected: (_) {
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
                  );
                }).toList(),
              ),
              const SizedBox(height: AppSpace.xs),
              const Text(
                'Intermedio incluye Básico; Avanzado incluye ambos grupos.',
              ),
              const SizedBox(height: 16),
              const Text(
                'Habilidad de práctica · N0–N6',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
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
              if (selectedTopics.isEmpty && mode != 'manual')
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () =>
                        setState(() => showTopicOptions = !showTopicOptions),
                    icon: const Icon(Icons.tune_rounded, size: 18),
                    label: Text(
                      showTopicOptions
                          ? 'Ocultar temas'
                          : 'Elegir un laboratorio',
                      style: const TextStyle(fontFamily: 'Elemental'),
                    ),
                  ),
                ),
              const SizedBox(height: AppSpace.xl),
              Text(
                'Nivel de práctica',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                initialValue: level ?? -1,
                isExpanded: true,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 16,
                  ),
                ),
                items: [
                  const DropdownMenuItem(
                    value: -1,
                    child: Text('Adaptativo · recomendado'),
                  ),
                  ...List.generate(
                    7,
                    (i) => DropdownMenuItem(
                      value: i,
                      child: Text('$i. ${levelNames[i]}'),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() {
                  level = v == -1 ? null : v;
                  selectedConcepts.clear();
                }),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                'Sugerido: nivel ${recommendedLevel(c.history, topic: topic)}. Puedes combinar varios temas en el repaso dirigido.',
              ),
              if (mode == 'manual' && conceptOptions.isNotEmpty) ...[
                const SizedBox(height: AppSpace.lg),
                const Text(
                  'Conceptos',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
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
                const SizedBox(height: AppSpace.lg),
                const Text(
                  'Priorizar',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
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
        const SizedBox(height: AppSpace.lg),
        Text('Elige tu momento', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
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
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: mode == m.$1 ? nightElevated : nightSurface,
              borderRadius: BorderRadius.circular(20),
              child: ListTile(
                minVerticalPadding: 14,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
                leading: Icon(m.$4, color: accentViolet),
                title: Text(
                  m.$2,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(m.$3),
                trailing: Icon(
                  mode == m.$1
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: accentViolet,
                ),
                onTap: () => setState(() => mode = m.$1),
              ),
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
            c.session != null && !c.session!.completed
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
      PerformanceState.learning: nightMuted,
      PerformanceState.acquisition: errorCoral,
      PerformanceState.mastered: accentCyan,
      PerformanceState.automated: successBright,
      PerformanceState.consolidated: accentViolet,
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
          FlowReadingSurface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.timeline_rounded, color: flowBlue),
                const SizedBox(height: AppSpace.md),
                Text(
                  'Progreso de aprendizaje',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: AppSpace.xs),
                const Text(
                  'Revisa tus resultados por tipo de práctica.',
                  style: AppType.context,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Panel(
            color: nightSurface,
            child: Row(
              children: [
                const Icon(Icons.insights_outlined, color: accentViolet),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Informes de aprendizaje',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const LearningReportsScreen(),
                    ),
                  ),
                  child: const Text(
                    'Ver',
                    style: TextStyle(fontFamily: 'Elemental'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text(
                  'Adaptativa',
                  style: TextStyle(fontFamily: 'Elemental'),
                ),
                selected: origin == 'adaptive',
                onSelected: (_) => setState(() => origin = 'adaptive'),
              ),
              ChoiceChip(
                label: const Text(
                  'Repaso dirigido',
                  style: TextStyle(fontFamily: 'Elemental'),
                ),
                selected: origin == 'directed',
                onSelected: (_) => setState(() => origin = 'directed'),
              ),
              ChoiceChip(
                label: const Text(
                  '¡Zombiecitos!',
                  style: TextStyle(fontFamily: 'Elemental'),
                ),
                selected: origin == 'zombie',
                onSelected: (_) => setState(() => origin = 'zombie'),
              ),
              ChoiceChip(
                label: const Text(
                  'Fármacos',
                  style: TextStyle(fontFamily: 'Elemental'),
                ),
                selected: origin == 'pharmacology',
                onSelected: (_) => setState(() => origin = 'pharmacology'),
              ),
              ChoiceChip(
                label: const Text(
                  'Clínica',
                  style: TextStyle(fontFamily: 'Elemental'),
                ),
                selected: origin == 'clinical',
                onSelected: (_) => setState(() => origin = 'clinical'),
              ),
              ChoiceChip(
                label: const Text(
                  'Todo',
                  style: TextStyle(fontFamily: 'Elemental'),
                ),
                selected: origin == 'all',
                onSelected: (_) => setState(() => origin = 'all'),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          Panel(
            color: nightSurface,
            child: Row(
              children: [
                const Icon(Icons.emoji_events_outlined, color: accentCyan),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Mejores puntajes',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PersonalScoresScreen(),
                    ),
                  ),
                  child: const Text(
                    'Ver',
                    style: TextStyle(fontFamily: 'Elemental'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          if (c.flags.isNotEmpty)
            Panel(
              color: nightSurface,
              child: Row(
                children: [
                  const Icon(Icons.flag_outlined, color: accentCyan),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '${c.flags.where((f) => f.status == 'pending').length} observaciones médicas pendientes',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const ReviewFlagsScreen(),
                      ),
                    ),
                    child: const Text(
                      'Ver',
                      style: TextStyle(fontFamily: 'Elemental'),
                    ),
                  ),
                ],
              ),
            ),
          if (c.flags.isNotEmpty) const SizedBox(height: AppSpace.lg),
          Panel(
            child: Wrap(
              spacing: 16,
              runSpacing: 18,
              children: [
                Stat('$correct', 'correctas'),
                Stat('${attempts.length - correct}', 'incorrectas'),
                Stat(
                  attempts.isEmpty
                      ? '—'
                      : '${(correct / attempts.length * 100).round()}%',
                  'precisión total',
                ),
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
          const SizedBox(height: 12),
          const Text(
            'La precisión y la fluidez se muestran por separado. La retención solo se confirma con una recuperación correcta después de una pausa de al menos 7 días. Los intentos interrumpidos no cuentan para la velocidad.',
          ),
          const SizedBox(height: AppSpace.lg),
          if (footprintEntries.isNotEmpty)
            Panel(
              color: nightSurface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ASPECTOS PARA REFORZAR',
                    style: TextStyle(
                      color: accentCyan,
                      fontSize: 11,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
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
                const Text(
                  'ESTADO DEL CONOCIMIENTO',
                  style: TextStyle(
                    color: accentCyan,
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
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
                      const Text(
                        'LOGROS DE FLUJO',
                        style: TextStyle(
                          color: accentCyan,
                          fontSize: 11,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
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
          const Text(
            'Por tema y nivel',
            style: TextStyle(
              color: nightText,
              fontSize: 21,
              fontWeight: FontWeight.w700,
            ),
          ),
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
                            style: const TextStyle(
                              color: nightText,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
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
                    LinearProgressIndicator(
                      value: list.isEmpty ? 0 : hits / list.length,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(6),
                    ),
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
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Wrap(
                          spacing: 12,
                          runSpacing: 4,
                          children: [
                            Text(
                              '$i. ${levelNames[i]}',
                              style: const TextStyle(color: nightText),
                            ),
                            Text(
                              subset.isEmpty
                                  ? 'Sin intentos'
                                  : '${subset.where((a) => a.correct).length}/${subset.length} aciertos · ${median == null ? '—' : '${median.toStringAsFixed(1)} s'}${mastered > 0 ? ' · $mastered automatizados' : ''}',
                            ),
                            if (retained > 0)
                              Text('· $retained con retención confirmada'),
                          ],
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
        backgroundColor: nightCanvas,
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
          return ListView(
            padding: const EdgeInsets.all(AppSpace.lg),
            children: [
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Práctica → Clínica',
                      style: TextStyle(
                        color: accentViolet,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${state['completedTowardNext']} de 10 sesiones clínicas completas para el próximo informe.',
                    ),
                    if (_alertsEnabled case final enabled?)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Avisarme cuando esté listo el informe',
                        ),
                        value: enabled,
                        onChanged: _changingAlerts ? null : _setAlerts,
                      ),
                    const SizedBox(height: 10),
                    Text(
                      active
                          ? 'Modo acumulativo activo. Los informes nuevos se guardarán en el período abierto.'
                          : 'Se conservan los dos informes más recientes.',
                    ),
                    const SizedBox(height: 8),
                    FilledButton.tonal(
                      onPressed: _busy ? null : () => _togglePeriod(active),
                      child: Text(
                        active
                            ? 'Detener informe acumulativo'
                            : 'Iniciar informe acumulativo',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.lg),
              Text(
                'Últimos informes',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (reports.isEmpty)
                const Panel(
                  child: Text(
                    'Aún no hay diez sesiones clínicas completas. El contador se inicia con las sesiones guardadas que contienen intentos.',
                  ),
                )
              else
                for (final entry in reports) ...[
                  _reportCard(Map<String, dynamic>.from(entry)),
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
                      style: TextStyle(fontSize: 12, color: nightMuted),
                    ),
                  ],
                  _exportButtons(
                    (format) =>
                        _exportReport(Map<String, dynamic>.from(entry), format),
                  ),
                ],
              const SizedBox(height: AppSpace.lg),
              Text(
                'Períodos acumulativos',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (periods.isEmpty)
                const Panel(
                  child: Text('Todavía no has guardado períodos acumulativos.'),
                ),
              for (final period in periods) ...[
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        period['ended'] == true
                            ? 'Período cerrado'
                            : 'Período en curso',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${(period['reportIds'] as List? ?? const []).length} informes',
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

  Widget _reportCard(Map<String, dynamic> report) {
    final metrics = Map<String, dynamic>.from(report['metrics'] as Map);
    final categories = report['byAnalysisCategory'] as Map? ?? const {};
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${metrics['attempts']} intentos · ${metrics['accuracyPercent']}% de aciertos',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          Text(
            '${metrics['correct']} correctas · ${metrics['incorrect']} incorrectas',
          ),
          Text(
            '${metrics['uniqueQuestions']} preguntas únicas · ${metrics['repeats']} repeticiones',
          ),
          Text(
            '${metrics['noRecall']} «No recuerdo» · ${metrics['timeouts']} tiempos agotados',
          ),
          Text(
            'Sesiones ${report['periodStart']} — ${report['periodEnd']}',
            style: const TextStyle(fontSize: 12, color: nightMuted),
          ),
          if (categories.isNotEmpty)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('Rendimiento por categoría'),
              children: [
                for (final category in categories.entries)
                  ListTile(
                    title: Text(category.key.toString()),
                    subtitle: Text(
                      '${category.value['correct']}/${category.value['attempts']} aciertos · '
                      '${category.value['incorrect']} errores · '
                      '${category.value['accuracyPercent']}%',
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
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
          backgroundColor: nightCanvas,
          foregroundColor: nightText,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpace.lg),
            children: [
              const Text(
                'Tus 10 mejores por nivel, modalidad y tamaño de sesión.',
              ),
              const SizedBox(height: 16),
              if (records.isEmpty)
                const Panel(
                  child: Text(
                    'Completa una sesión puntuable para crear tu primer récord.',
                  ),
                ),
              for (final group in groups.entries) ...[
                Text(
                  _categoryLabel(group.value.first),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Panel(
                  child: Column(
                    children: [
                      for (var i = 0; i < group.value.length; i++)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: nightElevated,
                            foregroundColor: accentViolet,
                            child: Text('${i + 1}'),
                          ),
                          title: Text(
                            '${group.value[i].score} puntos',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(_date(group.value[i].completedAt)),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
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
          title: const Text('Configuración de aprendizaje'),
          actions: [
            IconButton(
              tooltip: 'Progreso detallado',
              icon: const Icon(Icons.insights_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => Theme(
                    data: navigationTheme(),
                    child: Scaffold(
                      backgroundColor: nightCanvas,
                      appBar: AppBar(
                        title: const Text('Progreso'),
                        backgroundColor: nightCanvas,
                        foregroundColor: nightText,
                      ),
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
            FlowReadingSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.tune_rounded, color: flowBlue),
                  const SizedBox(height: AppSpace.sm),
                  Text(
                    'Repaso adaptativo',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: AppSpace.xs),
                  const Text(
                    'Ajusta los criterios de dominio y los intervalos de repaso. Los cambios se guardan en este dispositivo.',
                    style: AppType.context,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            _sectionTitle('Dominio y automatización'),
            _choicePanel(
              title: 'Precisión mínima para considerar “dominado”',
              value: draft.masteryAccuracyCutoff,
              choices: const [0.80, 0.85, 0.90, 0.95],
              label: (value) => '${(value * 100).round()}%',
              onChanged: (value) => setState(
                () => draft = draft.copyWith(masteryAccuracyCutoff: value),
              ),
            ),
            _choicePanel(
              title: 'Precisión mínima para “automatizado”',
              value: draft.automatedAccuracyCutoff,
              choices: const [0.90, 0.95, 0.98],
              label: (value) => '${(value * 100).round()}%',
              onChanged: (value) => setState(
                () => draft = draft.copyWith(automatedAccuracyCutoff: value),
              ),
            ),
            _choicePanel(
              title: 'Aciertos dentro del objetivo de tiempo',
              value: draft.automatedWithinTarget,
              choices: const [0.60, 0.80, 0.90],
              label: (value) => '${(value * 100).round()}%',
              onChanged: (value) => setState(
                () => draft = draft.copyWith(automatedWithinTarget: value),
              ),
            ),
            const SizedBox(height: 12),
            _sectionTitle('Espaciamiento y evidencia'),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Secuencia de revisión (días)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(spacingLabel, style: const TextStyle(color: nightMuted)),
                  const SizedBox(height: AppSpace.sm),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _spacingChoice(const [1, 3, 7, 14, 30]),
                      _spacingChoice(const [1, 2, 4, 7, 14]),
                      _spacingChoice(const [1, 3, 10, 21, 45]),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _choicePanel(
              title: 'Días mínimos para confirmar retención',
              value: draft.retentionGapDays.toDouble(),
              choices: const [3, 7, 14],
              label: (value) => '${value.round()} días',
              onChanged: (value) => setState(
                () => draft = draft.copyWith(retentionGapDays: value.round()),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Política ${draft.version} · las sesiones nuevas guardarán esta versión. Las sesiones ya iniciadas conservan su configuración original.',
              style: const TextStyle(fontSize: 12, color: nightMuted),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: saving ? null : _save,
              icon: saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(saving ? 'Guardando…' : 'Guardar configuración'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      title,
      style: const TextStyle(
        color: nightText,
        fontSize: 21,
        fontWeight: FontWeight.w700,
      ),
    ),
  );

  Widget _choicePanel({
    required String title,
    required double value,
    required List<num> choices,
    required String Function(double) label,
    required ValueChanged<double> onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final choice in choices)
                ChoiceChip(
                  label: Text(
                    label(choice.toDouble()),
                    style: const TextStyle(fontFamily: 'Elemental'),
                  ),
                  selected: (choice.toDouble() - value).abs() < .001,
                  onSelected: (_) => onChanged(choice.toDouble()),
                ),
            ],
          ),
        ],
      ),
    ),
  );

  Widget _spacingChoice(List<int> values) => ChoiceChip(
    label: Text(values.join(' · ')),
    selected: draft.spacingDays.join(',') == values.join(','),
    onSelected: (_) =>
        setState(() => draft = draft.copyWith(spacingDays: values)),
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
            const Text(
              'Las preguntas con reportes pendientes se ocultan de la práctica. Las correcciones de contenido en Clínica pueden reactivarlas automáticamente. También puedes marcar un reporte como resuelto.',
            ),
            const SizedBox(height: AppSpace.lg),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Pendientes'),
                  selected: filter == 'pending',
                  onSelected: (_) => setState(() => filter = 'pending'),
                ),
                ChoiceChip(
                  label: const Text('Resueltas'),
                  selected: filter == 'resolved',
                  onSelected: (_) => setState(() => filter = 'resolved'),
                ),
                ChoiceChip(
                  label: const Text('Todas'),
                  selected: filter == 'all',
                  onSelected: (_) => setState(() => filter = 'all'),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            if (flags.isEmpty)
              const Panel(child: Text('No hay observaciones en este filtro.'))
            else
              ...flags.map(
                (flag) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.flag_outlined, color: nightText),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _reasonLabel(flag.reason),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Tag('N${flag.level}', color: nightMuted),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          flag.prompt,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          'Código: ${c.bank.questionCode(flag.taskId)}',
                          style: const TextStyle(
                            color: nightMuted,
                            fontSize: 11,
                            fontFamily: 'monospace',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text('Respuesta considerada: ${flag.consideredAnswer}'),
                        if (flag.userAnswer != null)
                          Text('Respuesta del usuario: ${flag.userAnswer}'),
                        if (flag.note?.trim().isNotEmpty == true) ...[
                          const SizedBox(height: AppSpace.xs),
                          Text('Nota: ${flag.note}'),
                        ],
                        const SizedBox(height: AppSpace.lg),
                        OutlinedButton.icon(
                          onPressed: () async {
                            await c.updateReviewFlagStatus(
                              flag,
                              flag.status == 'pending' ? 'resolved' : 'pending',
                            );
                          },
                          icon: Icon(
                            flag.status == 'pending'
                                ? Icons.check_rounded
                                : Icons.undo_rounded,
                          ),
                          label: Text(
                            flag.status == 'pending'
                                ? 'Marcar como resuelta'
                                : 'Volver a pendientes',
                          ),
                        ),
                      ],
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
