import 'dart:math';

import 'models.dart';
import 'reference_catalog.dart';
import 'reference_evaluator.dart';
import 'learning_levels.dart';

/// Tipos de tarea que pueden generarse desde una referencia editorial.
enum ReferenceTaskKind {
  /// Familiarización asistida: el rango/criterio permanece visible durante
  /// la tarea. No acredita recuperación de memoria.
  familiarization,
  criticality,
  classification,
  boundaryDiscrimination,
  rangeRecall,
}

/// Adaptador entre el catálogo de referencias y el contrato histórico de
/// `Question`.
///
/// Además del estado editorial `approved`, el catálogo puede usar
/// `personal_use`: referencias verificadas desde la fuente, habilitadas para
/// el estudio local del propietario, pero todavía no presentadas como una
/// aprobación editorial para distribución general.
class ReferenceTaskFactory {
  final ReferenceCatalog catalog;
  final Random random;
  final bool includeUnapproved;

  ReferenceTaskFactory(
    this.catalog, {
    Random? random,
    this.includeUnapproved = false,
  }) : random = random ?? Random();

  Iterable<ReferenceRecord> eligible({
    required ReferenceTaskKind kind,
    String? category,
  }) sync* {
    final personalUseCatalog = catalog.catalogStatus == 'personal_use';
    if (!includeUnapproved &&
        catalog.catalogStatus != 'approved' &&
        !personalUseCatalog) {
      return;
    }
    for (final record in catalog.references) {
      if (record.editorialStatus?.startsWith('duplicate_of_') ?? false) {
        continue;
      }
      final analyte = catalog.analyte(record.analyteId);
      if (!includeUnapproved && analyte != null && !analyte.enabled) {
        continue;
      }
      if (!includeUnapproved) {
        final editorialApproved =
            record.verificationStatus == 'approved' &&
            record.editorialStatus == 'approved';
        final personalUse =
            personalUseCatalog &&
            record.verificationStatus == 'verified_source' &&
            record.editorialStatus == 'personal_use';
        if (!editorialApproved && !personalUse) continue;
      }
      if (category != null && !categoryFor(record).startsWith(category)) {
        continue;
      }
      if (!_supports(record, kind)) continue;
      yield record;
    }
  }

  /// Representación compatible con el selector actual. Cada registro puede
  /// aportar más de una habilidad sin duplicar su identidad editorial.
  List<Map<String, dynamic>> templates() => [
    for (final kind in ReferenceTaskKind.values)
      for (final record in eligible(kind: kind))
        {
          'id': 'reference:${kind.name}:${record.id}',
          'kind': 'reference',
          'referenceId': record.id,
          'referenceTaskKind': kind.name,
          'level': LearningLevels.forSkill(switch (kind) {
            ReferenceTaskKind.familiarization => 'familiarization',
            ReferenceTaskKind.rangeRecall => 'normal_range_recall',
            ReferenceTaskKind.criticality => 'criticality',
            ReferenceTaskKind.classification => 'classification',
            ReferenceTaskKind.boundaryDiscrimination =>
              'boundary_discrimination',
          }),
          'status': includeUnapproved
              ? 'draft'
              : catalog.catalogStatus == 'personal_use'
              ? 'personal_use'
              : 'approved',
          'reviewer': record.reviewer,
          'reviewedAt': record.reviewedAt,
          'topic': categoryFor(record),
          'concept': 'reference:${record.analyteId}',
        },
  ];

  Question instantiateTemplate(
    Map<String, dynamic> template, {
    int? levelOverride,
  }) {
    final record = catalog.references.firstWhere(
      (item) => item.id == template['referenceId'],
    );
    final kind = ReferenceTaskKind.values.firstWhere(
      (item) => item.name == template['referenceTaskKind'],
    );
    return instantiate(
      record,
      kind: kind,
      level: levelOverride ?? template['level'] as int,
    );
  }

