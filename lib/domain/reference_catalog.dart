import 'dart:convert';

/// Tipos de resultado que puede presentar una prueba en el catálogo editorial.
enum ReferenceResultType { quantitative, semiQuantitative, qualitative }

/// Evita confundir un rango de referencia con un objetivo terapéutico o un
/// valor crítico. Son criterios distintos aunque compartan unidad.
enum ReferenceCriterionKind {
  reference,
  desirable,
  risk,
  therapeuticTarget,
  critical,
  derivedRelationship,
}

enum ReferenceVerificationStatus {
  verifiedSource,
  pendingSource,
  reviewRequired,
  approved,
}

ReferenceResultType _resultType(String? value) => switch (value) {
  'semi_quantitative' => ReferenceResultType.semiQuantitative,
  'qualitative' => ReferenceResultType.qualitative,
  _ => ReferenceResultType.quantitative,
};

ReferenceCriterionKind _criterionKind(String? value) => switch (value) {
  'desirable' => ReferenceCriterionKind.desirable,
  'risk' => ReferenceCriterionKind.risk,
  'therapeutic_target' => ReferenceCriterionKind.therapeuticTarget,
  'critical' => ReferenceCriterionKind.critical,
  'derived_relationship' => ReferenceCriterionKind.derivedRelationship,
  _ => ReferenceCriterionKind.reference,
};

String _resultTypeName(ReferenceResultType value) => switch (value) {
  ReferenceResultType.quantitative => 'quantitative',
  ReferenceResultType.semiQuantitative => 'semi_quantitative',
  ReferenceResultType.qualitative => 'qualitative',
};

String _criterionKindName(ReferenceCriterionKind value) => switch (value) {
  ReferenceCriterionKind.reference => 'reference',
  ReferenceCriterionKind.desirable => 'desirable',
  ReferenceCriterionKind.risk => 'risk',
  ReferenceCriterionKind.therapeuticTarget => 'therapeutic_target',
  ReferenceCriterionKind.critical => 'critical',
  ReferenceCriterionKind.derivedRelationship => 'derived_relationship',
};

/// Una referencia es deliberadamente más rica que un simple min/max. Puede
/// representar rangos unilaterales, cualitativos y criterios críticos con sus
/// operadores originales.
class ReferenceRecord {
  final String id;
  final String analyteId;
  final String displayName;
  final List<String> aliases;
  final ReferenceResultType resultType;
  final ReferenceCriterionKind criterionKind;
  final double? normalLow;
  final double? normalHigh;
  final String? normalLowOperator;
  final String? normalHighOperator;
  final double? criticalLow;
  final double? criticalHigh;
  final String? criticalLowOperator;
  final String? criticalHighOperator;
  final String? qualitativeNormal;
  final String? qualitativeAbnormalExample;
  final String? qualitativeCritical;
  final String? unit;
  final String? population;
  final String? sex;
  final String? ageGroup;
  final double? ageMin;
  final double? ageMax;
  final String? specimen;
  final String? method;
  final String source;
  final String? sourcePage;
  final int? sourcePdfPage;
  final String? sourceSection;
  final String? sourceText;
  final String verificationStatus;
  final String? editorialStatus;
  final String? reviewer;
  final String? reviewedAt;
  final String? version;
  final String? condition;

  const ReferenceRecord({
    required this.id,
    required this.analyteId,
    required this.displayName,
    this.aliases = const [],
    this.resultType = ReferenceResultType.quantitative,
    this.criterionKind = ReferenceCriterionKind.reference,
    this.normalLow,
    this.normalHigh,
    this.normalLowOperator,
    this.normalHighOperator,
    this.criticalLow,
    this.criticalHigh,
    this.criticalLowOperator,
    this.criticalHighOperator,
    this.qualitativeNormal,
    this.qualitativeAbnormalExample,
    this.qualitativeCritical,
    this.unit,
    this.population,
    this.sex,
    this.ageGroup,
    this.ageMin,
    this.ageMax,
    this.specimen,
    this.method,
    required this.source,
    this.sourcePage,
    this.sourcePdfPage,
    this.sourceSection,
    this.sourceText,
    this.verificationStatus = 'pending_source',
    this.editorialStatus,
    this.reviewer,
    this.reviewedAt,
    this.version,
    this.condition,
  });

