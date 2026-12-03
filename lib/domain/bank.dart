import 'dart:convert';
import 'dart:math';
import 'models.dart';
import 'reference_catalog.dart';
import 'reference_tasks.dart';
import 'level_progress.dart';
import 'learning_levels.dart';
import 'clinical_priority.dart';

class ContentBank {
  final Map<String, dynamic> data;
  final bool includeDrafts;
  final bool includeReferenceDrafts;
  final ReferenceCatalog? referenceCatalog;
  final Map<String, dynamic>? pharmacologyData;
  Map<String, dynamic>? clinicalData;
  final Map<String, Map<String, dynamic>> _clinicalTemplatesById = {};
  List<Map<String, dynamic>>? _clinicalTemplatesCache;
  List<Map<String, dynamic>>? _allTemplatesCache;
  List<Map<String, dynamic>>? _templatesCache;
  final Set<String> loadedClinicalCategories = {};
  late final ReferenceTaskFactory? referenceTaskFactory =
      referenceCatalog == null
      ? null
      : ReferenceTaskFactory(
          referenceCatalog!,
          includeUnapproved: includeReferenceDrafts,
        );

  ContentBank(
    String json, {
    this.includeDrafts = false,
    this.includeReferenceDrafts = false,
    this.referenceCatalog,
    String? pharmacologyJson,
    String? clinicalJson,
    String? clinicalIndexJson,
  }) : data = jsonDecode(json),
       pharmacologyData = pharmacologyJson == null
           ? null
           : jsonDecode(pharmacologyJson) as Map<String, dynamic> {
    if (clinicalIndexJson != null) {
      clinicalData = jsonDecode(clinicalIndexJson) as Map<String, dynamic>;
    }
    if (clinicalJson != null) {
      final complete = jsonDecode(clinicalJson) as Map<String, dynamic>;
      clinicalData ??= complete;
      for (final item in List<Map<String, dynamic>>.from(
        complete['templates'] ?? const [],
      )) {
        _clinicalTemplatesById[item['id'] as String] = item;
      }
      loadedClinicalCategories.addAll(
        clinicalAreas.map((area) => area['id'] as String),
      );
    }
    validate();
  }

  void installClinicalChunk(String categoryId, Map<String, dynamic> chunk) {
    if (chunk['categoryId'] != categoryId) {
      throw FormatException('El banco clínico no corresponde a $categoryId.');
    }
    if (clinicalData?['version'] != null &&
        chunk['version'] != clinicalData!['version']) {
      throw const FormatException(
        'El índice clínico y sus preguntas no tienen la misma versión.',
      );
    }
    var addedTemplate = false;
    for (final item in List<Map<String, dynamic>>.from(
      chunk['templates'] ?? const [],
    )) {
      final id = item['id'];
      if (id is! String || id.isEmpty) {
        throw const FormatException('Una pregunta clínica no tiene ID.');
      }
      if (!_clinicalTemplatesById.containsKey(id)) {
        _clinicalTemplatesById[id] = item;
        addedTemplate = true;
      }
    }
    if (addedTemplate) {
      _clinicalTemplatesCache = null;
      _allTemplatesCache = null;
      _templatesCache = null;
    }
    loadedClinicalCategories.add(categoryId);
    validate();
  }

  String get version => data['version'];
  List<Map<String, dynamic>> get allTemplates => _allTemplatesCache ??= [
    ...List<Map<String, dynamic>>.from(data['templates']),
    ...?referenceTaskFactory?.templates(),
    ...List<Map<String, dynamic>>.from(
      pharmacologyData?['templates'] ?? const [],
    ),
    ...List<Map<String, dynamic>>.from(
      pharmacologyData?['indicationTemplates'] ?? const [],
    ),
    ...List<Map<String, dynamic>>.from(
      pharmacologyData?['doseTemplates'] ?? const [],
    ),
    ...List<Map<String, dynamic>>.from(
      pharmacologyData?['doseEntryTemplates'] ?? const [],
    ),
    ...clinicalTemplates,
  ];
  List<Map<String, dynamic>> get templates => _templatesCache ??= allTemplates
      .where((t) {
        if (t['moduleId'] == 'pharmacology') return true;
        if (t['moduleId'] == 'clinical') return t['status'] == 'personal_use';
        return includeDrafts ||
            t['status'] == 'approved' ||
            t['status'] == 'personal_use';
      })
      .toList(growable: false);

  List<Map<String, dynamic>> get clinicalTemplates =>
      _clinicalTemplatesCache ??= _clinicalTemplatesById.values.toList(
        growable: false,
      );

  List<Map<String, dynamic>> get clinicalAreas =>
      List<Map<String, dynamic>>.from(clinicalData?['areas'] ?? const []);

  List<Map<String, dynamic>> get clinicalStudyCollections =>
      List<Map<String, dynamic>>.from(
        clinicalData?['studyCollections'] ?? const [],
      );

  Set<String> get clinicalEligibleQuestionIds => {
    ...List<String>.from(clinicalData?['eligibleQuestionIds'] ?? const []),
    if (clinicalData?['eligibleQuestionIds'] == null)
      ...clinicalTemplates
          .where((item) => item['status'] == 'personal_use')
          .map((item) => item['id'] as String),
  };

  String questionCode(String id) {
    final indexCode =
        (clinicalData?['questionCodes'] as Map<String, dynamic>?)?[id];
    if (indexCode is String) return indexCode;
    final metadata =
        _clinicalTemplatesById[id]?['sourceMetadata'] as Map<String, dynamic>?;
    return metadata?['shortCode'] as String? ?? id;
  }

  List<Map<String, dynamic>> get clinicalThemes =>
      List<Map<String, dynamic>>.from(
        clinicalData?['themes'] ??
            clinicalTemplates
                .map(
                  (item) => {
                    'id': item['clinicalTheme'],
                    'name': item['clinicalTheme'],
                  },
                )
                .toSet()
                .toList(),
      );
  List<Map<String, dynamic>> get clinicalFolders =>
      List<Map<String, dynamic>>.from(
        clinicalData?['folders'] ??
            [
              {
                'id': 'respiratorio',
                'name': 'Respiratorio',
                'themeIds': clinicalThemes
                    .map((theme) => theme['id'] as String)
                    .toList(),
              },
            ],
      );