  Question instantiate(
    ReferenceRecord record, {
    ReferenceTaskKind kind = ReferenceTaskKind.criticality,
    int level = LearningLevels.interpretation,
  }) {
    if (!_supports(record, kind)) {
      throw ArgumentError(
        'La referencia no admite la tarea solicitada: ${record.id}',
      );
    }
    final value = _valueFor(record, kind);
    final isQualitative = record.resultType == ReferenceResultType.qualitative;
    final criticalTask =
        kind == ReferenceTaskKind.criticality ||
        (kind == ReferenceTaskKind.familiarization &&
            record.criterionKind == ReferenceCriterionKind.critical);
    final displayedValue = isQualitative
        ? value.qualitative!
        : '${number(value.numeric!, maxDecimals: _displayPrecision(record))}${record.unit == null ? '' : ' ${record.unit}'}';
    final title = switch (kind) {
      ReferenceTaskKind.familiarization =>
        criticalTask
            ? 'Familiarízate con el criterio crítico'
            : 'Familiarízate con el valor normal',
      ReferenceTaskKind.criticality => '¿Cumple un valor crítico?',
      ReferenceTaskKind.classification => '¿Cómo clasificas este resultado?',
      ReferenceTaskKind.boundaryDiscrimination =>
        '¿Cómo se relaciona con el intervalo de referencia?',
      ReferenceTaskKind.rangeRecall => 'Recuerda el intervalo normal',
    };
    final answer = switch (kind) {
      ReferenceTaskKind.familiarization =>
        criticalTask
            ? (value.isCritical ? 'Crítico' : 'No crítico')
            : _classificationAnswer(record, value),
      ReferenceTaskKind.criticality =>
        value.isCritical ? 'Crítico' : 'No crítico',
      ReferenceTaskKind.classification => _classificationAnswer(record, value),
      ReferenceTaskKind.boundaryDiscrimination => _classificationAnswer(
        record,
        value,
      ),
      ReferenceTaskKind.rangeRecall =>
        record.resultType == ReferenceResultType.qualitative
            ? _classificationAnswer(record, value)
            : _rangeAnswer(record),
    };
    final options = switch (kind) {
      ReferenceTaskKind.familiarization =>
        criticalTask
            ? ['Crítico', 'No crítico']
            : record.resultType == ReferenceResultType.qualitative
            ? _qualitativeOptions(record)
            : _classificationOptions(record),
      ReferenceTaskKind.criticality => ['Crítico', 'No crítico'],
      ReferenceTaskKind.classification =>
        record.resultType == ReferenceResultType.qualitative
            ? _qualitativeOptions(record)
            : _classificationOptions(record),
      ReferenceTaskKind.boundaryDiscrimination =>
        record.resultType == ReferenceResultType.qualitative
            ? _qualitativeOptions(record)
            : _classificationOptions(record),
      ReferenceTaskKind.rangeRecall =>
        record.resultType == ReferenceResultType.qualitative
            ? _qualitativeOptions(record)
            : const <String>[],
    };
    final prompt = kind == ReferenceTaskKind.rangeRecall
        ? record.displayName
        : '${record.displayName} $displayedValue';
    final reference = _referenceText(record);
    final explanation = kind == ReferenceTaskKind.criticality
        ? '${value.isCritical ? 'Cumple' : 'No cumple'} el criterio crítico de la fuente.'
        : kind == ReferenceTaskKind.familiarization
        ? criticalTask
              ? '${value.isCritical ? 'Cumple' : 'No cumple'} el criterio crítico de la fuente.'
              : 'Referencia visible para familiarizarte con el intervalo.'
        : kind == ReferenceTaskKind.classification
        ? 'Clasificación basada en la referencia seleccionada.'
        : 'Intervalo normal recuperado.';
    final context = [
      if (record.population != null) record.population!,
      if (record.sex != null) record.sex!,
      if (record.specimen != null) record.specimen!,
      if (record.condition != null) record.condition!,
    ].join(' · ');
    // Classification alternatives use a stable spatial order: high, normal,
    // low. Other task types retain their semantic order as well.
    final orderedOptions = [...options];
    return Question(
      id: newId(),
      templateId: 'reference:${kind.name}:${record.id}',
      conceptId: 'reference:${record.analyteId}',
      topic: categoryFor(record),
      version: '${catalog.catalogVersion}/${record.version ?? '1'}',
      title: title,
      prompt: prompt,
      context: context,
      reference: reference,
      explanation: explanation,
      level: level,
      options: orderedOptions,
      sources: [
        '${record.source}${record.sourcePage == null ? '' : ', p. ${record.sourcePage}'}',
      ],
      answer: answer,
      presentationKind: kind == ReferenceTaskKind.rangeRecall && !isQualitative
          ? 'range'
          : 'number',
      population: record.population ?? 'No especificada',
      referenceId: record.id,
      referenceVersion: catalog.catalogVersion,
      referenceContext: context,
      skillId: switch (kind) {
        ReferenceTaskKind.familiarization =>
          criticalTask ? 'criticality' : 'classification',
        ReferenceTaskKind.criticality => 'criticality',
        ReferenceTaskKind.classification => 'classification',
        ReferenceTaskKind.boundaryDiscrimination => 'boundary_discrimination',
        ReferenceTaskKind.rangeRecall => 'normal_range_recall',
      },
      variantFingerprint:
          '${record.id}|${kind.name}|${value.numeric ?? value.qualitative}',
    );
  }

