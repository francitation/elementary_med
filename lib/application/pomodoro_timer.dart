import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../data/database.dart';

const pomodoroChannel = MethodChannel('elementary/pomodoro');

enum PomodoroPhase {
  idle,
  studying,
  breakTime,
  readyForBreak,
  readyForStudy,
  pausedStudy,
  pausedBreak,
}

class PomodoroTimer extends ChangeNotifier {
  final AppDatabase? database;
  PomodoroTimer({this.database}) {
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  late final Timer _ticker;
  PomodoroPhase phase = PomodoroPhase.idle;
  DateTime? endAt;
  int pausedRemainingMs = 0;
  int breakMinutes = 5;
  int noticeId = 0;
  String? noticeMessage;
  String? noticeAction;
  bool loading = true;

  bool get isActive =>
      phase == PomodoroPhase.studying || phase == PomodoroPhase.breakTime;
  bool get isPaused =>
      phase == PomodoroPhase.pausedStudy || phase == PomodoroPhase.pausedBreak;

  int? get remainingMs {
    if (isPaused) return pausedRemainingMs;
    if (!isActive || endAt == null) return null;
    return endAt!
        .difference(DateTime.now())
        .inMilliseconds
        .clamp(0, 25 * 60 * 1000);
  }

  String get phaseLabel => switch (phase) {
    PomodoroPhase.studying || PomodoroPhase.pausedStudy => 'Estudio',
    PomodoroPhase.breakTime || PomodoroPhase.pausedBreak => 'Descanso',
    PomodoroPhase.readyForBreak => 'Bloque completado',
    PomodoroPhase.readyForStudy => 'Descanso completado',
    PomodoroPhase.idle => 'Pomodoro',
  };

  String formatRemaining([int? milliseconds]) {
    final ms = milliseconds ?? remainingMs ?? 0;
    final totalSeconds = (ms / 1000).ceil();
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  bool _disposed = false;

  Future<void> load() async {
    final raw = await database?.readConfig('pomodoro_timer');
    if (_disposed) return;
    if (raw != null) {
      try {
        final data = jsonDecode(raw) as Map<String, dynamic>;
        phase = PomodoroPhase.values.firstWhere(
          (value) => value.name == data['phase'],
          orElse: () => PomodoroPhase.idle,
        );
        endAt = DateTime.tryParse(data['endAt'] as String? ?? '')?.toLocal();
        pausedRemainingMs = (data['pausedRemainingMs'] as int?) ?? 0;
        breakMinutes = (data['breakMinutes'] as int? ?? 5) == 10 ? 10 : 5;
      } catch (_) {
        await _clearState();
      }
    }
    loading = false;
    if (isActive && (remainingMs ?? 0) == 0) {
      await _finishCurrentPhase();
    } else if (isActive && endAt != null) {
      await _scheduleAlarm();
    }
    if (!_disposed) notifyListeners();
  }

  Future<bool> requestExactAlarmAccess() async {
    try {
      return await pomodoroChannel.invokeMethod<bool>(
            'ensureExactAlarmAccess',
          ) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<bool> requestNotificationPermission() async {
    try {
      return await pomodoroChannel.invokeMethod<bool>('requestNotifications') ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> startStudy({int? selectedBreakMinutes}) async {
    if (selectedBreakMinutes == 5 || selectedBreakMinutes == 10) {
      breakMinutes = selectedBreakMinutes!;
    }
    await requestNotificationPermission();
    await requestExactAlarmAccess();
    await _begin(PomodoroPhase.studying, const Duration(minutes: 25));
  }

  Future<void> selectBreakMinutes(int minutes) async {
    if (minutes != 5 && minutes != 10) return;
    breakMinutes = minutes;
    await _persist();
    notifyListeners();
  }

  Future<void> startBreak() async {
    if (phase != PomodoroPhase.readyForBreak) return;
    await _begin(PomodoroPhase.breakTime, Duration(minutes: breakMinutes));
  }

  Future<void> startNextStudy() async {
    if (phase != PomodoroPhase.readyForStudy) return;
    await _begin(PomodoroPhase.studying, const Duration(minutes: 25));
  }

  Future<void> _begin(PomodoroPhase next, Duration duration) async {
    phase = next;
    pausedRemainingMs = 0;
    endAt = DateTime.now().add(duration);
    await _persist();
    await _scheduleAlarm();
    notifyListeners();
  }

  Future<void> pause() async {
    if (!isActive) return;
    pausedRemainingMs = remainingMs ?? 0;
    phase = phase == PomodoroPhase.studying
        ? PomodoroPhase.pausedStudy
        : PomodoroPhase.pausedBreak;
    endAt = null;
    await _cancelAlarm();
    await _persist();
    notifyListeners();
  }

  Future<void> resume() async {
    if (!isPaused || pausedRemainingMs <= 0) return;
    final next = phase == PomodoroPhase.pausedStudy
        ? PomodoroPhase.studying
        : PomodoroPhase.breakTime;
    await _begin(next, Duration(milliseconds: pausedRemainingMs));
  }

  Future<void> stop() async {
    phase = PomodoroPhase.idle;
    endAt = null;
    pausedRemainingMs = 0;
    noticeAction = null;
    await _cancelAlarm();
    await _clearState();
    notifyListeners();
  }

  void clearNotice() {
    noticeMessage = null;
    noticeAction = null;
  }

  void _tick() {
    if (isActive && (remainingMs ?? 0) == 0) {
      unawaited(_finishCurrentPhase());
    } else if (isActive) {
      notifyListeners();
    }
  }

  Future<void> _finishCurrentPhase() async {
    if (!isActive) return;
    final finishedStudy = phase == PomodoroPhase.studying;
    phase = finishedStudy
        ? PomodoroPhase.readyForBreak
        : PomodoroPhase.readyForStudy;
    endAt = null;
    pausedRemainingMs = 0;
    noticeMessage = finishedStudy
        ? 'Se cumplieron 25 minutos de estudio. Puedes iniciar un descanso de $breakMinutes minutos.'
        : 'Terminó el descanso. Cuando quieras, inicia otro bloque de 25 minutos.';
    noticeAction = finishedStudy ? 'break' : 'study';
    noticeId++;
    await _cancelAlarm();
    await _persist();
    await _showNotification(
      title: finishedStudy
          ? 'Bloque de estudio completado'
          : 'Descanso terminado',
      body: finishedStudy
          ? 'Cumpliste 25 minutos. Tu descanso de $breakMinutes minutos está listo.'
          : 'Tu descanso terminó. Puedes iniciar otro bloque cuando quieras.',
      isBreak: !finishedStudy,
    );
    notifyListeners();
  }

  Future<void> _scheduleAlarm() async {
    final deadline = endAt;
    if (deadline == null) return;
    try {
      await pomodoroChannel.invokeMethod<void>('schedule', {
        'endAt': deadline.millisecondsSinceEpoch,
        'isBreak': phase == PomodoroPhase.breakTime,
        'breakMinutes': breakMinutes,
      });
    } on PlatformException {
      // El reloj en pantalla sigue funcionando aunque Android rechace el aviso.
    } on MissingPluginException {
      // En pruebas de Flutter no existe el canal Android.
    }
  }

  Future<void> _cancelAlarm() async {
    try {
      await pomodoroChannel.invokeMethod<void>('cancel');
    } on PlatformException {
      // Cancelar una notificación no debe bloquear el temporizador.
    } on MissingPluginException {
      // No hay AlarmManager fuera de Android.
    }
  }

  Future<void> _showNotification({
    required String title,
    required String body,
    required bool isBreak,
  }) async {
    try {
      await pomodoroChannel.invokeMethod<void>('showNow', {
        'title': title,
        'body': body,
        'isBreak': isBreak,
      });
    } on PlatformException {
      // El aviso visual de la app permanece disponible.
    } on MissingPluginException {
      // Sólo Android presenta notificaciones del sistema.
    }
  }

  Future<void> _persist() async {
    await database?.writeConfig(
      'pomodoro_timer',
      jsonEncode({
        'phase': phase.name,
        'endAt': endAt?.toUtc().toIso8601String(),
        'pausedRemainingMs': pausedRemainingMs,
        'breakMinutes': breakMinutes,
      }),
    );
  }

  Future<void> _clearState() async {
    await database?.writeConfig(
      'pomodoro_timer',
      jsonEncode({'phase': PomodoroPhase.idle.name}),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker.cancel();
    super.dispose();
  }
}