  /// Explicit concept/skill inventory used by the N1–N6 progress evaluator.
  /// Drafts stay out because this is built from the same eligible templates
  /// used for practice.
  List<LevelObjective> get levelObjectives {
    final objectives = <String, LevelObjective>{};
    void add(LevelObjective objective) {
      objectives.putIfAbsent(objective.key, () => objective);
    }

    for (final item in templates) {
      if (item['moduleId'] == 'pharmacology') continue;
      final level = item['level'] as int? ?? 0;
      if (level < 1 || level > 4) continue;
      if (item['kind'] == 'reference') {
        try {
          final question = instantiate(item, Random(0));
          final matchingReferences = referenceCatalog?.references
              .where((record) => record.id == item['referenceId'])
              .toList();
          final reference =
              matchingReferences == null || matchingReferences.isEmpty
              ? null
              : matchingReferences.first;
          add(
            LevelObjective(
              level: question.level,
              topic: question.topic,
              conceptId: question.conceptId,
              skillId: question.skillId,
              contextKey: question.referenceId ?? question.population,
              clinicalPriorityLevel:
                  reference?.criterionKind == ReferenceCriterionKind.critical
                  ? ClinicalPriorities.forCriticalRecord(
                      reference!.analyteId,
                    ).value
                  : ClinicalPriorities.forAnalyte(
                      reference?.analyteId ?? '',
                    ).value,
            ),
          );
        } catch (_) {
          // An unavailable reference cannot become an objective to master.
        }
        continue;
      }
      final analyteId = item['analyte'] as String?;
      if (analyteId == null) continue;
      final definition = analyte(analyteId);
      final kind = item['kind'];
      final skill = switch (kind) {
        'recognition' => 'normal_range_recall',
        'multiple' => 'boundary_discrimination',
        'pattern' => 'relation',
        _ => 'classification',
      };
      final femaleRange = definition['female'] as Map<String, dynamic>?;
      final populations = <String>{
        definition['context'] as String? ?? 'Adulto',
        if (femaleRange != null && (analyteId == 'hb' || analyteId == 'hct'))
          'Mujer adulta no embarazada',
      };
      for (final population in populations) {
        add(
          LevelObjective(
            level: level,
            topic: definition['topic'] as String? ?? 'laboratorio',
            conceptId: 'lab:$analyteId',
            skillId: skill,
            contextKey: population,
            clinicalPriorityLevel: ClinicalPriorities.forAnalyte(
              analyteId,
            ).value,
          ),
        );
      }
    }

    for (final item in clinicalPatterns) {
      final level = item['level'] as int? ?? 4;
      if (level < 2 || level > 6) continue;
      add(
        LevelObjective(
          level: level,
          topic: item['topic'] as String? ?? 'hemograma',
          conceptId: 'pattern:${item['category']}',
          skillId: level == 4
              ? 'relation'
              : level == 5
              ? 'report_reading'
              : 'integration',
          contextKey: 'Adulto',
          clinicalPriorityLevel: ClinicalPriorities.forTemplate(item).value,
        ),
      );
    }
    return List.unmodifiable(objectives.values);
  }

