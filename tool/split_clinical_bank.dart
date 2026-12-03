import 'dart:convert';
import 'dart:io';

const areaOrder = <String>[
  'medicina_interna',
  'pediatria',
  'ginecologia_obstetricia',
  'especialidades',
  'cirugia',
];

const areaNames = <String, String>{
  'medicina_interna': 'Medicina Interna',
  'pediatria': 'Pediatría',
  'ginecologia_obstetricia': 'Ginecología y Obstetricia',
  'especialidades': 'Especialidades',
  'cirugia': 'Cirugía',
};

const specialtyFolders = <String>{
  'dermatologia',
  'geriatria',
  'neurologia',
  'oftalmologia',
  'otorrinolaringologia',
  'psiquiatria',
  'salud_publica',
  'traumatologia',
};

String areaForFolder(String id) {
  if (id == 'pediatria') return 'pediatria';
  if (id == 'ginecologia' || id == 'obstetricia') {
    return 'ginecologia_obstetricia';
  }
  if (id == 'cirugia') return 'cirugia';
  if (specialtyFolders.contains(id)) return 'especialidades';
  return 'medicina_interna';
}

Future<void> main(List<String> args) async {
  final root = Directory.current;
  final sourceFile = File('${root.path}/assets/content/clinical.json');
  final source =
      jsonDecode(await sourceFile.readAsString()) as Map<String, dynamic>;
  final folders = List<Map<String, dynamic>>.from(source['folders'] as List);
  final themes = List<Map<String, dynamic>>.from(source['themes'] as List);
  final folderByTheme = <String, String>{};
  for (final folder in folders) {
    for (final themeId in List<String>.from(folder['themeIds'] as List)) {
      folderByTheme[themeId] = folder['id'] as String;
    }
    for (final subfolder in List<Map<String, dynamic>>.from(
      folder['subfolders'] ?? const [],
    )) {
      for (final themeId in List<String>.from(subfolder['themeIds'] as List)) {
        folderByTheme[themeId] = folder['id'] as String;
      }
    }
  }

  final allTemplates = List<Map<String, dynamic>>.from(
    source['templates'] as List,
  );
  final chunks = <String, Map<String, Map<String, dynamic>>>{
    for (final id in areaOrder) id: <String, Map<String, dynamic>>{},
  };
  final areaIds = <String, Set<String>>{
    for (final id in areaOrder) id: <String>{},
  };
  final eligibleIds = <String>{};

  for (final template in allTemplates) {
    final id = template['id'] as String;
    final taggedThemes = <String>{
      if (template['clinicalTheme'] is String)
        template['clinicalTheme'] as String,
      ...List<String>.from(template['clinicalThemes'] ?? const []),
    };
    final areas = <String>{};
    for (final themeId in taggedThemes) {
      final folderId = folderByTheme[themeId];
      areas.add(areaForFolder(folderId ?? 'medicina_interna'));
    }
    if (areas.isEmpty) {
      areas.add(
        areaForFolder(template['topic'] as String? ?? 'medicina_interna'),
      );
    }

    for (final area in areas) {
      chunks[area]![id] = template;
      if (template['status'] == 'personal_use') areaIds[area]!.add(id);
    }
    if (template['status'] == 'personal_use') eligibleIds.add(id);
  }

  final outputDir = Directory('${root.path}/assets/content/clinical_chunks');
  await outputDir.create(recursive: true);
  for (final entity in outputDir.listSync()) {
    if (entity is File &&
        entity.path.toLowerCase().endsWith('.json') &&
        !areaOrder.any((id) => entity.uri.pathSegments.last == '$id.json')) {
      await entity.delete();
    }
  }
  for (final area in areaOrder) {
    final chunk = <String, dynamic>{
      'version': source['version'],
      'categoryId': area,
      'templates': chunks[area]!.values.toList(),
    };
    await File('${outputDir.path}/$area.json').writeAsString(jsonEncode(chunk));
  }

  final index = <String, dynamic>{
    'version': source['version'],
    'hierarchy': source['hierarchy'],
    'folders': folders,
    'themes': themes,
    'eligibleQuestionIds': eligibleIds.toList()..sort(),
    'questionCodes': {
      for (final template in allTemplates)
        if (template['sourceMetadata']?['shortCode'] case final String code)
          template['id']: code,
    },
    'areas': [
      for (final id in areaOrder)
        {
          'id': id,
          'name': areaNames[id],
          'folderIds': folders
              .where((folder) => areaForFolder(folder['id'] as String) == id)
              .map((folder) => folder['id'])
              .toList(),
          'questionCount': areaIds[id]!.length,
          'asset': 'assets/content/clinical_chunks/$id.json',
        },
    ],
  };
  await File(
    '${root.path}/assets/content/clinical_index.json',
  ).writeAsString(jsonEncode(index));

  final uniqueChunkIds = chunks.values.expand((items) => items.keys).toSet();
  if (uniqueChunkIds.length != allTemplates.length) {
    throw StateError(
      'Los fragmentos contienen ${uniqueChunkIds.length} de ${allTemplates.length} IDs fuente.',
    );
  }
  stdout.writeln(
    'Índice: ${File('${root.path}/assets/content/clinical_index.json').lengthSync()} bytes.',
  );
  for (final id in areaOrder) {
    stdout.writeln(
      '$id: ${areaIds[id]!.length} evaluables · ${chunks[id]!.length} plantillas · '
      '${File('${outputDir.path}/$id.json').lengthSync()} bytes.',
    );
  }
  stdout.writeln('Preguntas únicas verificadas: ${uniqueChunkIds.length}.');
}