  bool _supports(ReferenceRecord record, ReferenceTaskKind kind) {
    return switch (kind) {
      ReferenceTaskKind.familiarization =>
        record.criterionKind == ReferenceCriterionKind.critical
            ? record.resultType == ReferenceResultType.qualitative
                  ? record.qualitativeCritical != null ||
                        record.qualitativeNormal != null
                  : record.criticalLow != null || record.criticalHigh != null
            : record.resultType == ReferenceResultType.qualitative
            ? record.qualitativeNormal != null
            : record.normalLow != null || record.normalHigh != null,
      ReferenceTaskKind.criticality =>
        record.criterionKind == ReferenceCriterionKind.critical &&
            (record.resultType == ReferenceResultType.qualitative ||
                record.criticalLow != null ||
                record.criticalHigh != null),
      ReferenceTaskKind.classification =>
        (record.resultType == ReferenceResultType.quantitative &&
                (record.normalLow != null || record.normalHigh != null)) ||
            (record.resultType == ReferenceResultType.qualitative &&
                record.qualitativeNormal != null),
      ReferenceTaskKind.boundaryDiscrimination =>
        (record.resultType == ReferenceResultType.quantitative &&
                (record.normalLow != null || record.normalHigh != null)) ||
            (record.resultType == ReferenceResultType.qualitative &&
                record.qualitativeNormal != null),
      ReferenceTaskKind.rangeRecall =>
        record.resultType == ReferenceResultType.qualitative
            ? record.qualitativeNormal != null
            : record.normalLow != null || record.normalHigh != null,
    };
  }

