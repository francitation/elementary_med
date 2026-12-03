/// Stable meanings for the visible practice levels.
class LearningLevels {
  static const familiarization = 0;
  static const interpretation = 1;
  static const boundaryDiscrimination = 2;
  static const normalRangeRecall = 3;
  static const relationships = 4;
  static const reportReading = 5;
  static const integration = 6;

  static int forSkill(String skillId) => switch (skillId) {
    'familiarization' => familiarization,
    'classification' || 'criticality' => interpretation,
    'boundary_discrimination' ||
    'context_interpretation' => boundaryDiscrimination,
    'normal_range_recall' => normalRangeRecall,
    'relation' => relationships,
    'report_reading' => reportReading,
    'integration' => integration,
    _ => throw ArgumentError.value(skillId, 'skillId', 'Unknown skill'),
  };

  /// Converts a persisted level from the order used before the 2026 reorder.
  static int fromPreviousOrder(int level) => switch (level) {
    1 => normalRangeRecall,
    2 => interpretation,
    3 => boundaryDiscrimination,
    _ => level,
  };
}
