import 'dart:convert';

import 'models.dart';

class ClinicalLearningReport {
  final String id;
  final List<String> sessionIds;
  final DateTime generatedAt;
  final Map<String, dynamic> data;

  const ClinicalLearningReport({
    required this.id,
    required this.sessionIds,
    required this.generatedAt,
    required this.data,
  });

  Map<String, dynamic> toJson() => {
    'formatVersion': 1,
    'id': id,
    'sessionIds': sessionIds,
    'generatedAt': generatedAt.toIso8601String(),
    ...data,
  };

  factory ClinicalLearningReport.fromJson(Map<String, dynamic> json) =>
      ClinicalLearningReport(
        id: json['id'] as String,
        sessionIds: List<String>.from(json['sessionIds'] as List),
        generatedAt: DateTime.parse(json['generatedAt'] as String),
        data: Map<String, dynamic>.from(json)
          ..removeWhere(
            (key, _) =>
                key == 'formatVersion' ||
                key == 'id' ||
                key == 'sessionIds' ||
                key == 'generatedAt',
          ),
      );

  Map<String, String> toSharePayload() => {
    'json': const JsonEncoder.withIndent('  ').convert(toJson()),
    'markdown':
        '${toMarkdown()}\n\n'
        '## Solicitud de análisis\n'
        'Analiza mi rendimiento de Elementary•med. Identifica fortalezas, '
        'errores recurrentes y prioridades de repaso para el EUNACOM. '
        'Explica por qué son correctas las respuestas y considera el tamaño '
        'de la muestra y los cambios entre sesiones.\n',
  };