  _ReferenceValue _valueFor(ReferenceRecord record, ReferenceTaskKind kind) {
    if (record.resultType == ReferenceResultType.qualitative) {
      final critical = record.qualitativeCritical ?? 'Positivo';
      final normal = record.qualitativeNormal ?? 'Negativo';
      final nonNormal = record.qualitativeAbnormalExample ?? 'Presente';
      final criticalTask =
          kind == ReferenceTaskKind.criticality ||
          (kind == ReferenceTaskKind.familiarization &&
              record.criterionKind == ReferenceCriterionKind.critical);
      final isNormal = criticalTask ? !random.nextBool() : random.nextBool();
      return _ReferenceValue.qualitative(
        isNormal ? normal : (criticalTask ? critical : nonNormal),
        !isNormal,
        isNormal,
      );
    }
    if ((kind == ReferenceTaskKind.classification ||
            kind == ReferenceTaskKind.boundaryDiscrimination) &&
        record.qualitativeNormal != null) {
      final isNormal = random.nextBool();
      return _ReferenceValue.qualitative(
        isNormal
            ? record.qualitativeNormal!
            : (record.qualitativeAbnormalExample ?? 'Presente'),
        false,
        isNormal,
      );
    }
    if (kind == ReferenceTaskKind.rangeRecall) {
      return _ReferenceValue.numeric(
        record.normalLow ?? record.normalHigh!,
        false,
      );
    }
    final low = record.criticalLow;
    final high = record.criticalHigh;
    final criticalTask =
        kind == ReferenceTaskKind.criticality ||
        (kind == ReferenceTaskKind.familiarization &&
            record.criterionKind == ReferenceCriterionKind.critical);
    if (kind == ReferenceTaskKind.classification ||
        kind == ReferenceTaskKind.boundaryDiscrimination ||
        (kind == ReferenceTaskKind.familiarization && !criticalTask)) {
      final bands = <String>[
        if (record.normalHigh != null) 'above',
        'within',
        if (record.normalLow != null) 'below',
      ];
      final band = bands[random.nextInt(bands.length)];
      if (band == 'within') {
        return _ReferenceValue.numeric(_normalValue(record), false);
      }
      if (band == 'below') {
        final boundary = record.normalLow!;
        final step = _step(boundary);
        final inclusive = record.normalLowOperator != '>';
        final value = inclusive ? boundary - step : boundary;
        return _ReferenceValue.numeric(_roundValue(record, value), false);
      }
      final boundary = record.normalHigh!;
      final step = _step(boundary);
      final inclusive = record.normalHighOperator != '<';
      final value = inclusive ? boundary + step : boundary;
      return _ReferenceValue.numeric(_roundValue(record, value), false);
    }
    if (criticalTask && (low != null || high != null)) {
      final useLow = high == null || (low != null && random.nextBool());
      if (useLow) {
        final criticalLow = low!;
        final operator = record.criticalLowOperator ?? '<';
        final value = operator == '<' || operator == '<='
            ? criticalLow - _step(criticalLow)
            : criticalLow + _step(criticalLow);
        return _ReferenceValue.numeric(_roundValue(record, value), true);
      }
      final criticalHigh = high;
      final operator = record.criticalHighOperator ?? '>';
      final value = operator == '>' || operator == '>='
          ? criticalHigh + _step(criticalHigh)
          : criticalHigh - _step(criticalHigh);
      return _ReferenceValue.numeric(_roundValue(record, value), true);
    }
    return _ReferenceValue.numeric(_normalValue(record), false);
  }

  double _normalValue(ReferenceRecord record) {
    final lower = record.normalLow;
    final upper = record.normalHigh;
    final precision = _displayPrecision(record);
    final displayStep = 1 / pow(10, precision).toDouble();
    final inclusiveLower = record.normalLowOperator != '>';
    final inclusiveUpper = record.normalHighOperator != '<';
    final minimum = lower == null
        ? null
        : lower + (inclusiveLower ? 0 : displayStep);
    final maximum = upper == null
        ? null
        : upper - (inclusiveUpper ? 0 : displayStep);

    final candidate = minimum != null && maximum != null
        ? minimum + random.nextDouble() * max(0, maximum - minimum)
        : minimum ?? maximum!;
    final rounded = _roundValue(record, candidate);
    if (evaluateNumericReference(record, rounded).matchesReference == true) {
      return rounded;
    }

    // Rounding must never move a generated example across an exclusive limit.
    final safeFallback = lower != null && upper != null
        ? (lower + upper) / 2
        : lower != null
        ? lower + (inclusiveLower ? 0 : displayStep * 2)
        : upper! - (inclusiveUpper ? 0 : displayStep * 2);
    return _roundValue(record, safeFallback);
  }

  double _step(double value) => value.abs() < 10 ? 0.1 : 1;

