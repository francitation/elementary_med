import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:path_provider/path_provider.dart';
import '../domain/models.dart';
import '../domain/policy.dart';
import '../domain/learning_levels.dart';
import '../domain/story_mode.dart';
import '../domain/learning_reports.dart';

part 'database.g.dart';

class SessionRows extends Table {
  TextColumn get id => text()();
  TextColumn get payload => text()();
  BoolColumn get completed => boolean()();
  IntColumn get updatedAt => integer()();
  @override
  Set<Column> get primaryKey => {id};
}

class AttemptRows extends Table {
  TextColumn get id => text()();
  TextColumn get sessionId => text().references(SessionRows, #id)();
  TextColumn get payload => text()();
  IntColumn get recordedAt => integer()();
  @override
  Set<Column> get primaryKey => {id};
}

class ReviewFlagRows extends Table {
  TextColumn get id => text()();
  TextColumn get payload => text()();
  IntColumn get recordedAt => integer()();
  @override
  Set<Column> get primaryKey => {id};
}

/// Snapshot auditable del rendimiento agregado por concepto y habilidad.
/// Los intentos siguen siendo la fuente de verdad y permiten reconstruirlo.
class PerformanceRows extends Table {
  TextColumn get key => text()();
  TextColumn get payload => text()();
  IntColumn get updatedAt => integer()();
  @override
  Set<Column> get primaryKey => {key};
}

abstract interface class StudyRepository {
  Future<List<Attempt>> history();
  Future<StudySession?> activeSession();
  Future<void> save(
    StudySession session, {
    Attempt? attempt,
    String? levelMilestonesPayload,
    String? storyProgressPayload,
  });
}

@DriftDatabase(
  tables: [SessionRows, AttemptRows, ReviewFlagRows, PerformanceRows],
)
class AppDatabase extends _$AppDatabase implements StudyRepository {
  AppDatabase([QueryExecutor? executor])
    : super(
        executor ??
            driftDatabase(
              // Content previews and the personal build must share one stable
              // database. The content flag changes which questions are
              // eligible, never where progress is stored.
              name: 'medicina_elemental',
              native: const DriftNativeOptions(
                databaseDirectory: getApplicationSupportDirectory,
              ),
            ),
      );
  @override
  int get schemaVersion => 7;
  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      if (from < 2) await m.createTable(performanceRows);
      if (from < 3) {
        await customStatement(
          '''CREATE TABLE IF NOT EXISTS personal_score_records (
          session_id TEXT PRIMARY KEY NOT NULL,
          score INTEGER NOT NULL,
          completed_at INTEGER NOT NULL,
          level INTEGER NOT NULL,
          mode TEXT NOT NULL,
          question_limit INTEGER NOT NULL,
          answered_count INTEGER NOT NULL,
          score_policy_version TEXT NOT NULL,
          category_key TEXT NOT NULL
        )''',
        );
      }
      if (from < 4) await _migrateLearningLevelOrder();
      if (from < 5) {
        await customStatement(
          '''CREATE TABLE IF NOT EXISTS story_stage_progress (
          world_id TEXT NOT NULL, stage_id TEXT NOT NULL, payload TEXT NOT NULL,
          updated_at INTEGER NOT NULL, PRIMARY KEY (world_id, stage_id))''',
        );
      }
      if (from < 6) await _createLearningReportTables();
      if (from < 7) await _createLearningReportTables();
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement(
        'CREATE TABLE IF NOT EXISTS review_flag_rows (id TEXT NOT NULL PRIMARY KEY, payload TEXT NOT NULL, recorded_at INTEGER NOT NULL)',
      );
      // Configuración local versionada sin mezclarla con el historial de
      // respuestas. La tabla es idempotente y permite añadir preferencias
      // sin reconstruir ni sobrescribir el progreso existente.
      await customStatement(
        'CREATE TABLE IF NOT EXISTS app_config_rows (key TEXT NOT NULL PRIMARY KEY, payload TEXT NOT NULL, updated_at INTEGER NOT NULL)',
      );
      await customStatement('''CREATE TABLE IF NOT EXISTS story_stage_progress (
        world_id TEXT NOT NULL, stage_id TEXT NOT NULL, payload TEXT NOT NULL,
        updated_at INTEGER NOT NULL, PRIMARY KEY (world_id, stage_id))''');
      // Reconstruir los snapshots al abrir una base que proviene del esquema
      // 1 evita que la migración parezca haber perdido progreso.
      if ((details.versionBefore ?? 0) < 2) await _refreshPerformanceRows();
      await customStatement(
        '''CREATE TABLE IF NOT EXISTS personal_score_records (
        session_id TEXT PRIMARY KEY NOT NULL, score INTEGER NOT NULL,
        completed_at INTEGER NOT NULL, level INTEGER NOT NULL, mode TEXT NOT NULL,
        question_limit INTEGER NOT NULL, answered_count INTEGER NOT NULL,
        score_policy_version TEXT NOT NULL, category_key TEXT NOT NULL)''',
      );
      await _createLearningReportTables();
      await _reconcileClinicalReports();
    },
  );
  @override
  Future<List<Attempt>> history() async {
    final rows = await (select(
      attemptRows,
    )..orderBy([(t) => OrderingTerm.asc(t.recordedAt)])).get();
    return rows.map((r) => Attempt.fromJson(jsonDecode(r.payload))).toList();
  }

  @override
  Future<StudySession?> activeSession() async {
    final row =
        await (select(sessionRows)
              ..where((t) => t.completed.equals(false))
              ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])
              ..limit(1))
            .getSingleOrNull();
    return row == null ? null : StudySession.fromJson(jsonDecode(row.payload));
  }

  @override
  Future<void> save(
    StudySession session, {
    Attempt? attempt,
    String? levelMilestonesPayload,
    String? storyProgressPayload,
  }) async {
    String? newReport;
    await transaction(() async {
      await into(sessionRows).insertOnConflictUpdate(
        SessionRowsCompanion.insert(
          id: session.id,
          payload: jsonEncode(session.toJson()),
          completed: session.completed,
          updatedAt: DateTime.now().microsecondsSinceEpoch,
        ),
      );
      if (attempt != null) {
        if (attempt.sessionId != session.id) {
          throw ArgumentError('El intento pertenece a otra sesión.');
        }
        await into(attemptRows).insert(
          AttemptRowsCompanion.insert(
            id: attempt.id,
            sessionId: session.id,
            payload: jsonEncode(attempt.toJson()),
            recordedAt: attempt.at.microsecondsSinceEpoch,
          ),
          mode: InsertMode.insertOrIgnore,
        );
        await _refreshPerformanceRows();
      }
      if (levelMilestonesPayload != null) {
        await customStatement(
          'INSERT INTO app_config_rows (key, payload, updated_at) VALUES (?, ?, ?) '
          'ON CONFLICT(key) DO UPDATE SET payload = excluded.payload, updated_at = excluded.updated_at',
          [
            'level_progress_milestones',
            levelMilestonesPayload,
            DateTime.now().microsecondsSinceEpoch,
          ],
        );
      }
      if (storyProgressPayload != null) {
        final progress = StoryStageProgress.fromJson(
          Map<String, dynamic>.from(jsonDecode(storyProgressPayload) as Map),
        );
        await customStatement(
          '''INSERT INTO story_stage_progress (world_id, stage_id, payload, updated_at)
        VALUES (?, ?, ?, ?) ON CONFLICT(world_id, stage_id) DO UPDATE SET
        payload = excluded.payload, updated_at = excluded.updated_at''',
          [
            progress.worldId,
            progress.stageId,
            storyProgressPayload,
            DateTime.now().microsecondsSinceEpoch,
          ],
        );
      }
      if (session.completed &&
          session.completedAt != null &&
          session.finished &&
          session.scoreEnabled &&
          session.purpose != 'story' &&
          session.level != null) {
        await _recordPersonalScore(session);
      }
      if (_isReportableClinicalSession(session)) {
        newReport = await _reconcileClinicalReports(
          completedSessionId: session.id,
        );
      }
    });
    if (newReport != null) onLearningReportReady?.call(newReport!);
  }

  void Function(String reportId)? onLearningReportReady;

  Future<void> _createLearningReportTables() async {
    await customStatement(
      '''CREATE TABLE IF NOT EXISTS clinical_learning_reports (
      id TEXT NOT NULL PRIMARY KEY, block_key TEXT NOT NULL UNIQUE,
      payload TEXT NOT NULL, generated_at INTEGER NOT NULL, period_id TEXT)''',
    );
    await customStatement(
      '''CREATE TABLE IF NOT EXISTS clinical_learning_periods (
      id TEXT NOT NULL PRIMARY KEY, payload TEXT NOT NULL,
      started_at INTEGER NOT NULL, ended_at INTEGER)''',
    );
    await customStatement(
      '''CREATE TABLE IF NOT EXISTS clinical_learning_blocks (
      block_key TEXT NOT NULL PRIMARY KEY, report_id TEXT NOT NULL,
      created_at INTEGER NOT NULL)''',
    );
    await customStatement('''INSERT OR IGNORE INTO clinical_learning_blocks
      (block_key, report_id, created_at)
      SELECT block_key, id, generated_at FROM clinical_learning_reports''');
  }

  bool _isReportableClinicalSession(StudySession s) =>
      s.moduleId == 'clinical' &&
      s.purpose == 'practice' &&
      s.completed &&
      s.finished &&
      s.attempts.isNotEmpty &&
      s.completionReason != 'manual' &&
      s.completedAt != null;

  Future<String?> _reconcileClinicalReports({
    String? completedSessionId,
  }) async {
    String? newReport;
    final rows = await customSelect(
      'SELECT payload FROM session_rows WHERE completed = 1',
    ).get();
    final sessions = <StudySession>[];
    for (final row in rows) {
      try {
        final s = StudySession.fromJson(
          Map<String, dynamic>.from(
            jsonDecode(row.read<String>('payload')) as Map,
          ),
        );
        if (_isReportableClinicalSession(s)) sessions.add(s);
      } catch (_) {}
    }
    sessions.sort((a, b) {
      final byDate = a.completedAt!.compareTo(b.completedAt!);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
    final eligibleIds = sessions.map((s) => s.id).toSet();
    final attempts = <String, Attempt>{};
    for (final row in await select(attemptRows).get()) {
      if (!eligibleIds.contains(row.sessionId)) continue;
      try {
        final a = Attempt.fromJson(jsonDecode(row.payload));
        attempts[a.id] = a;
      } catch (_) {}
    }
    // Older snapshots can contain recoverable attempts even if the separate
    // attempt rows were not present yet.
    for (final s in sessions) {
      for (final a in s.attempts) {
        attempts.putIfAbsent(a.id, () => a);
      }
    }
    for (var start = 0; start + 10 <= sessions.length; start += 10) {
      final block = sessions.sublist(start, start + 10);
      final ids = block.map((s) => s.id).toList();
      final blockKey = jsonEncode(ids);
      if ((await customSelect(
        'SELECT block_key FROM clinical_learning_blocks WHERE block_key = ? LIMIT 1',
        variables: [Variable.withString(blockKey)],
      ).get()).isNotEmpty) {
        continue;
      }
      final active = await customSelect(
        'SELECT id, payload FROM clinical_learning_periods WHERE ended_at IS NULL ORDER BY started_at DESC LIMIT 1',
      ).get();
      final periodId = active.isEmpty ? null : active.first.read<String>('id');
      final generatedAt = DateTime.now().toUtc();
      final id = 'clinical-block-${ids.first}-${ids.last}';
      final report = {
        'formatVersion': 1,
        'id': id,
        'sessionIds': ids,
        'generatedAt': generatedAt.toIso8601String(),
        ...ClinicalReportBuilder.build(
          sessions: block,
          attempts: attempts.values.toList(),
        ),
      };
      await customStatement(
        'INSERT INTO clinical_learning_reports (id, block_key, payload, generated_at, period_id) VALUES (?, ?, ?, ?, ?)',
        [
          id,
          blockKey,
          jsonEncode(report),
          generatedAt.microsecondsSinceEpoch,
          periodId,
        ],
      );
      await customStatement(
        'INSERT INTO clinical_learning_blocks (block_key, report_id, created_at) VALUES (?, ?, ?)',
        [blockKey, id, generatedAt.microsecondsSinceEpoch],
      );
      if (ids.last == completedSessionId) newReport = id;
      if (periodId != null) {
        final period = Map<String, dynamic>.from(
          jsonDecode(active.first.read<String>('payload')) as Map,
        );
        final reportIds = List<String>.from(period['reportIds'] ?? const []);
        reportIds.add(id);
        period['reportIds'] = reportIds;
        await customStatement(
          'UPDATE clinical_learning_periods SET payload = ? WHERE id = ?',
          [jsonEncode(period), periodId],
        );
      }
      await customStatement('''
        DELETE FROM clinical_learning_reports
        WHERE period_id IS NULL AND id NOT IN (
          SELECT id FROM clinical_learning_reports
          ORDER BY generated_at DESC, rowid DESC LIMIT 2
        )
      ''');
    }
    return newReport;
  }

  Future<void> reconcileLearningReports() async {
    await transaction(_reconcileClinicalReports);
  }

  Future<Map<String, dynamic>> learningReportState() async {
    await reconcileLearningReports();
    final reportRows = await customSelect(
      'SELECT payload FROM clinical_learning_reports ORDER BY generated_at DESC, rowid DESC LIMIT 2',
    ).get();
    final periodRows = await customSelect(
      'SELECT id, payload, ended_at FROM clinical_learning_periods ORDER BY started_at DESC',
    ).get();
    final completedTowardNext = _reportProgress(
      await _completedReportSessions.get(),
    );
    final periods = [
      for (final row in periodRows)
        {
          'id': row.read<String>('id'),
          'ended': row.read<int?>('ended_at') != null,
          ...Map<String, dynamic>.from(
            jsonDecode(row.read<String>('payload')) as Map,
          ),
        },
    ];
    return {
      'completedTowardNext': completedTowardNext,
      'reports': reportRows
          .map((r) => jsonDecode(r.read<String>('payload')))
          .toList(),
      'periods': periods,
      'accumulativeActive': periods.any((p) => p['ended'] == false),
    };
  }

  Selectable<QueryRow> get _completedReportSessions => customSelect(
    'SELECT payload FROM session_rows WHERE completed = 1',
    readsFrom: {sessionRows},
  );

  Stream<int> watchLearningReportProgress() =>
      _completedReportSessions.watch().map(_reportProgress).distinct();

  int _reportProgress(List<QueryRow> rows) {
    var completed = 0;
    for (final row in rows) {
      try {
        if (_isReportableClinicalSession(
          StudySession.fromJson(jsonDecode(row.read<String>('payload'))),
        )) {
          completed++;
        }
      } catch (_) {}
    }
    return completed % 10;
  }

  Future<void> startLearningReportPeriod() => transaction(() async {
    if ((await customSelect(
      'SELECT id FROM clinical_learning_periods WHERE ended_at IS NULL LIMIT 1',
    ).get()).isNotEmpty) {
      return;
    }
    final latest = await customSelect(
      'SELECT id FROM clinical_learning_reports ORDER BY generated_at DESC LIMIT 1',
    ).get();
    final id = 'clinical-period-${DateTime.now().microsecondsSinceEpoch}';
    final reportIds = latest.isEmpty
        ? <String>[]
        : [latest.first.read<String>('id')];
    final started = DateTime.now().toUtc();
    await customStatement(
      'INSERT INTO clinical_learning_periods (id, payload, started_at, ended_at) VALUES (?, ?, ?, NULL)',
      [
        id,
        jsonEncode({'reportIds': reportIds}),
        started.microsecondsSinceEpoch,
      ],
    );
    if (reportIds.isNotEmpty) {
      await customStatement(
        'UPDATE clinical_learning_reports SET period_id = ? WHERE id = ?',
        [id, reportIds.first],
      );
    }
  });

  Future<void> stopLearningReportPeriod() => transaction(() async {
    await customStatement(
      'UPDATE clinical_learning_periods SET ended_at = ? WHERE ended_at IS NULL',
      [DateTime.now().toUtc().microsecondsSinceEpoch],
    );
  });

  Future<Map<String, dynamic>?> learningReport(String id) async {
    final rows = await customSelect(
      'SELECT payload FROM clinical_learning_reports WHERE id = ? LIMIT 1',
      variables: [Variable.withString(id)],
    ).get();
    return rows.isEmpty
        ? null
        : Map<String, dynamic>.from(
            jsonDecode(rows.first.read<String>('payload')) as Map,
          );
  }

  Future<Map<String, dynamic>?> learningPeriod(String id) async {
    final rows = await customSelect(
      'SELECT payload, started_at, ended_at FROM clinical_learning_periods WHERE id = ? LIMIT 1',
      variables: [Variable.withString(id)],
    ).get();
    if (rows.isEmpty) return null;
    final period = Map<String, dynamic>.from(
      jsonDecode(rows.first.read<String>('payload')) as Map,
    );
    final reports = <Map<String, dynamic>>[];
    for (final reportId in List<String>.from(period['reportIds'] ?? const [])) {
      final report = await learningReport(reportId);
      if (report != null) reports.add(report);
    }
    return {
      'id': id,
      ...period,
      'startedAt': DateTime.fromMicrosecondsSinceEpoch(
        rows.first.read<int>('started_at'),
        isUtc: true,
      ).toIso8601String(),
      'endedAt': rows.first.read<int?>('ended_at') == null
          ? null
          : DateTime.fromMicrosecondsSinceEpoch(
              rows.first.read<int>('ended_at'),
              isUtc: true,
            ).toIso8601String(),
      'reports': reports,
    };
  }

  Future<List<StoryStageProgress>> storyProgress(String worldId) async {
    final rows = await customSelect(
      'SELECT payload FROM story_stage_progress WHERE world_id = ? ORDER BY stage_id',
      variables: [Variable.withString(worldId)],
    ).get();
    return rows
        .map(
          (row) => StoryStageProgress.fromJson(
            Map<String, dynamic>.from(
              jsonDecode(row.read<String>('payload')) as Map,
            ),
          ),
        )
        .toList();
  }

  Future<void> _recordPersonalScore(StudySession session) async {
    final key = '${session.level}|${session.mode}|${session.limit}';
    await customStatement(
      '''INSERT OR IGNORE INTO personal_score_records
      (session_id, score, completed_at, level, mode, question_limit, answered_count, score_policy_version, category_key)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)''',
      [
        session.id,
        session.sessionScore,
        session.completedAt!.microsecondsSinceEpoch,
        session.level,
        session.mode,
        session.limit,
        session.attempts.length,
        session.scorePolicyVersion,
        key,
      ],
    );
    final rows = await customSelect(
      '''SELECT session_id FROM personal_score_records
      WHERE category_key = ? ORDER BY score DESC, completed_at ASC, session_id ASC''',
      variables: [Variable.withString(key)],
    ).get();
    if (rows.length > 10) {
      for (final row in rows.skip(10)) {
        await customStatement(
          'DELETE FROM personal_score_records WHERE session_id = ?',
          [row.read<String>('session_id')],
        );
      }
    }
  }

  Future<List<PersonalScoreRecord>> personalScores({
    String? categoryKey,
  }) async {
    final where = categoryKey == null ? '' : ' WHERE category_key = ?';
    final variables = categoryKey == null
        ? <Variable<Object>>[]
        : [Variable.withString(categoryKey)];
    final rows = await customSelect(
      '''SELECT * FROM personal_score_records$where
      ORDER BY category_key ASC, score DESC, completed_at ASC, session_id ASC''',
      variables: variables,
    ).get();
    return rows
        .map(
          (r) => PersonalScoreRecord(
            sessionId: r.read<String>('session_id'),
            score: r.read<int>('score'),
            completedAt: DateTime.fromMicrosecondsSinceEpoch(
              r.read<int>('completed_at'),
              isUtc: true,
            ),
            level: r.read<int>('level'),
            mode: r.read<String>('mode'),
            questionLimit: r.read<int>('question_limit'),
            answeredCount: r.read<int>('answered_count'),
            scorePolicyVersion: r.read<String>('score_policy_version'),
          ),
        )
        .toList();
  }

  Future<void> _refreshPerformanceRows() async {
    final rows = await select(attemptRows).get();
    final rawPolicy = await readConfig('learning_policy');
    var policy = LearningPolicy.defaults;
    if (rawPolicy != null) {
      try {
        policy = LearningPolicy.fromJson(jsonDecode(rawPolicy));
      } catch (_) {
        policy = LearningPolicy.defaults;
      }
    }
    final performance = ConceptSkillPerformance.index(
      rows.map((row) => Attempt.fromJson(jsonDecode(row.payload))),
      policy: policy,
    );
    await delete(performanceRows).go();
    final updatedAt = DateTime.now().microsecondsSinceEpoch;
    for (final item in performance.values) {
      await into(performanceRows).insertOnConflictUpdate(
        PerformanceRowsCompanion.insert(
          key: '${item.conceptId}|${item.skillId}',
          payload: jsonEncode(item.toJson()),
          updatedAt: updatedAt,
        ),
      );
    }
  }

  int _remapLevel(int level) => LearningLevels.fromPreviousOrder(level);

  void _remapQuestionJson(dynamic value) {
    if (value is! Map) return;
    final level = value['level'];
    if (level is num) value['level'] = _remapLevel(level.toInt());
  }

  void _remapAttemptJson(dynamic value) {
    if (value is! Map) return;
    _remapQuestionJson(value['question']);
  }

  Map<String, dynamic>? _remapPolicyPayload(String key, String payload) {
    final decoded = jsonDecode(payload);
    if (decoded is! Map) return null;
    final value = Map<String, dynamic>.from(decoded);
    if (key == 'learning_policy') {
      final rawTargets = value['responseTargetMs'];
      if (rawTargets is Map) {
        final targets = <String, dynamic>{};
        for (final entry in rawTargets.entries) {
          final oldLevel = int.tryParse(entry.key.toString());
          final newLevel = oldLevel == null ? null : _remapLevel(oldLevel);
          targets[(newLevel ?? entry.key).toString()] = entry.value;
        }
        value['responseTargetMs'] = targets;
      }
      value['version'] = '2026-09-23.level-order-1';
      return value;
    }
    if (key == 'level_progress_policy') {
      final rawLevels = value['byLevel'];
      if (rawLevels is Map) {
        final levels = <String, dynamic>{};
        for (final entry in rawLevels.entries) {
          final oldLevel = int.tryParse(entry.key.toString());
          final newLevel = oldLevel == null ? null : _remapLevel(oldLevel);
          levels[(newLevel ?? entry.key).toString()] = entry.value;
        }
        value['byLevel'] = levels;
      }
      value['version'] = '2026-09-23.level-order-1';
      return value;
    }
    return null;
  }

  /// Reorders saved level numbers while retaining each question's original
  /// prompt, answer, response, timing, and confidence. Drift runs onUpgrade
  /// transactionally, so a decoding or write failure rolls the migration back.
  Future<void> _migrateLearningLevelOrder() async {
    await customStatement('''CREATE TABLE IF NOT EXISTS app_config_rows (
      key TEXT NOT NULL PRIMARY KEY,
      payload TEXT NOT NULL,
      updated_at INTEGER NOT NULL
    )''');
    await customStatement('''CREATE TABLE IF NOT EXISTS review_flag_rows (
      id TEXT NOT NULL PRIMARY KEY,
      payload TEXT NOT NULL,
      recorded_at INTEGER NOT NULL
    )''');

    final sessions = await select(sessionRows).get();
    for (final row in sessions) {
      final value = Map<String, dynamic>.from(jsonDecode(row.payload) as Map);
      final level = value['level'];
      if (level is num) value['level'] = _remapLevel(level.toInt());
      _remapQuestionJson(value['question']);
      final attempts = value['attempts'];
      if (attempts is List) {
        for (final attempt in attempts) {
          _remapAttemptJson(attempt);
        }
      }
      await customStatement(
        'UPDATE session_rows SET payload = ? WHERE id = ?',
        [jsonEncode(value), row.id],
      );
    }

    final attempts = await select(attemptRows).get();
    for (final row in attempts) {
      final value = Map<String, dynamic>.from(jsonDecode(row.payload) as Map);
      _remapAttemptJson(value);
      await customStatement(
        'UPDATE attempt_rows SET payload = ? WHERE id = ?',
        [jsonEncode(value), row.id],
      );
    }

    final flags = await select(reviewFlagRows).get();
    for (final row in flags) {
      final value = Map<String, dynamic>.from(jsonDecode(row.payload) as Map);
      final level = value['level'];
      if (level is num) value['level'] = _remapLevel(level.toInt());
      await customStatement(
        'UPDATE review_flag_rows SET payload = ? WHERE id = ?',
        [jsonEncode(value), row.id],
      );
    }

    final records = await customSelect(
      'SELECT session_id, level, category_key FROM personal_score_records',
    ).get();
    for (final row in records) {
      final oldLevel = row.read<int>('level');
      final newLevel = _remapLevel(oldLevel);
      if (newLevel == oldLevel) continue;
      final oldKey = row.read<String>('category_key');
      final suffix = oldKey.startsWith('$oldLevel|')
          ? oldKey.substring(oldLevel.toString().length)
          : '|';
      await customStatement(
        'UPDATE personal_score_records SET level = ?, category_key = ? WHERE session_id = ?',
        [newLevel, '$newLevel$suffix', row.read<String>('session_id')],
      );
    }

    final configs = await customSelect(
      "SELECT key, payload, updated_at FROM app_config_rows WHERE key IN ('learning_policy', 'level_progress_policy')",
    ).get();
    for (final row in configs) {
      final key = row.read<String>('key');
      final mapped = _remapPolicyPayload(key, row.read<String>('payload'));
      if (mapped == null) continue;
      await customStatement(
        'UPDATE app_config_rows SET payload = ?, updated_at = ? WHERE key = ?',
        [jsonEncode(mapped), DateTime.now().microsecondsSinceEpoch, key],
      );
    }

    await customStatement('''INSERT OR REPLACE INTO app_config_rows
      (key, payload, updated_at)
      SELECT 'level_progress_milestones_before_level_order_2026_09', payload, updated_at
      FROM app_config_rows WHERE key = 'level_progress_milestones' ''');
    await customStatement(
      "DELETE FROM app_config_rows WHERE key = 'level_progress_milestones'",
    );
    await _refreshPerformanceRows();
  }

  Future<Map<String, ConceptSkillPerformance>> storedPerformance() async {
    final rows = await select(performanceRows).get();
    return {
      for (final row in rows)
        row.key: ConceptSkillPerformance.fromJson(jsonDecode(row.payload)),
    };
  }

  Future<String?> readConfig(String key) async {
    final rows = await customSelect(
      'SELECT payload FROM app_config_rows WHERE key = ? LIMIT 1',
      variables: [Variable.withString(key)],
    ).get();
    return rows.isEmpty ? null : rows.first.read<String>('payload');
  }

  Future<void> writeConfig(String key, String payload) async {
    await customStatement(
      'INSERT INTO app_config_rows (key, payload, updated_at) VALUES (?, ?, ?) '
      'ON CONFLICT(key) DO UPDATE SET payload = excluded.payload, updated_at = excluded.updated_at',
      [key, payload, DateTime.now().microsecondsSinceEpoch],
    );
  }

  Future<List<ReviewFlag>> flags() async {
    final rows = await (select(
      reviewFlagRows,
    )..orderBy([(t) => OrderingTerm.desc(t.recordedAt)])).get();
    return rows.map((r) => ReviewFlag.fromJson(jsonDecode(r.payload))).toList();
  }

  Future<void> saveFlag(ReviewFlag flag) async {
    await into(reviewFlagRows).insertOnConflictUpdate(
      ReviewFlagRowsCompanion.insert(
        id: flag.id,
        payload: jsonEncode(flag.toJson()),
        recordedAt: flag.at.microsecondsSinceEpoch,
      ),
    );
  }

  Future<void> updateAttempt(Attempt attempt) async {
    await (update(attemptRows)..where((t) => t.id.equals(attempt.id))).write(
      AttemptRowsCompanion(
        payload: Value(jsonEncode(attempt.toJson())),
        recordedAt: Value(attempt.at.microsecondsSinceEpoch),
      ),
    );
  }
}
