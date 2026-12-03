import 'reference_catalog.dart';

enum ReferenceClassification { below, within, above, unknown }

class ReferenceEvaluation {
  final ReferenceClassification classification;
  final bool? matchesReference;
  final bool isCritical;
  final String? matchedCriticalOperator;

  const ReferenceEvaluation({
    required this.classification,
    required this.matchesReference,
    required this.isCritical,
    required this.matchedCriticalOperator,
  });
}

/// Evaluador común para rangos bilaterales, unilaterales y críticos. No
/// transforma operadores de la fuente y no deduce criticidad desde un rango
/// normal.
ReferenceEvaluation evaluateNumericReference(
  ReferenceRecord record,
  double value,
) {
  final criticalOperator = _criticalOperator(record, value);
  final classification = _classification(record, value);
  final hasNormal = record.normalLow != null || record.normalHigh != null;
  return ReferenceEvaluation(
    classification: classification,
    matchesReference:
        hasNormal && classification != ReferenceClassification.unknown
        ? classification == ReferenceClassification.within
        : null,
    isCritical: criticalOperator != null,
    matchedCriticalOperator: criticalOperator,
  );
}

bool evaluateQualitativeReference(ReferenceRecord record, String value) {
  final expected = record.qualitativeNormal;
  if (expected == null) return false;
  return expected.trim().toLowerCase() == value.trim().toLowerCase();
}

ReferenceClassification _classification(ReferenceRecord record, double value) {
  final lower = record.normalLow;
  final upper = record.normalHigh;
  if (lower == null && upper == null) return ReferenceClassification.unknown;
  if (lower != null &&
      !_satisfies(value, lower, record.normalLowOperator, true)) {
    return ReferenceClassification.below;
  }
  if (upper != null &&
      !_satisfies(value, upper, record.normalHighOperator, false)) {
    return ReferenceClassification.above;
  }
  return ReferenceClassification.within;
}

String? _criticalOperator(ReferenceRecord record, double value) {
  if (record.criticalLow != null &&
      _satisfies(
        value,
        record.criticalLow!,
        record.criticalLowOperator,
        true,
      )) {
    return record.criticalLowOperator;
  }
  if (record.criticalHigh != null &&
      _satisfies(
        value,
        record.criticalHigh!,
        record.criticalHighOperator,
        false,
      )) {
    return record.criticalHighOperator;
  }
  return null;
}

/// Interpreta el límite inferior como una condición que el valor debe cumplir
/// para seguir dentro (>= o >) y el superior como <= o <. El parámetro
/// `lowerBound` solo se usa como respaldo para registros antiguos incompletos.
bool _satisfies(
  double value,
  double threshold,
  String? operator,
  bool lowerBound,
) {
  final effective = operator ?? (lowerBound ? '>=' : '<=');
  return switch (effective) {
    '>' => value > threshold,
    '>=' => value >= threshold,
    '<' => value < threshold,
    '<=' => value <= threshold,
    _ => false,
  };
}