  /// Generated variants should be readable and stable across platforms.
  /// Keep extra precision for small values (pH, bilirubin, creatinine), one
  /// decimal for ordinary adult chemistry values, and whole numbers for large
  /// counts/concentrations.
  int _displayPrecision(ReferenceRecord record) {
    final values = [
      record.normalLow,
      record.normalHigh,
      record.criticalLow,
      record.criticalHigh,
    ].whereType<num>().map((value) => value.abs());
    final magnitude = values.isEmpty ? 0 : values.reduce(max).toDouble();
    if (magnitude >= 100) return 0;
    if (magnitude >= 10) return 1;
    return 2;
  }

  double _roundValue(ReferenceRecord record, double value) {
    final precision = _displayPrecision(record);
    final factor = pow(10, precision).toDouble();
    return (value * factor).round() / factor;
  }

  String _classificationAnswer(ReferenceRecord record, _ReferenceValue value) {
    if (record.resultType == ReferenceResultType.qualitative) {
      return value.isNormal
          ? 'Normal: ${record.qualitativeNormal}'
          : 'Anormal: ${record.qualitativeAbnormalExample ?? value.qualitative}';
    }
    return switch (evaluateNumericReference(
      record,
      value.numeric!,
    ).classification) {
      ReferenceClassification.below => 'Bajo',
      ReferenceClassification.above => 'Alto',
      ReferenceClassification.within => 'Dentro del intervalo',
      ReferenceClassification.unknown => 'No clasificable',
    };
  }

  List<String> _qualitativeOptions(ReferenceRecord record) => [
    'Anormal: ${record.qualitativeAbnormalExample ?? 'presente'}',
    'Normal: ${record.qualitativeNormal ?? 'negativo'}',
  ];

  List<String> _classificationOptions(ReferenceRecord record) => [
    if (record.normalHigh != null) 'Alto',
    'Dentro del intervalo',
    if (record.normalLow != null) 'Bajo',
  ];

  String _rangeAnswer(ReferenceRecord record) =>
      '${record.normalLow == null ? '' : '${record.normalLowOperator ?? '≥'}${number(record.normalLow!)}'}|'
      '${record.normalHigh == null ? '' : '${record.normalHighOperator ?? '≤'}${number(record.normalHigh!)}'}';

  /// Learner-facing reference line used by preparation screens. Keeping this
  /// next to the task factory guarantees N0 and N1 use the same source record
  /// as the generated question.
  String referenceLine(ReferenceRecord record, {bool hideLimits = false}) {
    final context = [
      if (record.population != null) record.population!,
      if (record.sex != null) record.sex!,
      if (record.specimen != null) record.specimen!,
      if (record.condition != null) record.condition!,
    ].join(' · ');
    final suffix = [
      if (record.unit != null) record.unit!,
      if (context.isNotEmpty) context,
    ].join(' · ');
    if (record.criterionKind == ReferenceCriterionKind.critical) {
      final low = record.criticalLow == null
          ? ''
          : '${record.criticalLowOperator ?? '<'} ${number(record.criticalLow!)}';
      final high = record.criticalHigh == null
          ? ''
          : '${record.criticalHighOperator ?? '>'} ${number(record.criticalHigh!)}';
      final criterion = [
        low,
        high,
      ].where((value) => value.isNotEmpty).join(' o ');
      final value = criterion.isNotEmpty
          ? criterion
          : (record.qualitativeCritical ?? 'Positivo');
      return '${record.displayName}: ${hideLimits ? suffix : '$value${suffix.isEmpty ? '' : ' $suffix'}'}';
    }
    if (hideLimits) {
      return '${record.displayName}${suffix.isEmpty ? '' : ' · $suffix'}';
    }
    if (record.qualitativeNormal != null) {
      return '${record.displayName}: ${record.qualitativeNormal}${suffix.isEmpty ? '' : ' · $suffix'}';
    }
    final low = record.normalLow == null
        ? ''
        : '${record.normalLowOperator ?? '≥'} ${number(record.normalLow!)}';
    final high = record.normalHigh == null
        ? ''
        : '${record.normalHighOperator ?? '≤'} ${number(record.normalHigh!)}';
    // Bilateral references are compacted as an interval. One-sided criteria
    // keep their mathematical operator so a threshold is never displayed as
    // if it were a complete normal range (e.g. '< 200 mg/dL').
    final normal = record.normalLow != null && record.normalHigh != null
        ? '${number(record.normalLow!)}–${number(record.normalHigh!)}'
        : [low, high].where((value) => value.isNotEmpty).join(' o ');
    return '${record.displayName}: $normal${suffix.isEmpty ? '' : ' $suffix'}';
  }