  /// Curated, compact pattern tasks. They intentionally live outside the
  /// numeric laboratory templates so the original IDs remain stable.
  List<Map<String, dynamic>> get clinicalPatterns => [
    _pattern(
      'pat_hyponatremia_hypotonic',
      'Hiponatremia hipotónica',
      'Na sérico ↓ · Osmolalidad plasmática ↓ · contexto de hiponatremia',
      'Hiponatremia hipotónica',
      [
        'Hiponatremia hipotónica',
        'Hiponatremia hipertónica',
        'Hiponatremia isotónica',
        'Sin patrón definido',
      ],
    ),
    _pattern(
      'pat_hyponatremia_hypertonic',
      'Hiponatremia hipertónica',
      'Na sérico ↓ · Osmolalidad plasmática ↑ · glucosa u otro osmolo efectivo ↑',
      'Hiponatremia hipertónica',
      [
        'Hiponatremia hipotónica',
        'Hiponatremia hipertónica',
        'Hiponatremia isotónica',
        'Sin patrón definido',
      ],
    ),
    _pattern(
      'pat_hyponatremia_isotonic',
      'Hiponatremia isotónica',
      'Na sérico ↓ · Osmolalidad plasmática ↔ · sospecha de pseudohiponatremia',
      'Hiponatremia isotónica',
      [
        'Hiponatremia hipotónica',
        'Hiponatremia hipertónica',
        'Hiponatremia isotónica',
        'Sin patrón definido',
      ],
    ),
    _pattern(
      'pat_hyponatremia_urine',
      'Hiponatremia con orina concentrada',
      'Na sérico ↓ · Osm plasmática ↓ · Osm urinaria ↑ · Na urinario ↑',
      'Hiponatremia hipotónica con orina concentrada',
      [
        'Hiponatremia hipotónica con orina concentrada',
        'Pérdida renal de agua libre',
        'Hiponatremia hipertónica',
        'Sin patrón definido',
      ],
    ),
    _pattern(
      'hcg_pul_n2',
      'β-hCG · embarazo de localización desconocida',
      'β-hCG positiva · ecografía transvaginal sin localización concluyente · paciente estable',
      'Valorar síntomas, β-hCG seriada y ecografía transvaginal de seguimiento',
      [
        'Valorar síntomas, β-hCG seriada y ecografía transvaginal de seguimiento',
        'La β-hCG aislada determina la localización',
        'Descartar embarazo ectópico por no ver saco en una ecografía temprana',
        'Confirmar mola solo por la concentración de β-hCG',
      ],
      level: 2,
      topic: 'reproductive',
      sourceIds: const ['nice_ng126'],
    ),
    _pattern(
      'hcg_sac_embryo_n4',
      'β-hCG · saco gestacional y embrión',
      'β-hCG detectable · saco intrauterino visible en ecografía temprana · embrión aún no visible',
      'Relacionar la imagen con la edad gestacional y el momento del estudio; un único hallazgo muy temprano puede requerir seguimiento',
      [
        'Relacionar la imagen con la edad gestacional y el momento del estudio; un único hallazgo muy temprano puede requerir seguimiento',
        'La β-hCG garantiza que el embrión ya deba visualizarse',
        'La ausencia inicial de embrión confirma embarazo molar',
        'El resultado localiza por sí solo la gestación',
      ],
      level: 4,
      topic: 'reproductive',
      sourceIds: const ['nice_ng126'],
    ),
    _pattern(
      'hcg_report_unknown_location_n5',
      'Informe · embarazo de localización desconocida',
      'β-hCG positiva · ecografía transvaginal sin saco intrauterino ni hallazgo extrauterino concluyente',
      'Embarazo de localización desconocida: correlacionar síntomas, mediciones seriadas y seguimiento ecográfico',
      [
        'Embarazo de localización desconocida: correlacionar síntomas, mediciones seriadas y seguimiento ecográfico',
        'Embarazo ectópico confirmado solo por β-hCG',
        'Embarazo intrauterino confirmado aunque no se localice',
        'Resultado normal que no requiere seguimiento',
      ],
      level: 5,
      topic: 'reproductive',
      sourceIds: const ['nice_ng126'],
    ),
    _pattern(
      'hcg_molar_microcontext_n6',
      'β-hCG · sospecha de enfermedad trofoblástica',
      'Sangrado vaginal · útero mayor al esperado · β-hCG elevada · hallazgos ecográficos uterinos vesiculares',
      'El conjunto aumenta la sospecha de mola hidatidiforme y requiere evaluación con β-hCG y ecografía pélvica',
      [
        'El conjunto aumenta la sospecha de mola hidatidiforme y requiere evaluación con β-hCG y ecografía pélvica',
        'La β-hCG aislada confirma mola sin imagen ni evaluación adicional',
        'La ausencia de embrión por sí sola confirma mola',
        'El conjunto descarta enfermedad trofoblástica',
      ],
      level: 6,
      topic: 'reproductive',
      sourceIds: const ['nci_gtd'],
    ),
    _pattern(
      'pat_microcytic',
      'Anemia microcítica',
      'Hb ↓ · VCM ↓ · HCM ↓',
      'Anemia microcítica',
      [
        'Anemia microcítica',
        'Anemia normocítica',
        'Anemia macrocítica',
        'Policitemia',
      ],
    ),
    _pattern(
      'pat_normocytic',
      'Anemia normocítica',
      'Hb ↓ · VCM ↔',
      'Anemia normocítica',
      [
        'Anemia microcítica',
        'Anemia normocítica',
        'Anemia macrocítica',
        'Policitemia',
      ],
    ),
    _pattern(
      'pat_macrocytic',
      'Anemia macrocítica',
      'Hb ↓ · VCM ↑',
      'Anemia macrocítica',
      [
        'Anemia microcítica',
        'Anemia normocítica',
        'Anemia macrocítica',
        'Policitemia',
      ],
    ),
    _pattern(
      'pat_iron_deficiency',
      'Anemia ferropénica',
      'Hb ↓ · VCM ↓ · Ferritina ↓ · saturación de transferrina ↓',
      'Anemia ferropénica',
      [
        'Anemia ferropénica',
        'Anemia megaloblástica',
        'Anemia hemolítica',
        'Hemorragia aguda',
      ],
    ),
    _pattern(
      'pat_megaloblastic',
      'Anemia megaloblástica',
      'Hb ↓ · VCM ↑ · Neutrófilos hipersegmentados',
      'Anemia megaloblástica',
      [
        'Anemia ferropénica',
        'Anemia megaloblástica',
        'Anemia hemolítica',
        'Hemorragia aguda',
      ],
    ),
    _pattern(
      'pat_hemolytic',
      'Anemia hemolítica',
      'Hb ↓ · Reticulocitos ↑ · LDH ↑ · Haptoglobina ↓',
      'Anemia hemolítica',
      [
        'Anemia ferropénica',
        'Anemia megaloblástica',
        'Anemia hemolítica',
        'Hemorragia aguda',
      ],
    ),
    _pattern(
      'pat_acute_bleeding',
      'Hemorragia aguda',
      'Hb inicialmente ↔ · Reticulocitos aún ↔ · contexto de pérdida reciente',
      'Hemorragia aguda',
      [
        'Anemia hemolítica',
        'Hemorragia aguda',
        'Anemia ferropénica',
        'Policitemia',
      ],
    ),
    _pattern(
      'pat_polycythemia_vera',
      'Policitemia vera',
      'Hb ↑ · Hto ↑ · Eritropoyetina ↓',
      'Patrón sugestivo de policitemia vera',
      [
        'Policitemia secundaria',
        'Patrón sugestivo de policitemia vera',
        'Anemia hemolítica',
        'Hemorragia aguda',
      ],
    ),
    _pattern('pat_itp', 'PTI', 'Plaquetas ↓ aisladas · TP ↔ · TTPa ↔', 'PTI', [
      'PTI',
      'CID',
      'Déficit de vitamina K',
      'Efecto de warfarina',
    ]),
    _pattern(
      'pat_dic',
      'CID',
      'Plaquetas ↓ · TP ↑ · TTPa ↑ · Fibrinógeno ↓ · Dímero D ↑',
      'CID',
      ['PTI', 'CID', 'Déficit de vitamina K', 'Efecto de warfarina'],
    ),
    _pattern(
      'pat_vitamin_k',
      'Déficit de vitamina K',
      'TP ↑ predominante · TTPa inicialmente ↔ · Fibrinógeno ↔',
      'Déficit de vitamina K',
      ['PTI', 'CID', 'Déficit de vitamina K', 'Efecto de warfarina'],
    ),
    _pattern(
      'pat_warfarin',
      'Warfarina',
      'TP/INR ↑ · TTPa puede ↔ · Fibrinógeno ↔',
      'Efecto de warfarina',
      ['PTI', 'CID', 'Déficit de vitamina K', 'Efecto de warfarina'],
    ),
    _pattern(
      'pat_hepatocellular',
      'Patrón hepatocelular',
      'ALT/AST ↑ predominante · FA ↑ leve o proporcionalmente menor',
      'Patrón hepatocelular',
      [
        'Patrón hepatocelular',
        'Patrón colestásico',
        'Patrón mixto',
        'Función sintética conservada',
      ],
    ),
    _pattern(
      'pat_cholestatic',
      'Patrón colestásico',
      'FA ↑ predominante · GGT ↑ · ALT/AST ↑ leve',
      'Patrón colestásico',
      [
        'Patrón hepatocelular',
        'Patrón colestásico',
        'Patrón mixto',
        'Función sintética conservada',
      ],
    ),
    _pattern(
      'pat_mixed',
      'Patrón mixto',
      'ALT/AST ↑ y FA ↑ en proporción relevante',
      'Patrón mixto',
      [
        'Patrón hepatocelular',
        'Patrón colestásico',
        'Patrón mixto',
        'Función sintética conservada',
      ],
    ),
    _pattern(
      'pat_liver_failure',
      'Insuficiencia hepática',
      'INR ↑ · Albúmina ↓ · Bilirrubina ↑',
      'Deterioro de función sintética hepática',
      [
        'Patrón hepatocelular',
        'Deterioro de función sintética hepática',
        'Patrón colestásico',
        'Función sintética conservada',
      ],
    ),
    _pattern(
      'pat_alcohol',
      'Hepatopatía asociada a alcohol',
      'AST ↑ mayor que ALT · relación aproximada >2',
      'Hepatopatía asociada a alcohol',
      [
        'Hepatopatía asociada a alcohol',
        'Patrón hepatocelular inespecífico',
        'Patrón colestásico',
        'Sin patrón definido',
      ],
    ),
    _pattern(
      'pat_direct_bilirubin',
      'Hiperbilirrubinemia directa',
      'Bilirrubina directa ↑ · orina oscura posible',
      'Hiperbilirrubinemia directa',
      [
        'Hiperbilirrubinemia directa',
        'Hiperbilirrubinemia indirecta',
        'Hemólisis aislada',
        'Sin patrón definido',
      ],
    ),
    _pattern(
      'pat_indirect_bilirubin',
      'Hiperbilirrubinemia indirecta',
      'Bilirrubina indirecta ↑ · bilirrubina directa ↔',
      'Hiperbilirrubinemia indirecta',
      [
        'Hiperbilirrubinemia directa',
        'Hiperbilirrubinemia indirecta',
        'Colestasis',
        'Sin patrón definido',
      ],
    ),
    _pattern(
      'pat_nephrotic',
      'Síndrome nefrótico',
      'Proteinuria masiva · Albúmina ↓ · Edema · Lípidos ↑',
      'Síndrome nefrótico',
      [
        'Síndrome nefrótico',
        'Síndrome nefrítico',
        'Insuficiencia hepática',
        'Deshidratación',
      ],
    ),
    _pattern(
      'report_hemograma_anemia',
      'Informe · hemograma',
      'Hb 8,9 g/dL · Hcto 28 % · VCM 72 fL · Plaquetas 280.000/µL · Leucocitos 7.400/µL',
      'Hemoglobina y hematocrito bajos con VCM bajo',
      [
        'Hemoglobina y hematocrito bajos con VCM bajo',
        'Plaquetas elevadas aisladas',
        'Leucocitosis marcada',
        'Informe sin alteraciones',
      ],
      level: 5,
      topic: 'hemograma',
    ),
    _pattern(
      'report_hepatic_cholestasis',
      'Informe · perfil hepático',
      'ALT 58 U/L · AST 62 U/L · FA 680 U/L · GGT 410 U/L · BT 3,2 mg/dL',
      'Predominio colestásico',
      [
        'Predominio colestásico',
        'Predominio hepatocelular',
        'Función renal alterada',
        'Informe sin alteraciones',
      ],
      level: 5,
      topic: 'hepatico',
    ),
    _pattern(
      'report_renal_nephrotic',
      'Informe · perfil renal',
      'Creatinina 0,9 mg/dL · Albúmina 2,1 g/dL · Proteinuria 4,8 g/día · Colesterol 320 mg/dL',
      'Relación compatible con síndrome nefrótico',
      [
        'Relación compatible con síndrome nefrótico',
        'Insuficiencia renal aguda',
        'Patrón hepatocelular',
        'Informe sin alteraciones',
      ],
      level: 5,
      topic: 'renal',
    ),
    _pattern(
      'report_coagulation_combined',
      'Informe · coagulación',
      'Plaquetas 65.000/µL · TP 24 s · TTPa 92 s · Fibrinógeno 90 mg/dL',
      'Alteración combinada de pruebas de coagulación',
      [
        'Alteración combinada de pruebas de coagulación',
        'Alteración aislada de plaquetas',
        'Alteración predominante de TP',
        'Informe sin alteraciones',
      ],
      level: 5,
      topic: 'coagulation',
    ),
    _pattern(
      'report_gas_metabolic_acidosis',
      'Informe · gasometría',
      'pH 7,25 · PCO₂ 28 mmHg · HCO₃⁻ 12 mEq/L · PO₂ 92 mmHg',
      'Acidemia con componente metabólico predominante',
      [
        'Acidemia con componente metabólico predominante',
        'Alcalemia con componente respiratorio',
        'Acidosis respiratoria aislada',
        'Gasometría sin alteraciones',
      ],
      level: 5,
      topic: 'blood_gas',
    ),
    _pattern(
      'report_urinalysis_nephritic',
      'Informe · orina y sedimento',
      'Proteínas ++ · Eritrocitos 20/campo · Leucocitos 4/campo · Cilindros hemáticos presentes',
      'Sedimento con hematuria y cilindros hemáticos',
      [
        'Sedimento con hematuria y cilindros hemáticos',
        'Glucosuria aislada',
        'Piuria aislada',
        'Examen sin alteraciones',
      ],
      level: 5,
      topic: 'urinalysis',
    ),
    _pattern(
      'report_lipid_multiple',
      'Informe · perfil lipídico',
      'Colesterol total 260 mg/dL · HDL-C 35 mg/dL · LDL-C 175 mg/dL · Triglicéridos 220 mg/dL',
      'Alteraciones múltiples del perfil lipídico',
      [
        'Alteraciones múltiples del perfil lipídico',
        'HDL-C aislado bajo',
        'Triglicéridos aislados elevados',
        'Perfil lipídico sin alteraciones',
      ],
      level: 5,
      topic: 'lipids',
    ),
    _pattern(
      'report_differential_neutrophilia',
      'Informe · leucograma diferencial',
      'Leucocitos 18.000/µL · Neutrófilos 85 % · Linfocitos 10 % · Plaquetas 280.000/µL',
      'Leucocitosis con predominio neutrofílico',
      [
        'Leucocitosis con predominio neutrofílico',
        'Leucopenia con neutropenia',
        'Linfocitosis aislada',
        'Leucograma sin alteraciones',
      ],
      level: 5,
      topic: 'differential',
    ),
    _pattern(
      'micro_renal_hyperkalemia',
      'Microcontexto · hiperkalemia',
      'K 6,3 mEq/L · Creatinina 1,8 mg/dL · ECG con ondas T picudas',
      'Hiperkalemia con función renal alterada',
      [
        'Hiperkalemia con función renal alterada',
        'Hipokalemia por pérdidas digestivas',
        'Hiponatremia hipotónica aislada',
        'Informe sin alteraciones relevantes',
      ],
      level: 6,
      topic: 'renal',
      contextText: 'Paciente con debilidad muscular y tratamiento con IECA.',
    ),
    _pattern(
      'micro_hepatic_jaundice',
      'Microcontexto · ictericia',
      'ALT 820 U/L · AST 760 U/L · FA 190 U/L · BT directa 5,2 mg/dL',
      'Patrón hepatocelular con hiperbilirrubinemia directa',
      [
        'Patrón hepatocelular con hiperbilirrubinemia directa',
        'Patrón colestásico puro',
        'Síndrome nefrótico',
        'Informe sin alteraciones relevantes',
      ],
      level: 6,
      topic: 'hepatico',
      contextText: 'Paciente con ictericia y orina oscura de inicio reciente.',
    ),
    _pattern(
      'micro_acid_base',
      'Microcontexto · ácido-base',
      'pH 7,28 · HCO₃⁻ 16 mEq/L · pCO₂ 31 mmHg',
      'Acidosis metabólica con compensación respiratoria',
      [
        'Acidosis metabólica con compensación respiratoria',
        'Alcalosis respiratoria aguda',
        'Acidosis respiratoria sin compensación',
        'Gasometría sin alteraciones',
      ],
      level: 6,
      topic: 'electrolitos',
      contextText:
          'Paciente con taquipnea y malestar general; interpreta los hallazgos y reconoce el patrón.',
    ),
    _pattern(
      'micro_hypotonic_hyponatremia',
      'Microcontexto · hiponatremia',
      'Na 122 mEq/L · Osm plasmática 265 mOsm/kg · Osm urinaria 600 mOsm/kg · Na urinario 55 mEq/L',
      'Hiponatremia hipotónica con orina concentrada',
      [
        'Hiponatremia hipotónica con orina concentrada',
        'Hiponatremia hipertónica',
        'Pseudohiponatremia',
        'Resultados sin relación definida',
      ],
      level: 6,
      topic: 'electrolitos',
      contextText:
          'Paciente con náuseas y cefalea; interpreta los hallazgos y reconoce el patrón.',
    ),
    _pattern(
      'micro_respiratory_acidosis',
      'Microcontexto · gasometría',
      'pH 7,28 · PCO₂ 60 mmHg · HCO₃⁻ 28 mEq/L · PO₂ 68 mmHg',
      'Acidosis respiratoria con compensación metabólica',
      [
        'Acidosis respiratoria con compensación metabólica',
        'Acidosis metabólica',
        'Alcalosis respiratoria',
        'Trastorno sin relación definida',
      ],
      level: 6,
      topic: 'blood_gas',
      contextText:
          'Paciente con hipoventilación; interpreta el patrón gasométrico.',
    ),
    _pattern(
      'micro_iron_deficiency',
      'Microcontexto · anemia',
      'Hb 8,4 g/dL · VCM 68 fL · HCM baja · Ferritina disminuida',
      'Patrón compatible con anemia ferropénica',
      [
        'Patrón compatible con anemia ferropénica',
        'Anemia megaloblástica',
        'Anemia hemolítica',
        'Hemograma sin alteraciones relevantes',
      ],
      level: 6,
      topic: 'hemograma',
      contextText:
          'Paciente con cansancio; identifica la asociación de resultados, no una causa definitiva.',
    ),
    _pattern(
      'micro_coagulation_vitamin_k',
      'Microcontexto · coagulación',
      'INR 4,8 · TP prolongado · TTPa dentro de referencia · Fibrinógeno conservado',
      'Alteración predominante de la vía extrínseca',
      [
        'Alteración predominante de la vía extrínseca',
        'Alteración predominante de la vía intrínseca',
        'Alteración combinada con fibrinógeno bajo',
        'Coagulación sin alteraciones relevantes',
      ],
      level: 6,
      topic: 'coagulation',
      contextText:
          'Paciente en control de anticoagulación; interpreta el patrón, no ajustes tratamiento.',
    ),
    _pattern(
      'micro_nephrotic_pattern',
      'Microcontexto · función renal',
      'Proteinuria 4,8 g/día · Albúmina 2,1 g/dL · Colesterol 320 mg/dL · Edema periférico',
      'Patrón compatible con síndrome nefrótico',
      [
        'Patrón compatible con síndrome nefrótico',
        'Patrón hepatocelular',
        'Deshidratación aislada',
        'Resultados sin relación definida',
      ],
      level: 6,
      topic: 'renal',
      contextText:
          'Paciente con edema; integra los resultados y reconoce el patrón principal.',
    ),
  ];

