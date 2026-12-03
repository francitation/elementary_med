# Integración en App Medicine

Punto de partida inspeccionado el 12 de octubre de 2026. Localizar la raíz del proyecto a partir del espacio de trabajo; en el entorno original es `C:/Proyectos/App Medicine`.

## Dónde mirar

- `lib/ui/home_experience.dart`: `ExploreLibraryScreen`, `_LaboratoryReferenceBrowser` y `_PharmacologyReferenceBrowser`. Explorar tiene pestañas Laboratorio y Fármacos con búsqueda.
- `assets/content/laboratory.json`: banco base, con `analytes` y plantillas de práctica.
- `assets/content/laboratory_pagana.json`: catálogo ampliado con analitos, referencias, unidades, población, muestra, tipo de criterio y trazabilidad editorial.
- `assets/content/pharmacology.json`: contiene preguntas y `drugData`. El navegador actual muestra `name`, `indications`, `dosing`, `considerations` y `source` de `drugData`.
- `lib/domain/bank.dart`, `lib/domain/reference_catalog.dart` y `lib/domain/reference_tasks.dart`: lectura de bancos, interpretación del catálogo y tareas derivadas.
- `docs/CONTENIDO.md`: reglas vigentes de contenido y aprobación. Preferir el código y esta documentación específica frente a resúmenes antiguos del README.
- `docs/sources/private/README.md`: procedencia y manejo de fuentes privadas. Conservar citas por edición y página sin incluir la obra completa en los recursos de la app.

## Diferencia entre el estado actual y una ficha completa

El navegador de laboratorio agrupa líneas de referencias por tema; no ofrece todavía todos los apartados de la plantilla editorial por analito. El de fármacos presenta tarjetas desplegables con campos resumidos. Guardar texto adicional en un JSON no basta para hacerlo visible.

Cuando se solicite integrar fichas completas, elegir la ampliación mínima compatible después de inspeccionar el código. Puede convenir un recurso editorial separado, vinculado a identificadores existentes, para no mezclar la explicación con los criterios de evaluación. Eso es una opción de implementación, no un esquema ya disponible.

Mantener la navegación, la búsqueda y la lectura sin conexión. Incluir las secciones nuevas en el renderizado y, si corresponde, en la búsqueda. No introducir descargas en ejecución para leer las fichas. Preservar el progreso y los identificadores de conceptos existentes.

## Estados y verificación

Los registros del catálogo con `personal_use` no equivalen a contenido aprobado para distribución. No promover automáticamente `pending_source` ni escribir revisor o aprobación humana ficticios. Aplicar las reglas vigentes de `docs/CONTENIDO.md` al cambiar contenido evaluable, incluidas las versiones cuando correspondan.

Para cambios solo editoriales, comprobar integridad de archivos, citas y correspondencia con el examen/fármaco. Si cambia el cargador, esquema o interfaz, ejecutar las pruebas pertinentes existentes, por ejemplo `test/reference_catalog_test.dart`, `test/reference_tasks_test.dart`, `test/pharmacology_test.dart` o `test/ui_test.dart`; seleccionar según lo modificado. Si se amplía la interfaz, verificar además una ficha real de cada tipo afectado, búsqueda, texto ampliado y ausencia de desbordamientos. No afirmar que esas pruebas verifican exactitud médica.
