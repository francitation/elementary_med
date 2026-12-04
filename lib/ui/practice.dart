import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/controller.dart';
import '../domain/models.dart';
import '../domain/pharmacology_rationales.dart';
import '../domain/learning_levels.dart';
import '../domain/clinical_priority.dart';
import '../domain/clinical_mastery.dart';
import '../domain/story_mode.dart';
import 'flow_answer.dart';
import 'theme.dart';
import 'zombie_lane.dart';
import 'shell.dart';
import 'story_screens.dart';
import 'question_ink.dart';
import 'pomodoro_controls.dart';

class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({super.key});
  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen>
    with WidgetsBindingObserver {
  Timer? ticker, feedback;
  final _clockTick = ValueNotifier<int>(0);
  String? feedbackId;
  bool navigating = false;
  final lowerController = TextEditingController();
  final upperController = TextEditingController();
  final questionScrollController = ScrollController();
  String? rangeQuestionId;
  String? visibleQuestionId;
  QuestionInk? _questionInk;
  // Attempts already acknowledged with haptics; null until the first build.
  int? _hapticAttempts;
  String? _inkQuestionId;
  bool _keepInkActive = false;
  static const _audio = MethodChannel('elementary/practice_audio');
  static bool _audioEnabled = true;
  bool _effectsActive = false;
  String? _lastAudioAttempt;
  String? _initialMasteryAttempt;

  Future<void> _audioCommand(String method) async {
    try {
      await _audio.invokeMethod<void>(method);
    } on MissingPluginException {
      // Sound effects are available on Android.
    } on PlatformException {
      // Audio must not interrupt practice.
    }
  }

  void _syncAudio(
    StudyController controller,
    StudySession session,
    ClinicalMastery? achievement,
  ) {
    final active =
        _audioEnabled &&
        session.purpose == 'practice' &&
        !controller.paused &&
        !session.completed &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
        ModalRoute.isCurrentOf(context) != false;
    if (_effectsActive && !active) unawaited(_audioCommand('stop'));
    _effectsActive = active;
    final attempt = session.attempts.lastOrNull;
    if (attempt == null || attempt.id == _lastAudioAttempt) return;
    _lastAudioAttempt = attempt.id;
    if (active && session.answered) {
      if (achievement != null) unawaited(_audioCommand('mastery'));
      final streak = session.streak;
      if (streak == 3) unawaited(_audioCommand('fanfare_f'));
      if (streak == 6) unawaited(_audioCommand('fanfare_g'));
      if (streak == 9) unawaited(_audioCommand('fanfare_a'));
    }
  }

  QuestionInk? _inkFor(StudyController controller) {
    final session = controller.session;
    final questionId =
        session != null &&
            session.moduleId == 'clinical' &&
            session.purpose == 'practice' &&
            !session.answered &&
            !session.completed
        ? session.question.id
        : null;
    if (questionId != _inkQuestionId) {
      final previous = _questionInk;
      _inkQuestionId = questionId;
      _questionInk = questionId == null
          ? null
          : QuestionInk(expanded: _keepInkActive);
      if (previous != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      }
    }
    return _questionInk;
  }

  Widget _inkRegion(StudyController controller, String region, Widget child) {
    final ink = _inkFor(controller);
    return ink == null
        ? child
        : InkRegion(
            ink: ink,
            region: region,
            inkBehindChild: region.startsWith('prompt'),
            child: child,
          );
  }

  String _countdown(int milliseconds) {
    final seconds = (milliseconds / 1000).ceil();
    final minutesText = (seconds ~/ 60).toString().padLeft(2, '0');
    final secondsText = (seconds % 60).toString().padLeft(2, '0');
    return '$minutesText:$secondsText';
  }

  @override
  void initState() {
    super.initState();
    _lastAudioAttempt = ref
        .read(studyProvider)
        .session
        ?.attempts
        .lastOrNull
        ?.id;
    _initialMasteryAttempt = _lastAudioAttempt;
    WidgetsBinding.instance.addObserver(this);
    ticker = Timer.periodic(const Duration(milliseconds: 50), (_) {
      final c = ref.read(studyProvider);
      final activeSession = c.session;
      if (!mounted || activeSession == null) return;
      c.checkTimeout();
      c.tickStory();
      final currentSession = c.session;
      if (mounted &&
          currentSession != null &&
          !c.paused &&
          !currentSession.answered) {
        if (currentSession.moduleId == 'clinical' &&
            currentSession.purpose == 'practice') {
          _clockTick.value++;
        } else {
          setState(() {});
        }
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      if (_effectsActive) {
        _effectsActive = false;
        unawaited(_audioCommand('stop'));
      }
      _questionInk?.cancelActiveStroke();
      feedback?.cancel();
      feedbackId = null;
      ref.read(studyProvider).pause();
    }
  }

  @override
  void dispose() {
    if (_effectsActive) unawaited(_audioCommand('stop'));
    ticker?.cancel();
    _clockTick.dispose();
    feedback?.cancel();
    lowerController.dispose();
    upperController.dispose();
    questionScrollController.dispose();
    _questionInk?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _schedule(StudyController c) {
    final session = c.session;
    if (session == null) return;
    if (visibleQuestionId != session.question.id) {
      visibleQuestionId = session.question.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && questionScrollController.hasClients) {
          questionScrollController.jumpTo(0);
        }
      });
    }
    if (session.completed && !navigating) {
      navigating = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (session.purpose == 'story') {
          while (mounted && c.storyAttackEvents.isNotEmpty) {
            await Future<void>.delayed(const Duration(milliseconds: 24));
          }
        }
        final completed = c.session;
        if (mounted && completed != null) {
          if (completed.purpose == 'practice' &&
              completed.completionReason == 'natural' &&
              _audioEnabled &&
              !c.paused &&
              WidgetsBinding.instance.lifecycleState ==
                  AppLifecycleState.resumed &&
              ModalRoute.isCurrentOf(context) != false) {
            unawaited(_audioCommand('session_complete'));
          }
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => completed.purpose == 'story'
                  ? StoryResultScreen(session: completed)
                  : SummaryScreen(session: completed),
            ),
          );
        }
      });
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && c.session != null) c.questionVisible();
    });
    final s = session;
    if (s.moduleId != 'pharmacology' &&
        s.moduleId != 'clinical' &&
        s.answered &&
        s.phase != 'confidence' &&
        s.attempts.last.correct &&
        !c.paused &&
        !c.busy &&
        c.error == null &&
        feedbackId != s.question.id) {
      feedbackId = s.question.id;
      feedback = Timer(const Duration(seconds: 4), () {
        if (mounted && !c.paused) c.advance();
      });
    }
  }

  /// Long option sets read a step smaller so more of them fit at once.
  TextStyle _answerStyle(Question q) =>
      q.options.fold<int>(0, (sum, o) => sum + o.length) > 260
      ? AppType.answer.copyWith(fontSize: 14, height: 1.25)
      : AppType.answer;

  Widget _answerButton(StudyController c, String value, int index) {
    final session = c.session;
    final clinicalFeedback =
        session != null && session.moduleId == 'clinical' && session.answered;
    final isCorrect =
        session != null &&
        clinicalFeedback &&
        session.question.correctAnswers.contains(value);
    final isChosenIncorrectly =
        session != null &&
        clinicalFeedback &&
        session.attempts.last.selectedOptions.contains(value) &&
        !isCorrect;
    final button = FlowAnswerTile(
      buttonKey: ValueKey('answer-$index'),
      letter: String.fromCharCode(65 + index),
      label: value,
      textStyle: _answerStyle(session!.question),
      state: isCorrect
          ? FlowAnswerState.correct
          : isChosenIncorrectly
          ? FlowAnswerState.chosenWrong
          : clinicalFeedback
          ? FlowAnswerState.settled
          : FlowAnswerState.idle,
      onPressed: !c.canAnswer ? null : () => c.answer(value),
    );
    return _inkRegion(c, 'option-$index', button);
  }

  Widget _sessionHeader(StudyController c, StudySession s) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 2, 2, 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              s.purpose == 'story'
                  ? 'ETAPA ${StoryWorldCatalog.world1.stages.firstWhere((stage) => stage.id == s.storyStageId).number} · ${s.attempts.length} RESPUESTAS'
                  // A timed session ends with the clock; its limit is only the pool size.
                  : 'TAREA ${(s.answered ? s.attempts.length : s.attempts.length + 1).clamp(1, s.limit)}${s.remainingPracticeMs != null ? '' : ' / ${s.limit}'}',
              style: FlowType.eyebrow,
            ),
            if (s.moduleId != 'pharmacology') ...[
              const Spacer(),
              Row(
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    color: s.streak > 0 ? errorCoral : nightMuted,
                    size: 18,
                  ),
                  Text(' ${s.streak}'),
                ],
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpace.xs),
        if (s.purpose == 'story')
          FlowMeter(
            value: _storyWaveProgress(s),
            colors: const [FlowColors.salmon, FlowColors.amber],
            semanticsLabel: 'Avance de la oleada',
          )
        else if (s.remainingPracticeMs == null)
          FlowSessionTrack(
            results: [for (final a in s.attempts) a.correct],
            total: math.max(s.limit, s.attempts.length),
            answered: s.answered,
          ),
        if (s.remainingPracticeMs != null) ...[
          const SizedBox(height: AppSpace.sm),
          ValueListenableBuilder<int>(
            valueListenable: _clockTick,
            builder: (context, _, _) => FlowTimeBar(
              remaining: c.practiceRemainingMs ?? 0,
              total: Duration(
                minutes: s.performanceFilter == 'unpracticed' ? 10 : 15,
              ).inMilliseconds,
              label: 'Tiempo restante de Práctica',
            ),
          ),
        ],
        if (s.moduleId != 'pharmacology') ...[
          const SizedBox(height: AppSpace.xs),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 2,
            children: [
              _sessionTally(
                icon: Icons.check_rounded,
                label:
                    '${s.correct} ${s.correct == 1 ? 'correcta' : 'correctas'}',
                color: s.correct > 0 ? successBright : nightMuted,
              ),
              _sessionTally(
                icon: Icons.close_rounded,
                label:
                    '${s.errors} ${s.errors == 1 ? 'incorrecta' : 'incorrectas'}',
                color: s.errors > 0 ? errorCoral : nightMuted,
              ),
              ValueListenableBuilder<int>(
                valueListenable: _clockTick,
                builder: (context, _, _) => Text(
                  switch (c.practiceRemainingMs) {
                    final int remaining => _countdown(remaining),
                    null => '${(c.clock.activeMs / 1000).toStringAsFixed(1)} s',
                  },
                  style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ],
          ),
        ],
        if (s.scoreEnabled) ...[
          const SizedBox(height: 2),
          Text(
            'Score ${s.sessionScore} · Racha ${s.currentScoreStreak}',
            style: const TextStyle(
              color: accentViolet,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ],
    ),
  );

  Widget _sessionTally({
    required IconData icon,
    required String label,
    required Color color,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: color),
      const SizedBox(width: AppSpace.xs),
      Flexible(
        child: Text(
          label,
          style: TextStyle(color: color, fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );

  double _storyWaveProgress(StudySession session) {
    final stage = StoryWorldCatalog.world1.stages.firstWhere(
      (item) => item.id == session.storyStageId,
    );
    final total = stage.waveSize + session.errors;
    final alive =
        (session.storyCombat?.pendingSpawns ?? 0) +
        (session.storyCombat?.zombies.length ?? 0);
    return ((total - alive) / total).clamp(0, 1);
  }

  Widget _storyPracticeLayout(
    BuildContext context,
    StudyController c,
    StudySession s,
    Question q,
  ) {
    final stage = StoryWorldCatalog.world1.stages.firstWhere(
      (item) => item.id == s.storyStageId,
    );
    final combat = s.storyCombat!;
    final remaining = combat.pendingSpawns + combat.zombies.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 38,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  for (var i = 0; i < 3; i++)
                    Icon(
                      i < combat.lives
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: i < combat.lives ? errorCoral : nightMuted,
                      size: 15,
                    ),
                  const SizedBox(width: AppSpace.xs),
                  Text(
                    '$remaining enemigos',
                    style: const TextStyle(fontSize: 11, color: nightMuted),
                  ),
                  const Spacer(),
                  Text(
                    'Score ${s.sessionScore} · Racha ${s.currentScoreStreak}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: sun,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              LinearProgressIndicator(
                value: _storyWaveProgress(s),
                minHeight: 3,
                borderRadius: BorderRadius.circular(4),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          flex: 5,
          child: StoryCombatLane(
            key: ValueKey('story-combat-lane-${s.id}'),
            state: combat,
            attackEvents: c.storyAttackEvents,
            onAttackFinished: c.completeStoryAttack,
            paused: c.paused || c.busy || c.error != null,
            preparing: c.storyPreparing,
            onPreparationFinished: c.completeStoryPreparation,
          ),
        ),
        if (c.paused)
          Expanded(
            flex: 6,
            child: Center(
              child: SingleChildScrollView(
                child: Panel(
                  padding: const EdgeInsets.all(AppSpace.lg),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.pause_circle_outline_rounded, size: 36),
                      const SizedBox(height: AppSpace.xs),
                      Text('Etapa ${stage.number} en pausa'),
                      const SizedBox(height: AppSpace.sm),
                      FilledButton(
                        onPressed: c.busy || c.error != null ? null : c.resume,
                        child: const Text('Seguir'),
                      ),
                      TextButton(
                        onPressed: c.busy || c.error != null
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text('Guardar para después'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          )
        else ...[
          const SizedBox(height: 4),
          Flexible(
            flex: 2,
            fit: FlexFit.loose,
            child: SingleChildScrollView(
              child: Panel(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 7,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      q.prompt,
                      key: ValueKey('story-prompt-${q.id}'),
                      style: const TextStyle(
                        color: nightText,
                        fontSize: 23,
                        fontWeight: FontWeight.w900,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      q.context,
                      style: const TextStyle(color: nightMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Flexible(
            flex: 4,
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (s.answered)
                    const SizedBox(
                      height: 48,
                      child: Center(child: Text('Siguiente…')),
                    )
                  else if (q.presentationKind == 'range')
                    _rangeInput(c, q)
                  else if (q.presentationKind == 'dose_input')
                    _doseEntryInput(c, q)
                  else
                    _answerChoices(c, q),
                  if (!s.answered)
                    _NoRecallChip(
                      label: 'No recuerdo',
                      onTap: c.canAnswer
                          ? () => c.answer(null, noRecall: true)
                          : null,
                    ),
                  if (c.error != null)
                    Panel(
                      color: nightElevated,
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        children: [
                          Text(c.error!, style: const TextStyle(fontSize: 12)),
                          if (c.hasPendingSave)
                            FilledButton(
                              onPressed: c.busy ? null : c.retry,
                              child: const Text('Reintentar guardado'),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _questionPanel(BuildContext context, StudyController c) {
    final s = c.session!;
    final q = s.question;
    final compact = MediaQuery.sizeOf(context).width < 400;
    final questionCode = q.sourceMetadata?['shortCode'] as String?;
    final marker = q.sourceMetadata?['imageAfter'] as String?;
    final markerIndex = marker == null ? -1 : q.prompt.indexOf(marker);
    final splitAt = markerIndex < 0 || q.sourceMetadata?['imageAsset'] == null
        ? 0
        : markerIndex + marker!.length;
    Widget promptPart(String text, String region) => _inkRegion(
      c,
      region,
      SizedBox(
        width: double.infinity,
        child: Padding(
          padding: q.moduleId == 'clinical'
              ? const EdgeInsets.symmetric(horizontal: 8, vertical: 10)
              : EdgeInsets.zero,
          child: Text(
            // A word joiner after «/» keeps units such as mg/dL on one line.
            q.moduleId == 'clinical' ? text : text.replaceAll('/', '/\u2060'),
            semanticsLabel: text,
            key: ValueKey((region, q.id)),
            style: q.moduleId == 'clinical'
                ? AppType.clinicalCase.copyWith(fontSize: compact ? 16 : 17)
                : compact
                ? AppType.compactQuestion
                : AppType.question,
          ),
        ),
      ),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (q.moduleId != 'clinical' && q.moduleId != 'pharmacology')
          Text(
            'Nivel ${q.level} · ${levelNames[q.level]}',
            style: FlowType.caption.copyWith(
              color: FlowColors.lilac,
              fontWeight: FontWeight.w600,
              letterSpacing: .2,
            ),
          ),
        if (q.presentationKind == 'multi_select') ...[
          const SizedBox(height: 4),
          Text(q.title, style: Theme.of(context).textTheme.titleSmall),
        ] else if (q.moduleId != 'pharmacology' &&
            q.moduleId != 'clinical') ...[
          const SizedBox(height: 8),
          Text(q.title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: AppSpace.xs),
        ],
        promptPart(
          splitAt == 0 ? q.prompt : q.prompt.substring(0, splitAt),
          'prompt',
        ),
        if (q.sourceMetadata?['imageAsset'] case final String imageAsset) ...[
          const SizedBox(height: AppSpace.md),
          Semantics(
            image: true,
            label:
                q.sourceMetadata?['imageDescription'] as String? ??
                'Radiografía de tórax del caso clínico',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: _inkRegion(
                c,
                'image:$imageAsset',
                Image.asset(
                  imageAsset,
                  width: double.infinity,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ],
        if (splitAt > 0)
          promptPart(
            q.prompt.substring(splitAt).trimLeft(),
            'prompt-after-image',
          ),
        if (_inkFor(c) case final QuestionInk ink when ink.expanded)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpace.md),
              const Text('Apuntes', style: TextStyle(color: nightMuted)),
              const SizedBox(height: AppSpace.xs),
              _inkRegion(
                c,
                'notes',
                Container(
                  width: double.infinity,
                  height: 168,
                  decoration: BoxDecoration(
                    color: nightInset,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: nightBorder),
                  ),
                ),
              ),
            ],
          ),
        if (q.moduleId == 'clinical' && questionCode != null) ...[
          const SizedBox(height: AppSpace.xs),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              questionCode,
              style: const TextStyle(
                color: nightMuted,
                fontSize: 10,
                height: 1.2,
                letterSpacing: 0.3,
              ),
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (q.moduleId != 'clinical') Text(q.context, style: AppType.context),
        if (q.level == 0) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpace.sm),
            decoration: BoxDecoration(
              color: nightElevated,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Referencia de apoyo\n${q.reference}',
              style: const TextStyle(fontSize: 12, color: nightMuted),
            ),
          ),
        ],
      ],
    );
    return q.moduleId == 'clinical'
        ? FlowReadingSurface(child: content)
        : Panel(padding: const EdgeInsets.all(AppSpace.lg), child: content);
  }

  Widget _feedbackPanel(StudyController c) {
    final s = c.session!;
    final q = s.question;
    final attempt = s.attempts.last;
    final explanation = q.moduleId == 'pharmacology'
        ? pharmacologyRationaleFor(
                q.conceptId,
                questionExplanation: q.explanation,
              ) ??
              q.explanation
        : q.explanation;
    final missingOptions = q.correctAnswers
        .where((item) => !attempt.selectedOptions.contains(item))
        .join(', ');
    final unexpectedOptions = attempt.selectedOptions
        .where((item) => !q.correctAnswers.contains(item))
        .join(', ');
    final tone = attempt.correct ? FlowColors.success : FlowColors.danger;
    return FlowReveal(
      key: ValueKey(('feedback', attempt.id)),
      offset: 18,
      child: FlowSurface(
        tint: tone.withValues(alpha: .5),
        glow: tone,
        padding: const EdgeInsets.all(AppSpace.lg),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: tone.withValues(alpha: .16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      attempt.correct
                          ? Icons.check_rounded
                          : attempt.reason == 'no_recall'
                          ? Icons.lightbulb_outline_rounded
                          : Icons.close_rounded,
                      color: tone,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      attempt.correct
                          ? '¡Buena respuesta!'
                          : attempt.reason == 'no_recall'
                          ? 'Seguimos aprendiendo'
                          : attempt.timedOut
                          ? 'Se agotó el tiempo'
                          : 'Vamos a afianzarlo',
                      style: FlowType.title.copyWith(fontSize: 17),
                    ),
                  ),
                ],
              ),
              if (s.scoreEnabled) ...[
                const SizedBox(height: AppSpace.xs),
                Text(
                  attempt.correct
                      ? '+${attempt.scorePoints} puntos'
                      : '+0 puntos',
                  style: const TextStyle(
                    color: accentViolet,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
              if (q.moduleId == 'pharmacology') ...[
                if (attempt.partialCredit > 0 && !attempt.correct)
                  Text(
                    'Crédito parcial · ${attempt.selectedOptions.where(q.correctAnswers.contains).length} de ${q.correctAnswers.length} opciones correctas',
                    style: const TextStyle(
                      color: accentViolet,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  'Respuesta: ${q.correctAnswers.join(' + ')}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: nightText,
                  ),
                ),
                if (q.presentationKind == 'multi_select') ...[
                  if (missingOptions.isNotEmpty)
                    Text('Te faltó seleccionar: $missingOptions'),
                  if (unexpectedOptions.isNotEmpty)
                    Text('Marcaste opciones no indicadas: $unexpectedOptions'),
                ],
              ],
              if (q.moduleId == 'clinical') ...[
                const SizedBox(height: AppSpace.md),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: successBright.withValues(alpha: .07),
                    border: BorderDirectional(
                      start: BorderSide(color: successBright, width: 3),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Respuesta correcta',
                          style: TextStyle(
                            color: successBright,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpace.xs),
                        Text(
                          q.correctAnswers.single,
                          style: AppType.explanation,
                        ),
                      ],
                    ),
                  ),
                ),
                if (explanation.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.md),
                  Text(explanation, style: AppType.explanation),
                ],
              ] else ...[
                if (explanation.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.xs),
                  Text(explanation, style: AppType.explanation),
                ],
              ],
              if (q.moduleId != 'pharmacology' && q.moduleId != 'clinical') ...[
                const SizedBox(height: AppSpace.xs),
                Text.rich(
                  TextSpan(
                    text: q.level >= 5
                        ? 'Relación principal: '
                        : 'Valores normales: ',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: nightText,
                    ),
                    children: [
                      TextSpan(
                        text: q.reference,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
              ],
              if ((q.moduleId != 'clinical' && !attempt.correct) ||
                  q.moduleId == 'pharmacology')
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    q.moduleId == 'pharmacology'
                        ? 'Fuentes y pauta del material'
                        : 'Fuente y contexto',
                    style: const TextStyle(fontSize: 13),
                  ),
                  children: [
                    SelectableText(
                      q.sources.join('\n\n'),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const Key('report-question-problem'),
                  onPressed: c.busy ? null : () => _flag(c, q),
                  style: TextButton.styleFrom(
                    foregroundColor: nightMuted,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(48, 48),
                  ),
                  icon: const Icon(Icons.flag_outlined, size: 16),
                  label: const Text(
                    'Reportar un problema',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _answerChoices(StudyController c, Question q) {
    if (q.presentationKind == 'multi_select') {
      final selected = c.session?.selectedOptions.toSet() ?? <String>{};
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in q.options)
            CheckboxListTile(
              value: selected.contains(option),
              onChanged: !c.canAnswer || c.busy
                  ? null
                  : (checked) {
                      final next = {...selected};
                      if (checked == true) {
                        next.add(option);
                      } else {
                        next.remove(option);
                      }
                      c.saveSelectedOptions(next);
                    },
              title: Text(option, style: const TextStyle(color: nightText)),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              dense: true,
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: nightBorder),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          const SizedBox(height: AppSpace.xs),
          FilledButton(
            onPressed: !c.canAnswer || selected.isEmpty
                ? null
                : () => c.answerMultiple(selected),
            child: const Text('Comprobar'),
          ),
        ],
      );
    }
    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in q.options.asMap().entries) ...[
          _answerButton(c, entry.value, entry.key),
          if (entry.key != q.options.length - 1)
            const SizedBox(height: AppSpace.xs),
        ],
      ],
    );
    if (q.options.length != 4) return column;
    return LayoutBuilder(
      builder: (context, constraints) {
        final textStyle = _answerStyle(q);
        final textWidth = math.max(
          40.0,
          (constraints.maxWidth - 10) / 2 - 24 - 8 - 20 - 2,
        );
        var tileHeight = 48.0;
        for (final option in q.options) {
          final painter = TextPainter(
            text: TextSpan(text: option, style: textStyle),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
          )..layout(maxWidth: textWidth);
          tileHeight = math.max(tileHeight, painter.height + 18);
        }
        // Every grid tile takes the tallest option's height: past three
        // lines one column wastes less space than two.
        final lineHeight = textStyle.fontSize! * textStyle.height!;
        if (tileHeight > lineHeight * 3 + 18 + 1) return column;
        return GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 10,
          mainAxisExtent: tileHeight,
          children: q.options
              .asMap()
              .entries
              .map((entry) => _answerButton(c, entry.value, entry.key))
              .toList(),
        );
      },
    );
  }

  Widget _rangeInput(StudyController c, Question q) {
    final fixedNegativeLower = q.referenceId == 'gas_base_excess_adult';
    final expected = q.answer.split('|');
    final lowCriterion = expected.isEmpty ? '' : expected.first;
    final highCriterion = expected.length < 2 ? '' : expected[1];
    final showLower = lowCriterion.isNotEmpty;
    final showUpper = highCriterion.isNotEmpty;
    String operatorOf(String criterion) =>
        RegExp(r'^(<=|>=|<|>|≤|≥)').firstMatch(criterion)?.group(0) ?? '';
    final lowerOperator = operatorOf(lowCriterion);
    final upperOperator = operatorOf(highCriterion);
    if (rangeQuestionId != q.id) {
      rangeQuestionId = q.id;
      lowerController.clear();
      upperController.clear();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (showLower)
              Expanded(
                child: TextField(
                  controller: lowerController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: showUpper ? 'Límite inferior' : 'Límite',
                    prefixText: [
                      lowerOperator,
                      if (fixedNegativeLower) '−',
                    ].where((value) => value.isNotEmpty).join(' '),
                  ),
                ),
              ),
            if (showLower && showUpper) const SizedBox(width: 12),
            if (showUpper)
              Expanded(
                child: TextField(
                  controller: upperController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: showLower ? 'Límite superior' : 'Límite',
                    prefixText: upperOperator.isEmpty
                        ? null
                        : '$upperOperator ',
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: c.canAnswer
              ? () => c.answer(
                  '${fixedNegativeLower ? '-' : ''}${lowerController.text}|${upperController.text}',
                )
              : null,
          child: const Text('Comprobar intervalo'),
        ),
      ],
    );
  }

  Widget _doseEntryInput(StudyController c, Question q) {
    if (rangeQuestionId != q.id) {
      rangeQuestionId = q.id;
      lowerController.clear();
      upperController.clear();
    }
    final twoValues = q.numericAnswer.length == 2;
    final labels = q.inputLabels;
    final firstLabel = labels.isNotEmpty
        ? labels.first
        : twoValues
        ? 'Valor inferior'
        : 'Dosis';
    final secondLabel = labels.length > 1 ? labels[1] : 'Valor superior';
    final ready =
        lowerController.text.trim().isNotEmpty &&
        (!twoValues || upperController.text.trim().isNotEmpty);
    Widget input(TextEditingController controller, String label) => TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: label,
        suffixText: q.inputUnit,
        border: const OutlineInputBorder(),
      ),
      onChanged: (_) => setState(() {}),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Escribe sólo los números; se acepta coma o punto decimal.',
          style: const TextStyle(
            color: nightMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        if (twoValues)
          Row(
            children: [
              Expanded(child: input(lowerController, firstLabel)),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 8),
                child: Text('a'),
              ),
              Expanded(child: input(upperController, secondLabel)),
            ],
          )
        else
          input(lowerController, firstLabel),
        const SizedBox(height: AppSpace.sm),
        FilledButton(
          onPressed: c.canAnswer && ready
              ? () => c.answer(
                  twoValues
                      ? '${lowerController.text}|${upperController.text}'
                      : lowerController.text,
                )
              : null,
          child: const Text('Comprobar dosis'),
        ),
      ],
    );
  }

  Widget _preparationPanel(BuildContext context, StudyController c) {
    final s = c.session!;
    final patternPool = c.bank.clinicalPatterns.where((p) {
      if (s.level != null &&
          s.level! >= 4 &&
          (p['level'] as int? ?? 4) != s.level) {
        return false;
      }
      if (s.topics.isNotEmpty) return s.topics.contains(p['topic']);
      if (s.topic != null) return s.topic == p['topic'];
      return true;
    }).toList();
    final isPattern = s.level != null && s.level! >= 4;
    final isReport = s.level != null && s.level! >= 5;
    final isIntegration = s.level != null && s.level! >= 6;
    final selectedTopics = s.topics.isEmpty ? null : s.topics.toSet();
    final lines = isPattern
        ? patternPool.map((p) => '${p['title']}: ${p['prompt']}').toList()
        : s.level == LearningLevels.normalRangeRecall
        ? c.bank.normalRecallReferenceLines(
            topic: s.topic,
            topics: selectedTopics,
          )
        : c.bank.normalReferenceLines(topic: s.topic, topics: selectedTopics);
    return Panel(
      color: nightElevated,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isIntegration
                ? 'Microcontextos que practicarás'
                : isReport
                ? 'Informes que practicarás'
                : s.level == 4
                ? 'Patrones que practicarás'
                : s.level == LearningLevels.normalRangeRecall
                ? 'Preparación para recuperar de memoria'
                : 'Rangos normales de apoyo',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            isIntegration
                ? 'Relaciona los resultados con el contexto y reconoce el patrón principal.'
                : isReport
                ? 'Lee paneles sintéticos y reconoce la relación principal. No son informes clínicos reales.'
                : s.level == 4
                ? 'Reconoce asociaciones frecuentes entre resultados.'
                : s.level == LearningLevels.normalRangeRecall
                ? 'Verás los analitos y sus unidades, pero no los intervalos. Intenta recordar ambos límites.'
                : 'Adultos · unidades visibles · valores de referencia de esta versión.',
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: c.busy ? null : c.beginPrepared,
              child: const Text('Estoy lista!'),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          const Text(
            'Contenido de la sesión',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: AppSpace.xs),
          // Pattern/reference lists can be much taller than a phone viewport.
          // Keep the start action reachable and make the list independently
          // scrollable instead of pushing the button below the fold.
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: Scrollbar(
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: lines.isEmpty
                    ? const [Text('No hay referencias disponibles todavía.')]
                    : lines
                          .map(
                            (line) => Padding(
                              padding: const EdgeInsets.symmetric(vertical: 5),
                              child: Text(
                                line,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          )
                          .toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _confidencePanel(BuildContext context, StudyController c) {
    return Panel(
      color: nightElevated,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '¿Qué tan segura estabas de esta respuesta?',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
          const SizedBox(height: 12),
          ...['Dudosa', 'Bastante segura', 'Muy segura'].map(
            (value) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: c.busy ? null : () => c.recordConfidence(value),
                child: Text(value),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _flag(StudyController c, Question q) async {
    final noteController = TextEditingController();
    final questionCode = c.bank.questionCode(
      q.sourceMetadata?['internalId'] as String? ?? q.templateId,
    );
    String? selectedReason;
    final result = await showModalBottomSheet<(String, String?)>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              22,
              0,
              22,
              22 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Reportar un problema'),
                ),
                SelectableText(
                  'Código de pregunta: $questionCode',
                  style: const TextStyle(
                    color: nightMuted,
                    fontSize: 11,
                    fontFamily: 'monospace',
                  ),
                ),
                const SizedBox(height: AppSpace.sm),
                RadioGroup<String>(
                  groupValue: selectedReason,
                  onChanged: (value) =>
                      setSheetState(() => selectedReason = value),
                  child: Column(
                    children: [
                      for (final item in const [
                        'Alternativas incompletas',
                        'Enunciado incompleto',
                        'Falta imagen',
                        'UX/otro',
                      ])
                        RadioListTile<String>(
                          contentPadding: EdgeInsets.zero,
                          title: Text(item),
                          value: item,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.xs),
                TextField(
                  controller: noteController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Nota opcional',
                    hintText: '¿Qué debería revisarse?',
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: selectedReason == null
                      ? null
                      : () => Navigator.pop(context, (
                          selectedReason!,
                          noteController.text.trim().isEmpty
                              ? null
                              : noteController.text.trim(),
                        )),
                  child: const Text('Guardar reporte'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    noteController.dispose();
    if (result != null && mounted) {
      try {
        await c.addReviewFlag(question: q, reason: result.$1, note: result.$2);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Reporte guardado. La pregunta queda oculta hasta su revisión.',
              ),
            ),
          );
        }
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No se pudo guardar el reporte. Inténtalo de nuevo.',
              ),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(studyProvider);
    return Theme(
      data: navigationTheme(
        accent: c.session?.purpose == 'story' ? sun : accentViolet,
      ),
      child: Builder(builder: (context) => _buildContent(context, c)),
    );
  }

  Widget _buildContent(BuildContext context, StudyController c) {
    final session = c.session;
    if (session == null) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: const Text('Laboratorio'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.pause_circle_outline_rounded, size: 48),
                const SizedBox(height: 12),
                const Text('No hay una sesión activa.'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  child: const Text('Volver'),
                ),
              ],
            ),
          ),
        ),
      );
    }
    final s = session;
    final q = s.question;
    final ink = _inkFor(c);
    final lastAttempt = s.attempts.lastOrNull;
    final achievement =
        s.purpose == 'practice' &&
            s.moduleId == 'clinical' &&
            s.answered &&
            lastAttempt != null &&
            lastAttempt.id != _initialMasteryAttempt
        ? clinicalMasteryTransition(c.history, lastAttempt)
        : null;
    _syncAudio(c, s, achievement);
    _schedule(c);
    final attemptCount = s.attempts.length;
    if (_hapticAttempts != null && attemptCount > _hapticAttempts!) {
      final correct = s.attempts.last.correct;
      // Practice's mute covers these too; a streak fanfare replaces the chime.
      final sound = _audioEnabled;
      final fanfare =
          s.purpose == 'practice' && const {3, 6, 9}.contains(s.streak);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (achievement != null) {
          FlowHaptics.milestone();
        } else if (correct) {
          FlowHaptics.success(sound: sound && !fanfare);
        } else {
          FlowHaptics.error(sound: sound);
        }
      });
    }
    _hapticAttempts = attemptCount;
    return PopScope(
      canPop: !c.busy && c.error == null,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) c.pause();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text(
            s.purpose == 'story'
                ? 'Historia · Etapa ${StoryWorldCatalog.world1.stages.firstWhere((stage) => stage.id == s.storyStageId).number}'
                : s.moduleId == 'pharmacology'
                ? 'Fármacos'
                : s.mode == 'zombie'
                ? '¡Zombiecitos!'
                : s.moduleId == 'clinical'
                ? 'Clínica'
                : 'Laboratorio',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          actions: [
            // First, so the icons to its right stay put when it leaves after answering.
            if (s.purpose == 'practice' && !s.answered && s.phase == 'practice')
              IconButton(
                key: const Key('report-question-problem-before-answer'),
                tooltip: 'Reportar un problema con esta pregunta',
                onPressed: c.busy ? null : () => _flag(c, q),
                icon: const Icon(Icons.flag_outlined),
              ),
            if (s.purpose == 'practice') const PomodoroControlButton(),
            if (s.purpose == 'practice' &&
                Theme.of(context).platform == TargetPlatform.android)
              IconButton(
                tooltip: _audioEnabled
                    ? 'Silenciar efectos de Práctica'
                    : 'Activar efectos de Práctica',
                onPressed: () => setState(() => _audioEnabled = !_audioEnabled),
                icon: Icon(
                  _audioEnabled
                      ? Icons.volume_up_outlined
                      : Icons.volume_off_outlined,
                ),
              ),
            if (ink != null)
              IconButton(
                tooltip: 'Herramientas de anotación',
                onPressed: () {
                  ink.cancelActiveStroke();
                  setState(() {
                    ink.toggleTools();
                    _keepInkActive = ink.expanded;
                  });
                },
                icon: Icon(
                  ink.expanded ? Icons.edit_off_outlined : Icons.edit_outlined,
                  color: ink.expanded ? accentViolet : null,
                ),
              ),
            IconButton(
              tooltip: 'Pausar sesión',
              onPressed: () {
                ink?.cancelActiveStroke();
                feedback?.cancel();
                feedbackId = null;
                c.pause();
              },
              icon: const Icon(Icons.pause_circle_outline_rounded),
            ),
          ],
        ),
        body: Stack(
          fit: StackFit.expand,
          children: [
            SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      if (s.purpose == 'story' && s.storyCombat != null) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(10, 4, 10, 6),
                          child: _storyPracticeLayout(context, c, s, q),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Takes room only while annotating; strokes are
                            // stored per region, so the shift is harmless.
                            if (ink != null && !c.paused && ink.expanded)
                              InkToolbar(ink: ink),
                            Expanded(
                              child: _EdgeFade(
                                child: LayoutBuilder(
                                  builder: (context, viewport) => SingleChildScrollView(
                                    key: const ValueKey(
                                      'practice-question-scroll',
                                    ),
                                    controller: questionScrollController,
                                    // The question sits under the header; spare height opens
                                    // above the answers, near the thumb. Long prompts scroll.
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        minHeight: viewport.maxHeight,
                                      ),
                                      child: IntrinsicHeight(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.stretch,
                                                children: [
                                                  _sessionHeader(c, s),
                                                  if (s.purpose == 'story' &&
                                                      s.storyCombat !=
                                                          null) ...[
                                                    StoryCombatLane(
                                                      state: s.storyCombat!,
                                                      attackEvents:
                                                          c.storyAttackEvents,
                                                      onAttackFinished:
                                                          c.completeStoryAttack,
                                                    ),
                                                    const SizedBox(
                                                      height: AppSpace.xs,
                                                    ),
                                                  ] else if (s.mode ==
                                                      'zombie') ...[
                                                    ZombieLane(
                                                      danger: c.danger,
                                                      lives: s.lives,
                                                      defeated:
                                                          s.answered &&
                                                          s
                                                              .attempts
                                                              .last
                                                              .correct,
                                                      compact: true,
                                                    ),
                                                    const SizedBox(
                                                      height: AppSpace.xs,
                                                    ),
                                                  ],
                                                  const SizedBox(
                                                    height: FlowSpace.xl,
                                                  ),
                                                  if (s.preparing)
                                                    _preparationPanel(
                                                      context,
                                                      c,
                                                    )
                                                  else if (s.phase ==
                                                      'confidence')
                                                    _confidencePanel(context, c)
                                                  else if (c.paused)
                                                    FlowReadingSurface(
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .stretch,
                                                        children: [
                                                          Icon(
                                                            Icons
                                                                .pause_circle_outline_rounded,
                                                            size: 40,
                                                            color:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .colorScheme
                                                                    .primary,
                                                          ),
                                                          const SizedBox(
                                                            height: 12,
                                                          ),
                                                          Text(
                                                            'Sesión en pausa',
                                                            textAlign: TextAlign
                                                                .center,
                                                            style:
                                                                Theme.of(
                                                                      context,
                                                                    )
                                                                    .textTheme
                                                                    .titleLarge,
                                                          ),
                                                          const SizedBox(
                                                            height: 8,
                                                          ),
                                                          Text(
                                                            s.scoreEnabled
                                                                ? 'El tiempo del score sigue contando mientras la sesión está pausada.'
                                                                : 'Esta pregunta no contará para la velocidad si fue interrumpida.',
                                                            textAlign: TextAlign
                                                                .center,
                                                            style:
                                                                AppType.context,
                                                          ),
                                                          const SizedBox(
                                                            height: 16,
                                                          ),
                                                          FilledButton(
                                                            onPressed: c.resume,
                                                            child: const Text(
                                                              'Seguir practicando',
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            height: 8,
                                                          ),
                                                          OutlinedButton(
                                                            onPressed:
                                                                c.busy ||
                                                                    c.error !=
                                                                        null
                                                                ? null
                                                                : () {
                                                                    Navigator.of(
                                                                      context,
                                                                    ).pop();
                                                                  },
                                                            child: const Text(
                                                              'Guardar para después',
                                                              style: TextStyle(
                                                                fontFamily:
                                                                    'Elemental',
                                                              ),
                                                            ),
                                                          ),
                                                          if (s.purpose !=
                                                              'story')
                                                            TextButton(
                                                              onPressed:
                                                                  c.busy ||
                                                                      c.error !=
                                                                          null
                                                                  ? null
                                                                  : c.finish,
                                                              child: const Text(
                                                                'Terminar y ver resumen',
                                                                style: TextStyle(
                                                                  fontFamily:
                                                                      'Elemental',
                                                                ),
                                                              ),
                                                            ),
                                                        ],
                                                      ),
                                                    )
                                                  else
                                                    _questionPanel(context, c),
                                                  if (c.error != null) ...[
                                                    const SizedBox(
                                                      height: AppSpace.lg,
                                                    ),
                                                    Panel(
                                                      color: nightElevated,
                                                      child: Column(
                                                        children: [
                                                          Text(c.error!),
                                                          if (c
                                                              .hasPendingSave) ...[
                                                            const SizedBox(
                                                              height: 12,
                                                            ),
                                                            FilledButton(
                                                              onPressed: c.busy
                                                                  ? null
                                                                  : c.retry,
                                                              child: const Text(
                                                                'Reintentar guardado',
                                                              ),
                                                            ),
                                                          ] else ...[
                                                            const SizedBox(
                                                              height: 8,
                                                            ),
                                                            TextButton(
                                                              onPressed: c.busy
                                                                  ? null
                                                                  : c.clearSelectionError,
                                                              child: const Text(
                                                                'Cerrar aviso',
                                                              ),
                                                            ),
                                                          ],
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                  if (s.answered &&
                                                      s.phase != 'confidence' &&
                                                      s.purpose != 'story') ...[
                                                    const SizedBox(height: 8),
                                                    _feedbackPanel(c),
                                                  ],
                                                  const Spacer(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (!c.paused &&
                                !s.preparing &&
                                s.phase != 'confidence')
                              ConstrainedBox(
                                // Answers keep their natural height up to most of the
                                // screen; the question above scrolls first.
                                // The question keeps at least a strip for the header
                                // and its first lines; landscape keeps 60 % for answers.
                                constraints: BoxConstraints(
                                  maxHeight: math.max(
                                    box.maxHeight * .6,
                                    box.maxHeight - 160,
                                  ),
                                ),
                                child: _EdgeFade(
                                  child: SingleChildScrollView(
                                    child: Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          if (!s.answered &&
                                              !s.preparing &&
                                              s.phase == 'practice')
                                            _NoRecallChip(
                                              label: 'Chuta, no recuerdo',
                                              onTap: c.canAnswer
                                                  ? () => c.answer(
                                                      null,
                                                      noRecall: true,
                                                    )
                                                  : null,
                                            ),
                                          if (!s.answered &&
                                              !s.preparing &&
                                              s.phase == 'practice')
                                            const SizedBox(height: 4),
                                          if (s.answered &&
                                              s.purpose == 'story')
                                            const Padding(
                                              padding: EdgeInsets.all(8),
                                              child: Text(
                                                'Avanzando…',
                                                textAlign: TextAlign.center,
                                              ),
                                            )
                                          else if (s.answered &&
                                              s.phase != 'confidence') ...[
                                            FilledButton(
                                              onPressed:
                                                  c.busy || c.error != null
                                                  ? null
                                                  : () {
                                                      feedback?.cancel();
                                                      c.advance();
                                                    },
                                              child: Text(
                                                s.finished
                                                    ? 'Ver resumen'
                                                    : 'Continuar',
                                              ),
                                            ),
                                          ] else if (q.presentationKind ==
                                              'range')
                                            _rangeInput(c, q)
                                          else if (q.presentationKind ==
                                              'dose_input')
                                            _doseEntryInput(c, q)
                                          else
                                            _answerChoices(c, q),
                                          if (c.busy && !c.isTimerCheckpoint)
                                            const Padding(
                                              padding: EdgeInsets.all(8),
                                              child: Text(
                                                'Guardando…',
                                                textAlign: TextAlign.center,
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
                      );
                    },
                  ),
                ),
              ),
            ),
            if (achievement != null && lastAttempt != null)
              IgnorePointer(
                child: _MasteryFlash(
                  key: ValueKey(lastAttempt.id),
                  mastery: achievement,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Fades a scroll view's edge wherever there is more content past it, so a
/// clipped card reads as "more below" instead of as cut off.
class _EdgeFade extends StatefulWidget {
  const _EdgeFade({required this.child});
  final Widget child;

  @override
  State<_EdgeFade> createState() => _EdgeFadeState();
}

class _EdgeFadeState extends State<_EdgeFade> {
  bool _before = false, _after = false;

  bool _update(ScrollMetrics m, int depth) {
    if (depth != 0) return false;
    final before = m.extentBefore > 1, after = m.extentAfter > 1;
    if (before != _before || after != _after) {
      // Metrics arrive during layout; repaint the mask after it.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _before = before;
            _after = after;
          });
        }
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (n) => _update(n.metrics, n.depth),
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) => _update(n.metrics, n.depth),
          // Always masked, so toggling the fade never rebuilds the scroll view.
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (rect) {
              final f = rect.height <= 0
                  ? 0.0
                  : (28 / rect.height).clamp(0.0, .4);
              return LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  _before ? Colors.transparent : Colors.white,
                  Colors.white,
                  Colors.white,
                  _after ? Colors.transparent : Colors.white,
                ],
                stops: [0, f, 1 - f, 1],
              ).createShader(rect);
            },
            child: widget.child,
          ),
        ),
      );
}

class _MasteryFlash extends StatelessWidget {
  const _MasteryFlash({super.key, required this.mastery});

  final ClinicalMastery mastery;

  @override
  Widget build(BuildContext context) {
    final consolidated = mastery == ClinicalMastery.consolidated;
    final color = consolidated ? FlowColors.amber : FlowColors.success;
    final label = consolidated
        ? '¡Pregunta consolidada!'
        : '¡Pregunta aprendida!';
    if (MediaQuery.disableAnimationsOf(context)) {
      return Align(
        alignment: Alignment.topCenter,
        child: _MasteryBadge(color: color, label: label),
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 2000),
      builder: (context, t, child) {
        // Arrive with a spring, hold, then lift away.
        final arrive = FlowMotion.settle.transform((t / .22).clamp(0.0, 1.0));
        final leave = Curves.easeIn.transform(
          ((t - .78) / .22).clamp(0.0, 1.0),
        );
        return Opacity(
          opacity: (arrive.clamp(0.0, 1.0)) * (1 - leave),
          child: Transform.translate(
            offset: Offset(0, -16 * leave + 12 * (1 - arrive)),
            child: Transform.scale(scale: .86 + .14 * arrive, child: child),
          ),
        );
      },
      child: Align(
        alignment: Alignment.topCenter,
        child: _MasteryBadge(color: color, label: label),
      ),
    );
  }
}

class _MasteryBadge extends StatelessWidget {
  const _MasteryBadge({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(FlowSpace.md),
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(FlowColors.raised, color, .22)!, FlowColors.deep],
        ),
        borderRadius: BorderRadius.circular(FlowRadius.surface),
        border: Border.all(color: color.withValues(alpha: .7), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: .35),
            blurRadius: 36,
            spreadRadius: -4,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: FlowColors.abyss,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                label,
                style: FlowType.title.copyWith(fontSize: 16, color: color),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The session's protagonist: a result ring split into its functional
/// colours (green correct, red incorrect) around the accuracy figure.
class _SessionResultHero extends StatelessWidget {
  const _SessionResultHero({
    required this.correct,
    required this.errors,
    required this.answers,
    required this.streak,
  });
  final int correct, errors, answers, streak;

  @override
  Widget build(BuildContext context) {
    return FlowSurface(
      level: FlowLevel.hero,
      glow: FlowColors.blueBright,
      padding: const EdgeInsets.all(FlowSpace.xl),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          final side = constraints.maxWidth >= 290 && scale <= 1.3;
          final text = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const FlowEyebrow('Sesión terminada'),
              const SizedBox(height: FlowSpace.xs),
              Text(
                'Resultados',
                style: FlowType.headline.copyWith(fontSize: side ? 24 : 28),
              ),
              const SizedBox(height: FlowSpace.xxs),
              Text(
                answers == 1
                    ? '1 respuesta registrada'
                    : '$answers respuestas registradas',
                style: FlowType.caption,
              ),
            ],
          );
          final chips = Wrap(
            spacing: FlowSpace.sm,
            runSpacing: FlowSpace.sm,
            children: [
              FlowChip(
                '$correct ${correct == 1 ? 'correcta' : 'correctas'}',
                icon: Icons.check_rounded,
                color: FlowColors.success,
              ),
              FlowChip(
                '$errors ${errors == 1 ? 'incorrecta' : 'incorrectas'}',
                icon: Icons.close_rounded,
                color: FlowColors.danger,
              ),
              FlowChip(
                'Mejor racha · $streak',
                icon: Icons.local_fire_department_rounded,
                color: FlowColors.amber,
              ),
            ],
          );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (side)
                Row(
                  children: [
                    FlowResultRing(correct: correct, errors: errors, size: 112),
                    const SizedBox(width: FlowSpace.lg),
                    Expanded(child: text),
                  ],
                )
              else ...[
                Center(
                  child: FlowResultRing(correct: correct, errors: errors),
                ),
                const SizedBox(height: FlowSpace.lg),
                text,
              ],
              const SizedBox(height: FlowSpace.lg),
              chips,
            ],
          );
        },
      ),
    );
  }
}

class SummaryScreen extends ConsumerWidget {
  final StudySession session;
  const SummaryScreen({super.key, required this.session});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = session;
    final c = ref.watch(studyProvider);
    final ranked = s.scoreEnabled
        ? (c.personalScores
              .where((r) => r.categoryKey == '${s.level}|${s.mode}|${s.limit}')
              .toList()
            ..sort(PersonalScoreRecord.compare))
        : <PersonalScoreRecord>[];
    final scoreRank = ranked.indexWhere((r) => r.sessionId == s.id) + 1;
    final median = medianTime(s.attempts);
    final review = <String, Attempt>{};
    for (final a in s.attempts) {
      if (!a.correct || a.isSlow(c.policy)) {
        review[a.question.conceptId] = a;
      }
    }
    final failed = s.attempts.where((a) => !a.correct).toList();
    final stats = <Widget>[
      if (s.moduleId == 'pharmacology') Stat('${s.partial}', 'parciales'),
      if (s.moduleId == 'pharmacology')
        Stat(
          (s.correct +
                  s.attempts.fold<double>(
                    0,
                    (sum, attempt) => sum + attempt.partialCredit,
                  ))
              .toStringAsFixed(1),
          'crédito total',
        ),
      // Precision is the ring above; a median only
      // exists once something was answered right.
      if (s.moduleId != 'pharmacology' && median != null)
        Stat('${median.toStringAsFixed(1)} s', 'mediana de aciertos'),
      if (s.scoreEnabled) Stat('${s.sessionScore}', 'score'),
      if (s.mode == 'zombie')
        Stat(
          '${s.attempts.where((a) => a.timedOut).length}',
          'tiempos agotados',
        ),
    ];
    final footprintCounts = <String, int>{};
    for (final attempt in s.attempts) {
      final tag = attempt.errorTag;
      if (tag != null) footprintCounts[tag] = (footprintCounts[tag] ?? 0) + 1;
    }
    final footprintEntries = footprintCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Theme(
      data: navigationTheme(accent: accentViolet),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('Tu sesión'),
            foregroundColor: nightText,
          ),
          body: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(AppSpace.xl),
                  children: [
                    if (s.mode == 'zombie')
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Tag('¡ZOMBIECITOS!'),
                      ),
                    if (s.moduleId == 'pharmacology') ...[
                      const SizedBox(height: 8),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: Tag('FÁRMACOS · URGENCIAS · ADULTOS'),
                      ),
                    ] else if (s.clinicalPriorityLevel != null) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Tag(
                          '${ClinicalPriority.scopeLabel(s.clinicalPriorityLevel)} · N${s.level ?? s.question.level}',
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpace.lg),
                    FlowReveal(
                      child: _SessionResultHero(
                        correct: s.correct,
                        errors: s.errors,
                        answers: s.attempts.length,
                        streak: s.bestStreak,
                      ),
                    ),
                    if (s.scoreEnabled && scoreRank == 1) ...[
                      const SizedBox(height: 16),
                      Panel(
                        color: nightElevated,
                        padding: const EdgeInsets.all(AppSpace.lg),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.emoji_events_rounded,
                              size: 34,
                              color: sun,
                            ),
                            const SizedBox(width: AppSpace.sm),
                            const Expanded(
                              child: Text(
                                'Nuevo récord personal',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 28,
                                  height: 1.05,
                                  fontWeight: FontWeight.w800,
                                  color: sun,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpace.xl),
                    if (stats.isNotEmpty)
                      FlowReveal(
                        index: 1,
                        child: Panel(
                          padding: const EdgeInsets.all(AppSpace.xl),
                          child: FlowStatGrid(children: stats),
                        ),
                      ),
                    if (s.scoreEnabled) ...[
                      if (scoreRank > 1)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            'Puesto $scoreRank en tus mejores puntajes',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: accentViolet,
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpace.lg),
                      OutlinedButton.icon(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PersonalScoresScreen(),
                          ),
                        ),
                        icon: const Icon(Icons.emoji_events_outlined),
                        label: const Text('Ver mejores puntajes'),
                      ),
                    ],
                    if (footprintEntries.isNotEmpty) ...[
                      const SizedBox(height: AppSpace.lg),
                      Panel(
                        color: nightElevated,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ASPECTOS PARA REFORZAR',
                              style: TextStyle(
                                color: accentViolet,
                                fontSize: 11,
                                letterSpacing: 1.2,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: AppSpace.xs),
                            const Text(
                              'El número indica cuántas respuestas de esta sesión se asociaron a cada aspecto.',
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
                                    color: entry.key == 'speed'
                                        ? errorCoral
                                        : accentViolet,
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      'Tu próximo pequeño paso',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: AppSpace.sm),
                    Text(
                      review.isEmpty
                          ? 'Sigue practicando para consolidar lo aprendido.'
                          : 'Estos conceptos tendrán prioridad en tus próximos repasos.',
                    ),
                    const SizedBox(height: 12),
                    ...review.values.map((a) {
                      final needsFluency = a.correct && a.isSlow(c.policy);
                      final delay = a.elapsedMs == null
                          ? null
                          : (a.elapsedMs! / 1000)
                                .toStringAsFixed(1)
                                .replaceAll('.', ',');
                      final target = (a.responseTargetMs(c.policy) / 1000)
                          .toStringAsFixed(1)
                          .replaceAll('.', ',');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Panel(
                          padding: const EdgeInsets.all(AppSpace.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Tag(
                                needsFluency
                                    ? 'Aumentar fluidez'
                                    : 'Repasar concepto',
                                color: needsFluency
                                    ? successBright
                                    : warningAmber,
                              ),
                              const SizedBox(height: AppSpace.xs),
                              Text(
                                a.question.prompt,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              if (needsFluency && delay != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Demora: $delay s · Meta: ≤$target s',
                                  style: const TextStyle(
                                    color: accentViolet,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                a.question.moduleId == 'pharmacology'
                                    ? pharmacologyRationaleFor(
                                            a.question.conceptId,
                                            questionExplanation:
                                                a.question.explanation,
                                          ) ??
                                          a.question.explanation
                                    : a.question.explanation,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    if (failed.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        key: const Key('repeat-incorrect'),
                        onPressed: c.busy
                            ? null
                            : () async {
                                final started = await c.startReview(
                                  failed,
                                  clinicalPriorityLevel:
                                      s.clinicalPriorityLevel,
                                );
                                if (!context.mounted) return;
                                if (started) {
                                  Navigator.of(context).pushReplacement(
                                    MaterialPageRoute(
                                      builder: (_) => const PracticeScreen(),
                                    ),
                                  );
                                } else if (!c.busy && c.error == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Las preguntas de repaso están ocultas por reportes pendientes.',
                                      ),
                                    ),
                                  );
                                }
                              },
                        icon: const Icon(Icons.replay_rounded),
                        label: const Text(
                          'Repetir test con las preguntas incorrectas',
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpace.xl),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Volver al inicio'),
                    ),
                    const SizedBox(height: 16),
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

/// The quiet «I don't remember» way out: present, never louder than an answer.
class _NoRecallChip extends StatelessWidget {
  const _NoRecallChip({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerRight,
    child: Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: 48,
          child: Center(
            child: AnimatedOpacity(
              opacity: onTap == null ? .5 : 1,
              duration: FlowMotion.of(context, FlowMotion.standard),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: FlowColors.raised.withValues(alpha: .7),
                  border: Border.all(color: FlowColors.line),
                  borderRadius: BorderRadius.circular(FlowRadius.chip),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.help_outline_rounded,
                      size: 16,
                      color: FlowColors.mist,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      label,
                      style: const TextStyle(
                        fontFamily: 'Elemental',
                        fontSize: 13,
                        color: FlowColors.mist,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