  Map<String, dynamic> _pattern(
    String id,
    String title,
    String prompt,
    String answer,
    List<String> options, {
    int level = 4,
    String? topic,
    String? contextText,
    List<String>? sourceIds,
  }) {
    final inferredTopic =
        topic ??
        (id.contains('hyponatremia')
            ? 'electrolitos'
            : id.contains('liver') ||
                  id.contains('bilirubin') ||
                  id.contains('alcohol') ||
                  id.contains('hepat') ||
                  id.contains('cholestatic') ||
                  id.contains('mixed')
            ? 'hepatico'
            : id.contains('nephrotic')
            ? 'renal'
            : 'hemograma');
    return {
      'id': id,
      'analyte': 'na',
      'kind': 'clinical_pattern',
      'level': level,
      'category': title,
      'title': title,
      'prompt': prompt,
      'answer': answer,
      'options': options,
      'status': 'approved',
      'version': 1,
      'sourceIds': sourceIds ?? ['abim2026'],
      'topic': inferredTopic,
      'contextText': contextText,
    };
  }

  Map<String, dynamic> template(String id) =>
      templates.firstWhere((t) => t['id'] == id);
  Map<String, dynamic> analyte(String id) => (data['analytes'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((a) => a['id'] == id);
  void validate() {
    final ids = <String>{};
    final sourceIds = (data['sources'] as List).map((s) => s['id']).toSet();
    if (pharmacologyData != null) {
      final guides = List<Map<String, dynamic>>.from(
        pharmacologyData!['drugData'] ?? const [],
      );
      final guideAliases = <String>{};
      if (guides.isEmpty ||
          guides.any((guide) {
            final aliases = List<String>.from(guide['aliases'] ?? const []);
            final hasDuplicateAlias = aliases.any(
              (alias) => !guideAliases.add(alias),
            );
            return aliases.isEmpty ||
                hasDuplicateAlias ||
                [
                  'name',
                  'indications',
                  'dosing',
                  'considerations',
                  'source',
                ].any((key) => (guide[key] as String? ?? '').trim().isEmpty);
          })) {
        throw FormatException('Catálogo de referencia de Fármacos inválido');
      }
      final doseTemplates = List<Map<String, dynamic>>.from(
        pharmacologyData!['doseTemplates'] ?? const [],
      );
      final doseEntryTemplates = List<Map<String, dynamic>>.from(
        pharmacologyData!['doseEntryTemplates'] ?? const [],
      );
      final doseAliases = Map<String, dynamic>.from(
        pharmacologyData!['doseAliases'] ?? const {},
      );
      final allDoseTemplates = [...doseTemplates, ...doseEntryTemplates];
      final doseTemplateIds = allDoseTemplates
          .map((template) => template['id'])
          .toList();
      final uniqueDoseTemplateIds = doseTemplateIds.toSet();
      if (allDoseTemplates.isEmpty ||
          doseAliases.length != allDoseTemplates.length ||
          uniqueDoseTemplateIds.length != doseTemplateIds.length ||
          doseAliases.keys
              .toSet()
              .difference(uniqueDoseTemplateIds)
              .isNotEmpty ||
          allDoseTemplates.any(
            (template) =>
                doseAliases[template['id']] is! String ||
                !guideAliases.contains(doseAliases[template['id']]),
          )) {
        throw FormatException('Catálogo de dosis de Fármacos inválido');
      }
    }
    for (final t in allTemplates) {
      if (t['moduleId'] == 'clinical') {
        final options = List<String>.from(t['options'] ?? const []);
        final status = t['status'] as String?;
        final answers = List<String>.from(t['correctAnswers'] ?? const []);
        final sourceMetadata =
            t['sourceMetadata'] as Map<String, dynamic>? ?? const {};
        final isPending = status == 'pending';
        final validAnswer =
            answers.length == 1 &&
            options.where((option) => option == answers.single).length == 1 &&
            t['answer'] == answers.single;
        if (!ids.add(t['id']) ||
            t['kind'] != 'clinical_single' ||
            (t['clinicalTheme'] as String? ?? '').trim().isEmpty ||
            (t['clinicalPath'] as List? ?? const []).length < 4 ||
            (t['prompt'] as String? ?? '').trim().isEmpty ||
            !['personal_use', 'pending'].contains(status) ||
            (isPending && (t['pendingReason'] as String? ?? '').isEmpty) ||
            (!isPending && (!validAnswer || options.length < 3)) ||
            sourceMetadata['internalId'] != t['id'] ||
            (t['sources'] as List? ?? const []).isEmpty) {
          throw FormatException('Pregunta de Clínica inválida: ${t['id']}');
        }
        continue;
      }
      if (t['moduleId'] == 'pharmacology') {
        final isDoseEntry = t['taskType'] == 'dose_entry';
        final correct = List<String>.from(t['correctAnswers'] ?? [t['answer']]);
        final options = List<String>.from(t['options'] as List);
        if (!ids.add(t['id']) ||
            ![
              'pharma_single',
              'pharma_multi',
              if (isDoseEntry) 'pharma_dose_input',
            ].contains(t['kind']) ||
            (t['taskType'] != null &&
                t['taskType'] != 'dose_recognition' &&
                t['taskType'] != 'dose_entry' &&
                t['taskType'] != 'treatment_selection') ||
            correct.isEmpty ||
            (isDoseEntry
                ? (t['numericAnswer'] is! List ||
                      (t['numericAnswer'] as List).isEmpty ||
                      (t['numericAnswer'] as List).length > 2 ||
                      (t['inputLabels'] as List? ?? const []).length !=
                          (t['numericAnswer'] as List).length ||
                      (t['inputUnit'] as String? ?? '').trim().isEmpty ||
                      options.isNotEmpty)
                : correct.any((item) => !options.contains(item)) ||
                      options.length < 3 ||
                      (t['kind'] == 'pharma_multi' &&
                          options.every(correct.contains))) ||
            (t['references'] as List? ?? const []).isEmpty) {
          throw FormatException('Pregunta de Fármacos inválida: ${t['id']}');
        }
        continue;
      }
      if (!ids.add(t['id']) ||
          !['draft', 'approved', 'personal_use'].contains(t['status'])) {
        throw FormatException('Plantilla inválida: ${t['id']}');
      }
      if (t['status'] == 'approved' &&
          ((t['reviewer'] as String? ?? '').trim().isEmpty ||
              DateTime.tryParse(t['reviewedAt'] as String? ?? '') == null)) {
        throw FormatException('Falta aprobación: ${t['id']}');
      }
      if (t['kind'] == 'reference') {
        if (referenceTaskFactory == null ||
            ![0, 1, 2, 3].contains(t['level']) ||
            t['referenceId'] is! String ||
            t['referenceTaskKind'] is! String) {
          throw FormatException('Referencia inválida: ${t['id']}');
        }
        continue;
      }
      final a = analyte(t['analyte']);
      if ((a['min'] as num) >= (a['max'] as num)) {
        throw FormatException('Intervalo inválido');
      }
      for (final band in ['low', 'normal', 'high']) {
        for (final n in a[band] as List) {
          final valid = switch (band) {
            'low' => n < a['min'],
            'high' => n > a['max'],
            _ => n >= a['min'] && n <= a['max'],
          };
          if (!valid) {
            throw FormatException('Variante fuera de banda: ${t['id']}');
          }
        }
      }
      if ((t['sourceIds'] as List).isEmpty ||
          !(t['sourceIds'] as List).every(sourceIds.contains)) {
        throw FormatException('Falta fuente');
      }
      if (![
            'recognition',
            'identify',
            'multiple',
            'pattern',
          ].contains(t['kind']) ||
          ![1, 2, 3, 4].contains(t['level'])) {
        throw FormatException('Tipo o nivel inválido: ${t['id']}');
      }
      if (t['kind'] == 'pattern') analyte(t['second']);
    }
  }

  Question instantiate(
    Map<String, dynamic> t,
    Random random, {
    int? levelOverride,
  }) {
    if (t['moduleId'] == 'pharmacology') {
      final taskType = t['taskType'] as String? ?? 'treatment_selection';
      final isDoseEntry = taskType == 'dose_entry';
      final options = List<String>.from(t['options'] as List)..shuffle(random);
      final correctAnswers = List<String>.from(
        t['correctAnswers'] ?? [t['answer']],
      );
      final references = List<String>.from(
        (t['references'] as List).map((source) {
          final value = source as String;
          return value.startsWith('MSD Manual')
              ? '$value · consultado el 04-10-2026'
              : value;
        }),
      );
      final drugData = List<Map<String, dynamic>>.from(
        pharmacologyData?['drugData'] ?? const [],
      );
      final doseAliases = Map<String, dynamic>.from(
        pharmacologyData?['doseAliases'] ?? const {},
      );
      for (final guide in drugData) {
        final aliases = List<String>.from(guide['aliases'] as List);
        final selectedDrugAlias = doseAliases[t['id']];
        if (!correctAnswers.any(aliases.contains) &&
            !aliases.contains(selectedDrugAlias)) {
          continue;
        }
        references.add(
          '${guide['source']}\n'
          'Fármaco: ${guide['name']}\n'
          'Indicaciones incluidas: ${guide['indications']}\n'
          'Posología y vía del material: ${guide['dosing']}\n'
          'Consideraciones: ${guide['considerations']}',
        );
        references.addAll(
          List<String>.from(guide['additionalSources'] ?? const []),
        );
      }
      return Question(
        id: newId(),
        templateId: t['id'] as String,
        conceptId: 'pharm:${t['conceptId'] ?? t['id']}',
        topic: 'urgencias',
        version: pharmacologyData?['version'] as String? ?? 'pharmacology-v1',
        title: isDoseEntry
            ? 'Escribe la dosis'
            : taskType == 'dose_recognition'
            ? 'Reconoce la dosis'
            : t['kind'] == 'pharma_multi'
            ? 'Selecciona todos los indicados'
            : 'Tratamiento indicado',
        prompt: t['prompt'] as String,
        context: t['context'] as String? ?? 'Adultos · Urgencias',
        reference: references.join('\n'),
        explanation: t['explanation'] as String,
        level: 1,
        options: options,
        sources: references,
        answer: isDoseEntry
            ? List<num>.from(t['numericAnswer'] as List).join('|')
            : correctAnswers.length == 1
            ? correctAnswers.single
            : correctAnswers.join(' | '),
        correctAnswers: isDoseEntry ? [t['answer'] as String] : correctAnswers,
        moduleId: 'pharmacology',
        presentationKind: isDoseEntry
            ? 'dose_input'
            : t['kind'] == 'pharma_multi'
            ? 'multi_select'
            : 'single_choice',
        population: 'Adulto',
        skillId: isDoseEntry
            ? 'dose_entry'
            : taskType == 'dose_recognition'
            ? 'dose_recognition'
            : 'treatment_selection',
        inputUnit: isDoseEntry ? t['inputUnit'] as String? : null,
        inputLabels: isDoseEntry
            ? List<String>.from(t['inputLabels'] ?? const [])
            : const [],
        numericAnswer: isDoseEntry
            ? List<num>.from(
                t['numericAnswer'] as List,
              ).map((value) => value.toDouble()).toList()
            : const [],
        variantFingerprint: '${t['id']}|${correctAnswers.join('|')}',
      );
    }
    if (t['moduleId'] == 'clinical') {
      if (t['status'] != 'personal_use') {
        throw StateError('La pregunta clínica está pendiente de verificación.');
      }
      final options = List<String>.from(t['options'] as List);
      final correctAnswers = List<String>.from(t['correctAnswers'] as List);
      final sources = List<String>.from(t['sources'] as List);
      final clinicalPath = List<String>.from(t['clinicalPath'] as List);
      return Question(
        id: newId(),
        templateId: t['id'] as String,
        conceptId: t['conceptId'] as String,
        topic: t['topic'] as String? ?? 'respiratorio',
        version: clinicalData?['version'] as String? ?? 'clinical-v1',
        title: t['title'] as String? ?? 'Pregunta de banco',
        prompt: t['prompt'] as String,
        context: 'Clínica · ${clinicalPath[2]}',
        reference: '',
        explanation: t['explanation'] as String? ?? '',
        level: t['level'] as int? ?? 1,
        options: options,
        sources: sources,
        answer: t['answer'] as String,
        correctAnswers: correctAnswers,
        moduleId: 'clinical',
        presentationKind: 'single_choice',
        population: 'Clínica',
        sourceMetadata: {
          ...Map<String, dynamic>.from(t['sourceMetadata'] as Map),
          'clinicalPath': clinicalPath,
          'clinicalTheme': t['clinicalTheme'],
        },
        skillId: t['skillId'] as String? ?? 'clinical_question',
        variantFingerprint:
            t['variantFingerprint'] as String? ?? t['id'] as String,
      );
    }
    if (t['kind'] == 'reference') {
      final factory = referenceTaskFactory;
      if (factory == null) {
        throw StateError('No hay catálogo de referencias disponible.');
      }
      return factory.instantiateTemplate(t, levelOverride: levelOverride);
    }
    final a = analyte(t['analyte']);
    if (t['kind'] == 'clinical_pattern') {
      final options = List<String>.from(t['options'] as List)..shuffle(random);
      final effectiveLevel = levelOverride ?? (t['level'] as int? ?? 4);
      final isIntegration = effectiveLevel >= 6;
      final isReport = effectiveLevel >= 5;
      return Question(
        id: newId(),
        templateId: t['id'],
        conceptId: 'pattern:${t['category']}',
        topic: t['topic'] ?? 'hemograma',
        version: '$version/${t['version']}',
        title: isIntegration
            ? 'Integra el contexto'
            : isReport
            ? 'Lee el informe'
            : '¿Qué patrón es compatible?',
        prompt: t['prompt'],
        context:
            t['contextText'] as String? ??
            (isReport
                ? 'Informe sintético · identifica la relación principal'
                : 'Contexto mínimo · interpreta el conjunto de resultados'),
        reference: isReport
            ? isIntegration
                  ? 'Microcontexto · relaciona datos y contexto'
                  : 'Informe sintético · relaciona los resultados del panel'
            : 'Usa flechas: ↑ aumentado · ↓ disminuido · ↔ conservado',
        explanation: '${t['answer']}.',
        level: effectiveLevel,
        options: options,
        sources: (data['sources'] as List)
            .where((s) => (t['sourceIds'] as List).contains(s['id']))
            .map((s) => '${s['title']}\n${s['url']}')
            .toList(),
        answer: t['answer'],
        presentationKind: 'pattern',
        population: 'Adulto',
        patternCategory: t['category'],
        skillId: isIntegration
            ? 'integration'
            : isReport
            ? 'report_reading'
            : 'relation',
        variantFingerprint: '${t['id']}|${t['prompt']}|${t['answer']}',
      );
    }
    final effectiveLevel = levelOverride ?? (t['level'] as int? ?? 4);
    String band = t['band'] ?? 'high';
    if (t['kind'] == 'identify' || t['kind'] == 'multiple') {
      band = const ['high', 'normal', 'low'][random.nextInt(3)];
    }
    if (band == 'abnormal') band = random.nextBool() ? 'low' : 'high';
    final female =
        (a['female'] as Map<String, dynamic>?) != null &&
        random.nextBool() &&
        (a['id'] == 'hb' || a['id'] == 'hct');
    final bounds = female ? a['female'] as Map<String, dynamic> : a;
    String ref(Map<String, dynamic> x, [String? label]) =>
        '${x['symbol']}: ${number(x['min'])}–${number(x['max'])} ${x['unit']} · ${label ?? x['context']}';
    var reference = ref(bounds, female ? 'Mujer adulta no embarazada' : null);
    final values = (a[band] as List?) ?? const [];
    num value;
    if (female) {
      final min = (bounds['min'] as num).toDouble();
      final upperBound = (bounds['max'] as num).toDouble();
      value = switch (band) {
        'low' => min - max(1, (upperBound - min) * .25),
        'high' => upperBound + max(1, (upperBound - min) * .25),
        _ => min + random.nextDouble() * (upperBound - min),
      };
      value = (value * 10).round() / 10;
    } else {
      value = values.isEmpty
          ? (a['min'] as num)
          : values[random.nextInt(values.length)];
    }
    final sexLabel = female ? 'Mujer' : 'Hombre';
    final sexSpecific = a['id'] == 'hb' || a['id'] == 'hct';
    var prompt = sexSpecific
        ? '${a['symbol']} $sexLabel ${number(value)} ${a['unit']}'
        : '${a['symbol']} ${number(value)} ${a['unit']}';
    var title = '¿Cómo interpretas este resultado?';
    var context = female
        ? 'Mujer adulta no embarazada · muestra sanguínea'
        : a['context'] as String;
    late String answer;
    late List<String> options;
    var explanation = '';
    switch (t['kind']) {
      case 'recognition':
        if (effectiveLevel == LearningLevels.normalRangeRecall) {
          title = 'Recuerda el intervalo normal';
          prompt = sexSpecific
              ? '${a['symbol']} $sexLabel (${a['unit']})'
              : '${a['name']} (${a['unit']})';
          answer = '${number(bounds['min'])}|${number(bounds['max'])}';
          explanation = 'Intervalo normal recuperado.';
          options = const [];
        } else {
          title = '¿Está dentro del intervalo?';
          title = '¿Cómo clasificas este resultado?';
          answer = switch (band) {
            'low' => a['lowLabel'],
            'normal' => 'Dentro del intervalo',
            _ => a['highLabel'],
          };
          options = [a['highLabel'], 'Dentro del intervalo', a['lowLabel']];
        }
      case 'identify':
        answer = switch (band) {
          'low' => a['lowLabel'],
          'normal' => 'Dentro del intervalo',
          _ => a['highLabel'],
        };
        options = [a['highLabel'], 'Dentro del intervalo', a['lowLabel']];
      case 'multiple':
        final lower = (bounds['min'] as num).toDouble();
        final upper = (bounds['max'] as num).toDouble();
        final span = upper - lower;
        value = switch (random.nextInt(6)) {
          0 => upper + span * .08,
          1 => upper,
          2 => upper - span * .08,
          3 => lower + span * .08,
          4 => lower,
          _ => lower - span * .08,
        };
        value = (value * 10).round() / 10;
        prompt = '${a['symbol']} ${number(value)} ${a['unit']}';
        title = '¿Cómo clasificarías este valor?';
        answer = value < lower
            ? a['lowLabel']
            : value > upper
            ? a['highLabel']
            : 'Dentro del intervalo';
        options = [a['highLabel'], 'Dentro del intervalo', a['lowLabel']];
        explanation =
            'Valor próximo a un límite: aplica el intervalo de referencia.';
      case 'pattern':
        final b = analyte(t['second']);
        final otherBand = band == 'low' ? 'high' : 'low';
        final others = b[otherBand] as List;
        final other = others[random.nextInt(others.length)];
        prompt = '$prompt\n${b['symbol']} ${number(other)} ${b['unit']}';
        reference = '$reference\n${ref(b)}';
        if (b['context'] != context) context = '$context · ${b['context']}';
        title = 'Identifica el patrón de resultados';
        String pair(bool lowA, bool lowB) =>
            '${a[lowA ? 'lowLabel' : 'highLabel']} + ${b[lowB ? 'lowLabel' : 'highLabel']}';
        options = [
          pair(true, true),
          pair(true, false),
          pair(false, true),
          pair(false, false),
        ];
        answer = pair(band == 'low', otherBand == 'low');
      default:
        throw FormatException('Tipo desconocido: ${t['kind']}');
    }
    // Do not shuffle empty choices on N3's typed-recall form. Recognition
    // choices at N0/N1 also keep their established left-to-right order.
    if (options.length > 1 &&
        t['kind'] != 'identify' &&
        t['kind'] != 'multiple' &&
        !(t['kind'] == 'recognition' &&
            (levelOverride ?? t['level']) <= LearningLevels.interpretation)) {
      options.shuffle(random);
    }
    return Question(
      id: newId(),
      templateId: t['id'],
      conceptId: 'lab:${a['id']}',
      topic: a['topic'],
      version: '$version/${t['version']}',
      title: title,
      prompt: prompt,
      context: context,
      reference: reference,
      explanation: explanation.isEmpty ? '$answer.' : '$answer. $explanation',
      level: effectiveLevel,
      options: options,
      sources: (data['sources'] as List)
          .where((s) => (t['sourceIds'] as List).contains(s['id']))
          .map((s) => '${s['title']}\n${s['url']}')
          .toList(),
      answer: answer,
      presentationKind: t['kind'] == 'pattern'
          ? 'pattern'
          : (t['kind'] == 'recognition' &&
                effectiveLevel == LearningLevels.normalRangeRecall)
          ? 'range'
          : 'number',
      population: female
          ? 'Mujer adulta no embarazada'
          : (a['context'] as String),
      patternCategory: t['category'],
      skillId: t['kind'] == 'multiple'
          ? 'boundary_discrimination'
          : t['kind'] == 'recognition' &&
                effectiveLevel == LearningLevels.normalRangeRecall
          ? 'normal_range_recall'
          : t['kind'] == 'recognition'
          ? 'classification'
          : t['kind'] == 'pattern'
          ? 'relation'
          : 'classification',
      variantFingerprint: effectiveLevel == LearningLevels.normalRangeRecall
          ? '${t['id']}|${a['id']}|recall|$context|$answer'
          : '${t['id']}|${a['id']}|${number(value)}|$context|$answer',
      boundaryDistance: (() {
        final lower = (bounds['min'] as num).toDouble();
        final upper = (bounds['max'] as num).toDouble();
        final width = upper - lower;
        if (width <= 0) return null;
        return min((value - lower).abs(), (value - upper).abs()) / width;
      })(),
    );
  }

  List<String> normalReferenceLines({String? topic, Set<String>? topics}) {
    final result = <String>[];
    for (final a in (data['analytes'] as List).cast<Map<String, dynamic>>()) {
      if (topic != null && a['topic'] != topic) continue;
      if (topics != null && !topics.contains(a['topic'])) continue;
      final symbol = a['symbol'];
      result.add(
        '$symbol: ${number(a['min'])}–${number(a['max'])} ${a['unit']} · ${a['context']}',
      );
      final female = a['female'] as Map<String, dynamic>?;
      if (female != null) {
        result.add(
          '$symbol: ${number(female['min'])}–${number(female['max'])} ${a['unit']} · Mujer adulta no embarazada',
        );
      }
    }
    final factory = referenceTaskFactory;
    if (factory != null) {
      for (final record in factory.eligible(
        kind: ReferenceTaskKind.familiarization,
      )) {
        final category = factory.categoryFor(record);
        if (topic != null && category != topic) continue;
        if (topics != null && !topics.contains(category)) continue;
        result.add(factory.referenceLine(record));
      }
    }
    return result;
  }

  List<String> normalRecallReferenceLines({
    String? topic,
    Set<String>? topics,
  }) {
    final result = <String>[];
    for (final a in (data['analytes'] as List).cast<Map<String, dynamic>>()) {
      if (topic != null && a['topic'] != topic) continue;
      if (topics != null && !topics.contains(a['topic'])) continue;
      final symbol = a['symbol'];
      result.add('$symbol · ${a['unit']} · ${a['context']}');
      if (a['female'] is Map<String, dynamic>) {
        result.add('$symbol · ${a['unit']} · Mujer adulta no embarazada');
      }
    }
    final factory = referenceTaskFactory;
    if (factory != null) {
      for (final record in factory.eligible(
        kind: ReferenceTaskKind.rangeRecall,
      )) {
        final category = factory.categoryFor(record);
        if (topic != null && category != topic) continue;
        if (topics != null && !topics.contains(category)) continue;
        result.add(factory.referenceLine(record, hideLimits: true));
      }
    }
    return result;
  }
}