  String toMarkdown() {
    final metrics = Map<String, dynamic>.from(data['metrics'] as Map);
    final sessions = (data['sessions'] as List).cast<Map>();
    final signals = Map<String, dynamic>.from(data['signals'] as Map);
    final out = StringBuffer()
      ..writeln('# Informe de aprendizaje · Clínica')
      ..writeln()
      ..writeln('Período: ${data['periodStart']} — ${data['periodEnd']}')
      ..writeln('Sesiones: ${sessionIds.length} · ID del informe: $id')
      ..writeln()
      ..writeln('## Estadísticas')
      ..writeln('- Todos los intentos: ${metrics['attempts']}')
      ..writeln(
        '- Aciertos: ${metrics['correct']} · Errores: ${metrics['incorrect']} · Precisión: ${metrics['accuracyPercent']}%',
      )
      ..writeln(
        '- Preguntas únicas (primer intento): ${metrics['uniqueQuestions']} · Repeticiones: ${metrics['repeats']}',
      )
      ..writeln(
        '- Primer intento por pregunta: ${_metricLine(metrics['uniqueQuestionPerformance'] as Map)}',
      )
      ..writeln(
        '- No recuerdo: ${metrics['noRecall']} · Tiempo agotado: ${metrics['timeouts']}',
      )
      ..writeln()
      ..writeln('## Evolución por sesión');
    for (final session in sessions) {
      final stats = Map<String, dynamic>.from(session['metrics'] as Map);
      out.writeln(
        '- ${session['completedAt']}: ${stats['correct']}/${stats['attempts']} aciertos (${stats['accuracyPercent']}%), ${stats['noRecall']} «No recuerdo», ${stats['timeouts']} tiempos agotados.',
      );
    }
    out
      ..writeln()
      ..writeln('## Rendimiento por materia y nivel');
    for (final entry in (data['byTheme'] as Map).entries) {
      out.writeln('- Tema ${entry.key}: ${_metricLine(entry.value as Map)}');
    }
    for (final entry in (data['byLevel'] as Map).entries) {
      out.writeln('- Nivel ${entry.key}: ${_metricLine(entry.value as Map)}');
    }
    out
      ..writeln()
      ..writeln('## Rendimiento por categoría');
    for (final entry
        in (data['byAnalysisCategory'] as Map? ?? const {}).entries) {
      out.writeln('- ${entry.key}: ${_metricLine(entry.value as Map)}');
    }
    final attempts = (data['attempts'] as List).cast<Map>();
    final unique = <Object?, Map>{};
    for (final attempt in attempts) {
      unique.putIfAbsent(attempt['questionId'], () => attempt);
    }
    out
      ..writeln()
      ..writeln('## Categoría de cada pregunta respondida');
    for (final attempt in unique.values) {
      out.writeln(
        '- **${attempt['taxonomy']?['analysisCategory'] ?? 'Sin clasificar'}** · ${attempt['prompt']}',
      );
    }
    out
      ..writeln()
      ..writeln('## Patrones observados')
      ..writeln(
        '- Errores aislados: ${(signals['isolatedErrors'] as List).length}',
      )
      ..writeln(
        '- Preguntas con errores repetidos: ${(signals['repeatedQuestionErrors'] as List).length}',
      )
      ..writeln(
        '- Conceptos compartidos con errores: ${(signals['recurringConceptErrors'] as List).length}',
      )
      ..writeln(
        '- Mejoras confirmadas: ${(signals['confirmedImprovements'] as List).length}',
      )
      ..writeln(
        '- Retrocesos confirmados: ${(signals['confirmedRegressions'] as List).length}',
      )
      ..writeln(
        '- Fortalezas sostenidas: ${(signals['sustainedStrengths'] as List).length}',
      )
      ..writeln()
      ..writeln('Evidencia:');
    for (final item
        in (signals['repeatedQuestionErrors'] as List).cast<Map>()) {
      out.writeln(
        '- Pregunta ${item['questionId']}: ${item['errors']} errores en ${item['attempts']} intentos.',
      );
    }
    for (final item
        in (signals['recurringConceptErrors'] as List).cast<Map>()) {
      out.writeln(
        '- Concepto ${item['concept']}: ${item['errors']} errores en ${item['questionCount']} preguntas distintas.',
      );
    }
    for (final item in (signals['confirmedImprovements'] as List).cast<Map>()) {
      out.writeln(
        '- Mejora confirmada en ${item['questionId']}; evidencia en las sesiones ${item['sessions']}.',
      );
    }
    for (final item in (signals['confirmedRegressions'] as List).cast<Map>()) {
      out.writeln(
        '- Retroceso confirmado en ${item['questionId']}; evidencia en las sesiones ${item['sessions']}.',
      );
    }
    for (final item in (signals['sustainedStrengths'] as List).cast<Map>()) {
      out.writeln(
        '- Fortaleza sostenida en ${item['questionId']}: ${item['correct']} aciertos en ${item['sessions']} sesiones, sin errores en el bloque.',
      );
    }
    out
      ..writeln()
      ..writeln('## Preguntas falladas');
    for (final a in attempts.where((item) => item['correct'] != true)) {
      out
        ..writeln()
        ..writeln(
          '### ${a['questionCode'] ?? a['questionId']} · ${a['taxonomy']?['theme'] ?? 'Sin clasificar'}',
        )
        ..writeln('${a['prompt']}')
        ..writeln('')
        ..writeln('Alternativas:');
      for (final option in (a['options'] as List)) {
        out.writeln('- $option');
      }
      out
        ..writeln(
          '- Selección: ${a['selected'] ?? (a['timedOut'] == true ? 'Tiempo agotado' : 'No recuerdo')}',
        )
        ..writeln('- Respuesta correcta: ${a['correctAnswer']}')
        ..writeln('- Explicación: ${_emptyAsMissing(a['explanation'])}')
        ..writeln('- Procedencia: ${_emptyAsMissing(a['sources'])}')
        ..writeln('- Etiquetas: ${jsonEncode(a['taxonomy'])}')
        ..writeln(
          '- Resultado: ${a['correct'] == true ? 'correcta' : 'incorrecta'}; fecha ${a['at']}; tiempo ${a['elapsedMs'] ?? 'Sin dato'} ms',
        );
    }
    out
      ..writeln()
      ..writeln('## Instrucción para análisis externo')
      ..writeln(
        'Analiza patrones de aprendizaje sin inferir dominio a partir de muestras pequeñas. Distingue errores de diagnóstico, conducta, tratamiento e interpretación. Prioriza definiciones y mecanismos, criterios y confirmación, tratamiento y seguimiento, y complicaciones cuando las etiquetas o explicaciones disponibles lo permitan. Señala los datos faltantes y propone prioridades concretas para próximas sesiones EUNACOM.',
      );
    return out.toString();
  }

  static String _metricLine(Map value) =>
      '${value['correct']}/${value['attempts']} aciertos, ${value['incorrect']} errores, ${value['accuracyPercent']}%, n=${value['attempts']}';

  static String _emptyAsMissing(dynamic value) =>
      value == null || value.toString().trim().isEmpty
      ? 'No disponible'
      : value.toString();
}

