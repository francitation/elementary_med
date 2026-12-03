/// Clinical automation priority is independent of learning level and adaptive
/// difficulty. Larger values include all lower-priority content.
enum ClinicalPriority {
  basic(0, 'Básico'),
  intermediate(1, 'Intermedio'),
  advanced(2, 'Avanzado');

  const ClinicalPriority(this.value, this.label);
  final int value;
  final String label;

  static ClinicalPriority fromValue(int? value) => switch (value) {
    1 => ClinicalPriority.intermediate,
    2 => ClinicalPriority.advanced,
    _ => ClinicalPriority.basic,
  };

  static String scopeLabel(int? value) => switch (value) {
    1 => 'Básico + Intermedio',
    2 => 'Básico + Intermedio + Avanzado',
    0 => 'Básico',
    _ => 'Todo Laboratorio',
  };
}

/// Stable mapping for both historical bank IDs and reference-catalog IDs.
/// Keep this explicit: priority must never be guessed from prompt wording.
class ClinicalPriorities {
  static const _basic = <String>{
    'na',
    'k',
    'cl',
    'ca',
    'mg',
    'glu',
    'cr',
    'bun',
    'hb',
    'hct',
    'wbc',
    'plt',
    'neutrophils',
    'differential_neutrophils',
    'coagulation_inr',
    'coagulation_aptt',
    'alt',
    'ast',
    'bili',
    'gas_ph',
    'gas_pco2',
    'gas_pao2',
    'gas_hco3',
    'gas_oxygen_saturation',
    'hepatic_bilirubin_total',
    'hepatic_bilirubin_direct',
    'hepatic_bilirubin_indirect',
    'cardiac_troponin_i_hs',
    'inflammation_crp',
    'cardiac_bnp',
    'cardiac_nt_probnp',
    'pancreatic_lipase',
    'reproductive_beta_hcg',
    'metabolic_bhb',
    'metabolic_serum_ketones',
    'urine_protein',
    'urine_glucose',
    'urine_ketones',
    'urine_nitrites',
    'urine_rbc',
    'urine_wbc',
    'critical_blood_culture',
  };

  static const _intermediate = <String>{
    'p',
    'phosphate',
    'renal_phosphate',
    'mcv',
    'differential_lymphocytes',
    'differential_monocytes',
    'differential_eosinophils',
    'differential_basophils',
    'renal_uric_acid',
    'renal_creatinine_clearance',
    'coagulation_ptt',
    'coagulation_fibrinogen',
    'gas_anion_gap',
    'gas_base_excess',
    'metabolic_lactate',
    'lipid_total_cholesterol',
    'lipid_hdl',
    'lipid_ldl',
    'lipid_vldl',
    'lipid_triglycerides',
    'alp',
    'hepatic_alkaline_phosphatase',
    'alb',
    'prot',
    'hepatic_ldh',
    'urine_leukocyte_esterase',
    'urine_appearance',
    'urine_color',
    'urine_odor',
    'urine_ph',
    'urine_specific_gravity',
    'urine_bilirubin',
    'urine_urobilinogen',
    'urine_crystals',
    'urine_casts',
    'urine_rbc_casts',
    'urine_epithelial_cells',
    'tumor_psa_total',
    'pancreatic_amylase',
    'hematology_vitamin_b12',
    'hematology_retic_percent',
    'hematology_retic_absolute',
    'critical_direct_coombs',
  };

  static const _advanced = <String>{
    'hematology_haptoglobin',
    'endocrine_prolactin',
    'metabolic_homocysteine',
    'metabolic_mma',
    'tumor_afp',
    'tumor_ca_19_9',
    'critical_digoxin',
  };