  String _referenceText(ReferenceRecord record) {
    if (record.criterionKind == ReferenceCriterionKind.critical) {
      final low = record.criticalLow == null
          ? ''
          : '${record.criticalLowOperator ?? '<'} ${number(record.criticalLow!)}';
      final high = record.criticalHigh == null
          ? ''
          : '${record.criticalHighOperator ?? '>'} ${number(record.criticalHigh!)}';
      final limits = [low, high].where((value) => value.isNotEmpty).join(' o ');
      if (limits.isNotEmpty) {
        return 'Criterio crítico: $limits${record.unit == null ? '' : ' ${record.unit}'}';
      }
      return 'Criterio crítico: ${record.qualitativeCritical ?? 'Positivo'}';
    }
    if (record.qualitativeNormal != null) {
      return 'Valor normal: ${record.qualitativeNormal}';
    }
    final normal = record.normalLow != null && record.normalHigh != null
        ? '${number(record.normalLow!)}–${number(record.normalHigh!)}'
        : [
            if (record.normalLow != null)
              '${record.normalLowOperator ?? '≥'} ${number(record.normalLow!)}',
            if (record.normalHigh != null)
              '${record.normalHighOperator ?? '≤'} ${number(record.normalHigh!)}',
          ].join(' o ');
    return 'Referencia editorial: $normal'
        '${record.unit == null ? '' : ' ${record.unit}'}';
  }

  String categoryFor(ReferenceRecord record) {
    if (record.criterionKind == ReferenceCriterionKind.critical) {
      if (record.analyteId == 'critical_lactate') return 'blood_gas';
      return 'critical_values';
    }
    final id = record.analyteId;
    if (id == 'metabolic_lactate') return 'blood_gas';
    if (id.startsWith('lipid')) return 'lipids';
    if (id.startsWith('coagulation') || id.startsWith('critical_pt')) {
      return 'coagulation';
    }
    if (id.startsWith('gas') ||
        id.startsWith('critical_ph') ||
        id.startsWith('critical_p')) {
      return 'blood_gas';
    }
    if (id.startsWith('renal')) return 'renal';
    if (id.startsWith('hepatic')) return 'hepatic';
    if (id.startsWith('differential') || id.startsWith('critical_leukocytes')) {
      return 'differential';
    }
    if (id.startsWith('urine')) return 'urinalysis';
    if (id.startsWith('cardiac')) return 'cardiac';
    if (id.startsWith('pancreatic')) return 'pancreatic';
    if (id.startsWith('reproductive')) return 'reproductive';
    if (id.startsWith('hematology')) return 'hemogram';
    if (id.startsWith('endocrine')) return 'endocrine';
    if (id.startsWith('tumor')) return 'tumor_markers';
    if (id.startsWith('metabolic')) return 'metabolic';
    if (id.startsWith('inflammation')) return 'inflammation';
    if (id.startsWith('metabolic')) return 'glucosa';
    return 'critical_values';
  }
}

class _ReferenceValue {
  final double? numeric;
  final String? qualitative;
  final bool isCritical;
  final bool isNormal;

  const _ReferenceValue.numeric(this.numeric, this.isCritical)
    : qualitative = null,
      isNormal = false;
  const _ReferenceValue.qualitative(
    this.qualitative,
    this.isCritical,
    this.isNormal,
  ) : numeric = null;
}
