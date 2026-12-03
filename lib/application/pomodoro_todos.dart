import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../data/database.dart';

enum PomodoroTodoType { study, breakTime }

class PomodoroTodo {
  const PomodoroTodo({
    required this.id,
    required this.title,
    required this.type,
    required this.completed,
    required this.createdAt,
  });

  final String id;
  final String title;
  final PomodoroTodoType type;
  final bool completed;
  final DateTime createdAt;

  PomodoroTodo copyWith({bool? completed}) => PomodoroTodo(
    id: id,
    title: title,
    type: type,
    completed: completed ?? this.completed,
    createdAt: createdAt,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'type': type.name,
    'completed': completed,
    'createdAt': createdAt.toIso8601String(),
  };

  factory PomodoroTodo.fromJson(Map<String, dynamic> json) => PomodoroTodo(
    id: json['id'] as String,
    title: json['title'] as String,
    type: PomodoroTodoType.values.firstWhere(
      (value) => value.name == json['type'],
      orElse: () => PomodoroTodoType.study,
    ),
    completed: json['completed'] as bool? ?? false,
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '') ??
        DateTime.fromMillisecondsSinceEpoch(0),
  );
}

/// Persistent, lightweight task lists for the study and break parts of Pomodoro.
class PomodoroTodoStore extends ChangeNotifier {
  PomodoroTodoStore({this.database});

  final AppDatabase? database;
  static const _configKey = 'pomodoro_todos_v1';

  final List<PomodoroTodo> _items = [];
  bool loading = true;

  List<PomodoroTodo> itemsFor(PomodoroTodoType type) =>
      _items.where((item) => item.type == type).toList()..sort((a, b) {
        if (a.completed != b.completed) return a.completed ? 1 : -1;
        return a.createdAt.compareTo(b.createdAt);
      });

  Future<void> load() async {
    try {
      final raw = await database?.readConfig(_configKey);
      if (raw != null) {
        final decoded = jsonDecode(raw) as List<dynamic>;
        _items
          ..clear()
          ..addAll(
            decoded.map(
              (item) => PomodoroTodo.fromJson(item as Map<String, dynamic>),
            ),
          );
      }
    } catch (_) {
      // A malformed task list should not prevent the app or Pomodoro opening.
    }
    loading = false;
    notifyListeners();
  }

  Future<void> add(String title, PomodoroTodoType type) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return;
    final now = DateTime.now();
    _items.add(
      PomodoroTodo(
        id: '${now.microsecondsSinceEpoch}_${_items.length}',
        title: cleanTitle,
        type: type,
        completed: false,
        createdAt: now,
      ),
    );
    await _persist();
    notifyListeners();
  }

  Future<void> setCompleted(String id, bool completed) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0 || _items[index].completed == completed) return;
    _items[index] = _items[index].copyWith(completed: completed);
    await _persist();
    notifyListeners();
  }

  Future<void> remove(String id) async {
    final lengthBefore = _items.length;
    _items.removeWhere((item) => item.id == id);
    if (lengthBefore == _items.length) return;
    await _persist();
    notifyListeners();
  }

  Future<void> _persist() async {
    await database?.writeConfig(
      _configKey,
      jsonEncode(_items.map((item) => item.toJson()).toList()),
    );
  }
}
