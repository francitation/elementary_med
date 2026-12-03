# Edición y aprobación del contenido

## Catálogo Pagana (uso personal)

La ampliación trazable se encuentra en `assets/content/laboratory_pagana.json`.
Su estado global es `personal_use`: las referencias verificadas en Pagana se
pueden practicar en la instalación local, sin presentarlas como una aprobación
editorial para distribución general. Los registros `pending_source` y los
analitos sin una referencia verificada siguen fuera de las sesiones. El
catálogo conserva por separado referencia normal, deseabilidad, riesgo,
objetivo terapéutico y criticidad, además de muestra, población, unidad,
operador y cita de fuente.

La prioridad de automatización clínica (Básico, Intermedio, Avanzado) es una
clasificación acumulativa del contenido, independiente de N0–N6 y del motor
adaptativo. Los filtros de sesión y progreso respetan el alcance seleccionado.

El inventario y los pendientes están en `docs/PAGANA_INVENTARIO.md`. El banco
de uso personal habilita referencias verificadas y citadas; lo no resuelto
permanece `pending_source` y no genera preguntas.

El banco base está en `assets/content/laboratory.json`; el catálogo ampliado
está en `assets/content/laboratory_pagana.json`. Las clasificaciones
cuantitativas mantienen el orden vertical fijo elevado, normal y disminuido;
los resultados cualitativos tienen opciones propias. Las alternativas de
patrones siguen siendo específicas para cada tarea.

El banco numérico de Laboratorio fue aprobado por el propietario del proyecto el 21 de septiembre de 2026 y está versionado como `2026.09.21-approved.1`. Los intervalos se contrastaron con ABIM, enero de 2026: https://www.abim.org/media/e2wdwdqu/laboratory-reference-ranges.pdf. Son los intervalos explícitos del ejercicio, no objetivos terapéuticos ni intervalos universales. La aprobación editorial no convierte estos cortes pedagógicos en umbrales terapéuticos.

N0 familiariza con apoyo; N1 clasifica; N2 discrimina frente a límites; N3
recupera el intervalo; N4 relaciona; N5 lee informes; y N6 integra contextos.
Los datos cualitativos practican recuperación mediante opciones adecuadas, no
un formulario numérico artificial.

## Revisar

1. Abrir `docs/BANCO_REVISION.md`, generado con `dart run tool/export_review.dart`.
2. Revisar también en el JSON **todas** las variantes `low`, `normal`, `high`, unidades, población, terminología y límites inclusivos. El documento muestra solo un ejemplo por plantilla.
3. Corregir analitos compartidos antes de aprobar sus plantillas dependientes. Si cambian criterios o respuestas, aumentar la versión del banco y de las plantillas afectadas; conservar IDs estables solo si el concepto no cambió.
4. Registrar `status: approved`, `reviewer` con nombre real y `reviewedAt` en fecha ISO únicamente después de la revisión humana. No llenar esos campos automáticamente.
5. Ejecutar `flutter test test/core_test.dart` y regenerar el documento.

En esta instalación de uso personal, un registro con `verification_status:
verified_source` y `editorial_status: personal_use` puede generar tareas. Esto
permite estudiar mientras continúa la revisión manual; no cambia los valores
ni los convierte en recomendaciones clínicas universales.

El programa rechaza intervalos incoherentes, variantes fuera de banda y plantillas aprobadas sin revisor o fecha. Una compilación normal solo selecciona contenido aprobado. La compilación con `--dart-define=PREVIEW_CONTENT=true` incluye borradores y muestra un aviso visible, pero comparte la base SQLite estable: la bandera modifica la elegibilidad del contenido, nunca el lugar donde se guarda el progreso. Si una instalación antigua solo tiene `medicina_preview.sqlite`, el arranque la recupera como base estable cuando todavía no existe el destino; si ambas existen, no las fusiona ni sobrescribe silenciosamente.

## Agregar contenido

Cada analito tiene ID, nombre, símbolo, tema, unidad, intervalo, contexto, variantes y etiquetas. Cada plantilla tiene ID, analito, tipo, nivel, fuentes, versión y estado editorial. Los tipos implementados son `recognition`, `identify`, `multiple` y `pattern`. Las plantillas `multiple` miden cocientes del límite superior, sin calificarlos como enfermedad leve/moderada/grave. Los patrones describen combinaciones de resultados, sin inferir etiología.

Para añadir módulos se reutilizan `Question`, `Attempt`, `StudySession`, el selector y el repositorio. El cargador actual implementa el banco de Laboratorio; otro módulo debe proporcionar un cargador de preguntas compatible y registrarse en el catálogo. Imágenes y respuestas numéricas requieren ampliar explícitamente el contrato de pregunta y su presentación, además de sus pruebas.

## Cobertura actual de niveles superiores

La cobertura sintética vigente para el Plan 20.09 (incluidos los escenarios
contextuales nuevos de β-hCG) es:

- N4 — Relacionar resultados: 37 plantillas.
- N5 — Leer un informe: 9 plantillas.
- N6 — Integrar en microcontexto: 9 plantillas.

Los informes y microcontextos son breves, usan resultados sintéticos y piden
reconocer una relación compatible; no pretenden establecer diagnósticos ni
reemplazar casos clínicos completos.

La primera versión usa selección única y unidades convencionales. Gasometría, EKG, fórmulas, scores, microbiología, antibióticos y dosis urgentes figuran como próximos capítulos, sin botones que prometan contenido todavía inexistente.