class ClinicalReportBuilder {
  static Map<String, dynamic> build({
    required List<StudySession> sessions,
    required List<Attempt> attempts,
  }) {
    final orderedSessions = [...sessions]
      ..sort((a, b) {
        final byDate = a.completedAt!.compareTo(b.completedAt!);
        return byDate != 0 ? byDate : a.id.compareTo(b.id);
      });
    final sessionIds = orderedSessions.map((s) => s.id).toSet();
    final blockAttempts =
        attempts.where((a) => sessionIds.contains(a.sessionId)).toList()
          ..sort((a, b) {
            final byDate = a.at.compareTo(b.at);
            return byDate != 0 ? byDate : a.id.compareTo(b.id);
          });
    final metrics = _metrics(blockAttempts);
    final uniqueFirst = <String, Attempt>{};
    for (final attempt in blockAttempts) {
      uniqueFirst.putIfAbsent(_questionKey(attempt), () => attempt);
    }
    final uniqueMetrics = _metrics(uniqueFirst.values.toList());
    final perSession = <Map<String, dynamic>>[];
    for (final session in orderedSessions) {
      final list = blockAttempts
          .where((a) => a.sessionId == session.id)
          .toList();
      perSession.add({
        'sessionId': session.id,
        'completedAt': session.completedAt!.toIso8601String(),
        'attemptCount': list.length,
        'metrics': _metrics(list),
      });
    }
    return {
      'periodStart': orderedSessions.first.completedAt!.toIso8601String(),
      'periodEnd': orderedSessions.last.completedAt!.toIso8601String(),
      'metrics': {
        ...metrics,
        'uniqueQuestions': uniqueMetrics['attempts'],
        'repeats': blockAttempts.length - uniqueMetrics['attempts'],
        'uniqueQuestionPerformance': uniqueMetrics,
      },
      'sessions': perSession,
      'byTheme': _group(blockAttempts, (a) => _theme(a) ?? 'Sin clasificar'),
      'byAnalysisCategory': _group(blockAttempts, (a) {
        final metadata = a.question.sourceMetadata ?? const <String, dynamic>{};
        return (metadata['analysisCategory'] ??
                metadata['errorCategory'] ??
                (metadata['analysisCategoryReview'] != null
                    ? 'Categoría por revisar'
                    : 'Sin clasificar'))
            .toString();
      }),
      'byLevel': _group(blockAttempts, (a) => 'Nivel ${a.question.level}'),
      'byPath': _group(blockAttempts, (a) => _path(a) ?? 'Sin clasificar'),
      'signals': _signals(blockAttempts, orderedSessions),
      'attempts': blockAttempts.map(_attemptData).toList(),
    };
  }

  static Map<String, dynamic> _metrics(List<Attempt> list) {
    final correct = list.where((a) => a.correct).length;
    return {
      'attempts': list.length,
      'correct': correct,
      'incorrect': list.length - correct,
      'accuracyPercent': list.isEmpty
          ? 0
          : (correct * 100 / list.length).round(),
      'noRecall': list.where((a) => a.reason == 'no_recall').length,
      'timeouts': list.where((a) => a.timedOut || a.reason == 'timeout').length,
    };
  }

  static Map<String, dynamic> _group(
    List<Attempt> attempts,
    String Function(Attempt) key,
  ) {
    final groups = <String, List<Attempt>>{};
    for (final a in attempts) {
      groups.putIfAbsent(key(a), () => []).add(a);
    }
    return {for (final e in groups.entries) e.key: _metrics(e.value)};
  }

  static String _questionKey(Attempt a) =>
      a.question.sourceMetadata?['internalId']?.toString() ??
      a.question.templateId;
  static String? _theme(Attempt a) =>
      a.question.sourceMetadata?['clinicalTheme']?.toString();
  static String? _path(Attempt a) {
    final path = a.question.sourceMetadata?['clinicalPath'];
    if (path is List && path.isNotEmpty) return path.join(' → ');
    return null;
  }

  static Map<String, dynamic> _attemptData(Attempt a) {
    final metadata = a.question.sourceMetadata ?? const <String, dynamic>{};
    final path = metadata['clinicalPath'];
    final conceptLabel = metadata['conceptLabel'] ?? metadata['conceptName'];
    return {
      'attemptId': a.id,
      'sessionId': a.sessionId,
      'questionId': _questionKey(a),
      if (metadata['shortCode'] case final String code) 'questionCode': code,
      'at': a.at.toIso8601String(),
      'selected': a.selected,
      'correctAnswer': a.question.answer,
      'correct': a.correct,
      'timedOut': a.timedOut,
      'reason': a.reason,
      'elapsedMs': a.elapsedMs,
      'prompt': a.question.prompt,
      'options': a.question.options,
      'explanation': a.question.explanation,
      'sources': a.question.sources,
      'sourceMetadata': metadata,
      'taxonomy': {
        'specialty': metadata['specialty'] ?? 'Sin clasificar',
        'area': metadata['area'] ?? 'Sin clasificar',
        'theme':
            metadata['clinicalTheme'] ?? a.question.topic ?? 'Sin clasificar',
        'subtheme': metadata['subtheme'] ?? 'Sin clasificar',
        'concept': conceptLabel ?? 'Sin clasificar',
        'path': path ?? const ['Sin clasificar'],
        'analysisCategory':
            metadata['analysisCategory'] ??
            metadata['errorCategory'] ??
            (metadata['analysisCategoryReview'] != null
                ? 'Categoría por revisar'
                : 'Sin clasificar'),
      },
    };
  }