  factory ReferenceRecord.fromJson(Map<String, dynamic> json) =>
      ReferenceRecord(
        id: json['id'] as String,
        analyteId: json['analyte_id'] as String,
        displayName: json['display_name'] as String,
        aliases: List<String>.from(json['aliases'] ?? const []),
        resultType: _resultType(json['result_type'] as String?),
        criterionKind: _criterionKind(json['criterion_kind'] as String?),
        normalLow: (json['normal_low'] as num?)?.toDouble(),
        normalHigh: (json['normal_high'] as num?)?.toDouble(),
        normalLowOperator: json['normal_low_operator'] as String?,
        normalHighOperator: json['normal_high_operator'] as String?,
        criticalLow: (json['critical_low'] as num?)?.toDouble(),
        criticalHigh: (json['critical_high'] as num?)?.toDouble(),
        criticalLowOperator: json['critical_low_operator'] as String?,
        criticalHighOperator: json['critical_high_operator'] as String?,
        qualitativeNormal: json['qualitative_normal'] as String?,
        qualitativeAbnormalExample:
            json['qualitative_abnormal_example'] as String?,
        qualitativeCritical: json['qualitative_critical'] as String?,
        unit: json['unit'] as String?,
        population: json['population'] as String?,
        sex: json['sex'] as String?,
        ageGroup: json['age_group'] as String?,
        ageMin: (json['age_min'] as num?)?.toDouble(),
        ageMax: (json['age_max'] as num?)?.toDouble(),
        specimen: json['specimen'] as String?,
        method: json['method'] as String?,
        source: json['source'] as String,
        sourcePage: json['source_page'] as String?,
        sourcePdfPage: (json['source_pdf_page'] as num?)?.toInt(),
        sourceSection: json['source_section'] as String?,
        sourceText: json['source_text'] as String?,
        verificationStatus:
            (json['verification_status'] as String?) ?? 'pending_source',
        editorialStatus: json['editorial_status'] as String?,
        reviewer: json['reviewer'] as String?,
        reviewedAt: json['reviewed_at'] as String?,
        version: json['version'] as String?,
        condition: json['condition'] as String?,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'analyte_id': analyteId,
    'display_name': displayName,
    'aliases': aliases,
    'result_type': _resultTypeName(resultType),
    'criterion_kind': _criterionKindName(criterionKind),
    'normal_low': normalLow,
    'normal_high': normalHigh,
    'normal_low_operator': normalLowOperator,
    'normal_high_operator': normalHighOperator,
    'critical_low': criticalLow,
    'critical_high': criticalHigh,
    'critical_low_operator': criticalLowOperator,
    'critical_high_operator': criticalHighOperator,
    'qualitative_normal': qualitativeNormal,
    'qualitative_abnormal_example': qualitativeAbnormalExample,
    'qualitative_critical': qualitativeCritical,
    'unit': unit,
    'population': population,
    'sex': sex,
    'age_group': ageGroup,
    'age_min': ageMin,
    'age_max': ageMax,
    'specimen': specimen,
    'method': method,
    'source': source,
    'source_page': sourcePage,
    'source_pdf_page': sourcePdfPage,
    'source_section': sourceSection,
    'source_text': sourceText,
    'verification_status': verificationStatus,
    'editorial_status': editorialStatus,
    'reviewer': reviewer,
    'reviewed_at': reviewedAt,
    'version': version,
    'condition': condition,
  };
}

class AnalyteDefinition {
  final String id;
  final String category;
  final String analyte;
  final String displayName;
  final List<String> aliases;
  final List<String> panels;
  final List<ReferenceRecord> references;
  final bool enabled;

  const AnalyteDefinition({
    required this.id,
    required this.category,
    required this.analyte,
    required this.displayName,
    this.aliases = const [],
    this.panels = const [],
    this.references = const [],
    this.enabled = false,
  });

  factory AnalyteDefinition.fromJson(Map<String, dynamic> json) =>
      AnalyteDefinition(
        id: json['id'] as String,
        category: json['category'] as String,
        analyte: json['analyte'] as String,
        displayName: json['display_name'] as String,
        aliases: List<String>.from(json['aliases'] ?? const []),
        panels: List<String>.from(json['panels'] ?? const []),
        references: (json['references'] as List? ?? const [])
            .map((item) => ReferenceRecord.fromJson(item))
            .toList(),
        enabled: json['enabled'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'analyte': analyte,
    'display_name': displayName,
    'aliases': aliases,
    'panels': panels,
    'references': references.map((item) => item.toJson()).toList(),
    'enabled': enabled,
  };
}

/// Catálogo local de fuentes. Se carga aparte del banco histórico para
/// conservar la trazabilidad y permitir activar referencias verificadas para
/// uso personal sin reescribir las preguntas antiguas.
class ReferenceCatalog {
  final String catalogVersion;
  final String catalogStatus;
  final Map<String, dynamic> sourceManifest;
  final List<AnalyteDefinition> analytes;
  final List<ReferenceRecord> criticalRecords;

  const ReferenceCatalog({
    required this.catalogVersion,
    required this.catalogStatus,
    required this.sourceManifest,
    required this.analytes,
    required this.criticalRecords,
  });