  static const _patterns = <String, ClinicalPriority>{
    'hcg_pul_n2': ClinicalPriority.basic,
    'hcg_sac_embryo_n4': ClinicalPriority.basic,
    'hcg_report_unknown_location_n5': ClinicalPriority.basic,
    'hcg_molar_microcontext_n6': ClinicalPriority.basic,
    'pat_hyponatremia_hypotonic': ClinicalPriority.basic,
    'pat_hyponatremia_hypertonic': ClinicalPriority.basic,
    'pat_hyponatremia_isotonic': ClinicalPriority.basic,
    'pat_hyponatremia_urine': ClinicalPriority.basic,
    'pat_microcytic': ClinicalPriority.intermediate,
    'pat_normocytic': ClinicalPriority.intermediate,
    'pat_macrocytic': ClinicalPriority.intermediate,
    'pat_hemolytic': ClinicalPriority.advanced,
    'pat_iron_deficiency': ClinicalPriority.intermediate,
    'pat_megaloblastic': ClinicalPriority.intermediate,
    'pat_acute_bleeding': ClinicalPriority.intermediate,
    'pat_polycythemia_vera': ClinicalPriority.advanced,
    'PTI': ClinicalPriority.basic,
    'pat_dic': ClinicalPriority.intermediate,
    'pat_vitamin_k': ClinicalPriority.intermediate,
    'pat_warfarin': ClinicalPriority.basic,
    'pat_hepatocellular': ClinicalPriority.basic,
    'pat_cholestatic': ClinicalPriority.intermediate,
    'pat_mixed': ClinicalPriority.intermediate,
    'pat_liver_failure': ClinicalPriority.intermediate,
    'pat_alcohol': ClinicalPriority.basic,
    'pat_direct_bilirubin': ClinicalPriority.basic,
    'pat_indirect_bilirubin': ClinicalPriority.basic,
    'pat_nephrotic': ClinicalPriority.intermediate,
    'report_hemograma_anemia': ClinicalPriority.intermediate,
    'report_hepatic_cholestasis': ClinicalPriority.intermediate,
    'report_renal_nephrotic': ClinicalPriority.intermediate,
    'report_coagulation_combined': ClinicalPriority.intermediate,
    'report_gas_metabolic_acidosis': ClinicalPriority.intermediate,
    'report_urinalysis_nephritic': ClinicalPriority.basic,
    'report_lipid_multiple': ClinicalPriority.intermediate,
    'report_differential_neutrophilia': ClinicalPriority.intermediate,
    'micro_renal_hyperkalemia': ClinicalPriority.basic,
    'micro_hepatic_jaundice': ClinicalPriority.basic,
    'micro_acid_base': ClinicalPriority.intermediate,
    'micro_hypotonic_hyponatremia': ClinicalPriority.basic,
    'micro_respiratory_acidosis': ClinicalPriority.basic,
    'micro_iron_deficiency': ClinicalPriority.intermediate,
    'micro_coagulation_vitamin_k': ClinicalPriority.intermediate,
    'micro_nephrotic_pattern': ClinicalPriority.intermediate,
  };

  static ClinicalPriority forAnalyte(String id) {
    if (_advanced.contains(id)) return ClinicalPriority.advanced;
    if (_intermediate.contains(id)) return ClinicalPriority.intermediate;
    if (_basic.contains(id)) return ClinicalPriority.basic;
    return ClinicalPriority.advanced;
  }

  static ClinicalPriority forTemplate(
    Map<String, dynamic> template, {
    String? referenceAnalyteId,
  }) {
    if (template['kind'] == 'clinical_pattern') {
      return _patterns[template['id']] ?? ClinicalPriority.advanced;
    }
    final analyteId = referenceAnalyteId ?? template['analyte'] as String?;
    if (analyteId != null) return forAnalyte(analyteId);
    return ClinicalPriority.advanced;
  }

  static ClinicalPriority forCriticalRecord(String analyteId) =>
      switch (analyteId) {
        'critical_digoxin' => ClinicalPriority.advanced,
        'critical_direct_coombs' ||
        'critical_lactate' ||
        'critical_ptt' => ClinicalPriority.intermediate,
        'critical_bicarbonate' ||
        'critical_total_bilirubin' ||
        'critical_calcium' ||
        'critical_blood_culture' ||
        'critical_glucose' ||
        'critical_poc_glucose' ||
        'critical_hematocrit' ||
        'critical_hemoglobin' ||
        'critical_magnesium' ||
        'critical_pco2' ||
        'critical_ph' ||
        'critical_po2' ||
        'critical_potassium' ||
        'critical_leukocytes' ||
        'critical_platelets' ||
        'critical_sodium' ||
        'critical_pt_inr' => ClinicalPriority.basic,
        _ => ClinicalPriority.advanced,
      };
}