  static Map<String, dynamic> _signals(
    List<Attempt> attempts,
    List<StudySession> sessions,
  ) {
    final questionGroups = <String, List<Attempt>>{};
    for (final a in attempts) {
      questionGroups.putIfAbsent(_questionKey(a), () => []).add(a);
    }
    final isolated = <Map<String, dynamic>>[];
    final repeated = <Map<String, dynamic>>[];
    final concepts = <String, List<Attempt>>{};
    final namesById = <String, String>{};
    for (final e in questionGroups.entries) {
      final errors = e.value.where((a) => !a.correct).toList();
      if (errors.length == 1) {
        isolated.add({
          'questionId': e.key,
          'errors': 1,
          'attempts': e.value.length,
        });
      }
      if (errors.length >= 2) {
        repeated.add({
          'questionId': e.key,
          'errors': errors.length,
          'attempts': e.value.length,
          'sessionIds': errors.map((a) => a.sessionId).toSet().toList(),
        });
      }
      final meta =
          e.value.first.question.sourceMetadata ?? const <String, dynamic>{};
      final id = meta['sharedConceptId']?.toString();
      final label = meta['conceptLabel'] ?? meta['conceptName'];
      if (id != null && label != null && id != e.key) {
        concepts.putIfAbsent(id, () => []).addAll(e.value);
        namesById[id] = label.toString();
      }
    }
    final recurring = <Map<String, dynamic>>[];
    for (final entry in concepts.entries) {
      final errors = entry.value.where((a) => !a.correct).toList();
      final distinct = errors.map(_questionKey).toSet();
      if (distinct.length >= 2) {
        recurring.add({
          'concept': namesById[entry.key],
          'questionCount': distinct.length,
          'errors': errors.length,
          'attempts': entry.value.length,
        });
      }
    }
    final completedOrder = {
      for (var i = 0; i < sessions.length; i++) sessions[i].id: i,
    };
    final improvements = <Map<String, dynamic>>[];
    final regressions = <Map<String, dynamic>>[];
    for (final entry in questionGroups.entries) {
      final list = [...entry.value]
        ..sort((a, b) {
          final bySession = (completedOrder[a.sessionId] ?? 0).compareTo(
            completedOrder[b.sessionId] ?? 0,
          );
          if (bySession != 0) return bySession;
          final byDate = a.at.compareTo(b.at);
          return byDate != 0 ? byDate : a.id.compareTo(b.id);
        });
      for (var i = 1; i < list.length - 1; i++) {
        final before = list[i - 1], changed = list[i], confirmed = list[i + 1];
        if (before.correct != changed.correct &&
            changed.sessionId != before.sessionId &&
            confirmed.sessionId != changed.sessionId &&
            confirmed.correct == changed.correct) {
          (changed.correct ? improvements : regressions).add({
            'questionId': entry.key,
            'from': before.correct,
            'to': changed.correct,
            'confirmedByAttemptId': confirmed.id,
            'sessions': [
              before.sessionId,
              changed.sessionId,
              confirmed.sessionId,
            ],
          });
        }
      }
    }
    final strengths = <Map<String, dynamic>>[];
    for (final entry in questionGroups.entries) {
      final sessionsWithCorrect = entry.value
          .where((a) => a.correct)
          .map((a) => a.sessionId)
          .toSet();
      if (entry.value.length >= 3 &&
          entry.value.every((a) => a.correct) &&
          sessionsWithCorrect.length >= 2) {
        strengths.add({
          'questionId': entry.key,
          'correct': entry.value.length,
          'sessions': sessionsWithCorrect.length,
        });
      }
    }
    return {
      'isolatedErrors': isolated,
      'repeatedQuestionErrors': repeated,
      'recurringConceptErrors': recurring,
      'confirmedImprovements': improvements,
      'confirmedRegressions': regressions,
      'sustainedStrengths': strengths,
    };
  }
}