  factory ReferenceCatalog.fromJson(Map<String, dynamic> json) =>
      ReferenceCatalog(
        catalogVersion: json['catalog_version'] as String,
        catalogStatus: json['catalog_status'] as String,
        sourceManifest: Map<String, dynamic>.from(
          json['source_manifest'] ?? const {},
        ),
        analytes: (json['analytes'] as List? ?? const [])
            .map((item) => AnalyteDefinition.fromJson(item))
            .toList(),
        criticalRecords: (json['critical_records'] as List? ?? const [])
            .map((item) => ReferenceRecord.fromJson(item))
            .toList(),
      );

  factory ReferenceCatalog.fromJsonString(String source) =>
      ReferenceCatalog.fromJson(jsonDecode(source));

  Map<String, dynamic> toJson() => {
    'catalog_version': catalogVersion,
    'catalog_status': catalogStatus,
    'source_manifest': sourceManifest,
    'analytes': analytes.map((item) => item.toJson()).toList(),
    'critical_records': criticalRecords.map((item) => item.toJson()).toList(),
  };

  Iterable<ReferenceRecord> get references => [
    for (final analyte in analytes) ...analyte.references,
    ...criticalRecords,
  ];

  AnalyteDefinition? analyte(String id) => analytes
      .cast<AnalyteDefinition?>()
      .firstWhere((item) => item!.id == id, orElse: () => null);

  /// Devuelve errores sin modificar el catálogo, para que la herramienta de
  /// revisión pueda mostrar todos los problemas en una sola pasada.
  List<String> validate() {
    final errors = <String>[];
    final analyteIds = <String>{};
    final referenceIds = <String>{};
    final allowedOperators = {'<', '<=', '>', '>='};
    final allowedStatuses = {
      'verified_source',
      'pending_source',
      'review_required',
      'approved',
    };
    for (final analyte in analytes) {
      if (!analyteIds.add(analyte.id)) {
        errors.add('Analito duplicado: ${analyte.id}');
      }
      for (final record in analyte.references) {
        _validateRecord(
          record,
          errors,
          referenceIds,
          allowedOperators,
          allowedStatuses,
          expectedAnalyteId: analyte.id,
        );
      }
    }
    for (final record in criticalRecords) {
      _validateRecord(
        record,
        errors,
        referenceIds,
        allowedOperators,
        allowedStatuses,
      );
      if (record.criterionKind != ReferenceCriterionKind.critical) {
        errors.add(
          'Registro crítico sin criterion_kind=critical: ${record.id}',
        );
      }
    }
    return errors;
  }

  void validateOrThrow() {
    final errors = validate();
    if (errors.isNotEmpty) {
      throw FormatException(errors.join('\n'));
    }
  }

  void _validateRecord(
    ReferenceRecord record,
    List<String> errors,
    Set<String> referenceIds,
    Set<String> allowedOperators,
    Set<String> allowedStatuses, {
    String? expectedAnalyteId,
  }) {
    if (!referenceIds.add(record.id)) {
      errors.add('Referencia duplicada: ${record.id}');
    }
    if (expectedAnalyteId != null && record.analyteId != expectedAnalyteId) {
      errors.add('Referencia ${record.id} apunta a otro analito');
    }
    if (record.id.trim().isEmpty || record.analyteId.trim().isEmpty) {
      errors.add('Referencia sin identidad: ${record.id}');
    }
    if (record.source.trim().isEmpty) {
      errors.add('Referencia sin fuente: ${record.id}');
    }
    if (!allowedStatuses.contains(record.verificationStatus)) {
      errors.add('Estado de verificación desconocido: ${record.id}');
    }
    if (record.sourcePdfPage != null && record.sourcePdfPage! <= 0) {
      errors.add('Página PDF inválida: ${record.id}');
    }
    if (record.normalLowOperator != null &&
        !allowedOperators.contains(record.normalLowOperator)) {
      errors.add('Operador normal inferior inválido: ${record.id}');
    }
    if (record.normalHighOperator != null &&
        !allowedOperators.contains(record.normalHighOperator)) {
      errors.add('Operador normal superior inválido: ${record.id}');
    }
    if (record.criticalLowOperator != null &&
        !allowedOperators.contains(record.criticalLowOperator)) {
      errors.add('Operador crítico inferior inválido: ${record.id}');
    }
    if (record.criticalHighOperator != null &&
        !allowedOperators.contains(record.criticalHighOperator)) {
      errors.add('Operador crítico superior inválido: ${record.id}');
    }
    if (record.normalLow == null &&
        record.normalHigh == null &&
        record.criticalLow == null &&
        record.criticalHigh == null &&
        record.qualitativeNormal == null &&
        record.qualitativeCritical == null &&
        record.verificationStatus != 'pending_source') {
      errors.add('Referencia sin criterio verificable: ${record.id}');
    }
    if (record.resultType == ReferenceResultType.qualitative &&
        record.unit != null &&
        record.unit!.trim().isNotEmpty) {
      errors.add('Resultado cualitativo con unidad: ${record.id}');
    }
  }
}
