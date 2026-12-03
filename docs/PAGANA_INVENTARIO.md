# Inventario trazable de Pagana — ampliación de Laboratorio

Estado: **uso personal local; no preparado para distribución general**  
Catálogo: `assets/content/laboratory_pagana.json`  
Versión: `2026.10.04-pagana-lactate-acid-base.1`

La actualización contiene **75 analitos**, **103 referencias estructuradas**,
**95 verificadas para uso personal**, **8 pendientes** y **21 criterios
críticos**. Las pendientes no generan preguntas. Se
incorporaron marcadores cardiacos, enzimas pancreáticas, embarazo, inflamación,
reticulocitos y marcadores tumorales. Los registros nuevos usan catálogos
oficiales de laboratorios cuando Pagana no aporta la referencia del ensayo;
cada prueba conserva su muestra, método y cita. Los rangos anteriores no se
modificaron.

## Prioridad de automatización clínica

La app ofrece tres alcances acumulativos, independientes de N0–N6 y del motor
adaptativo: Básico; Básico + Intermedio; y Básico + Intermedio + Avanzado. La
clasificación versionada está en `lib/domain/clinical_priority.dart` y cada
sesión guarda el alcance utilizado. Se aplican las decisiones acordadas:
esterasa leucocitaria y brecha aniónica con potasio en Intermedio;
haptoglobina y prolactina en Avanzado; bilirrubina directa e indirecta en
Básico. Lactato queda en Intermedio, dentro de Gasometría y ácido-base, con el
corte educativo `<2 mmol/L` y el criterio crítico `>4 mmol/L` solicitado para
esta app. El límite crítico puede variar por laboratorio; debe prevalecer el
protocolo local. Mayo informa 0,5–2,0 mmol/L como intervalo de referencia y
señala `>2,0 mmol/L` como límite clínico de acción.

Las clasificaciones cuantitativas muestran elevado, normal y disminuido en
orden vertical fijo, omitiendo direcciones sin límite de referencia. Los
resultados cualitativos tienen opciones propias. Homocisteína, cuya referencia
depende de edad/sexo, y cetonas séricas cualitativas, cuyo método está por
confirmar, permanecen pendientes y no generan preguntas.

Para generar una tabla revisable por bloque se puede ejecutar
`dart run tool/export_pagana_review.dart`; el resultado se guarda como
`docs/PAGANA_REVISION.md`.

## Fuente

Pagana KD, Pagana TJ. *Laboratorio clínico: indicaciones e interpretación de
resultados*. 1.ª edición en español de la 5.ª edición en inglés. El Manual
Moderno, 2015. El PDF de trabajo se conserva fuera del APK. Su SHA-256 es:

`09F36C58E81C297D49C94ACE1CA18DAFCCA501006540CDF652881B048AEF857E`

`source_pdf_page` identifica la página física del PDF; `source_page` conserva
la página impresa o el intervalo cuando pudo verificarse. No se supone que
ambas paginaciones sean idénticas.

## Bloques y estado de extracción

| Bloque | Incluido en el catálogo | Estado | Páginas revisadas |
|---|---|---|---|
| Perfil lipídico | colesterol total, HDL-C, LDL-C, VLDL, triglicéridos, no-HDL | Triglicéridos verificados por sexo; no-HDL pendiente de localizar con contexto | 257–266 |
| Coagulación | TP, INR, TTPa, TTP, fibrinógeno | TTPa, TTP y fibrinógeno verificados; TP pendiente de tabla dependiente del método | 116, 120 |
| Gasometría y ácido-base | pH, PCO₂, PO₂, HCO₃⁻, saturación, exceso de base, brecha aniónica, lactato | Referencias arteriales/venosas separadas; lactato usa referencia adulta en plasma y prioridad Intermedio | 572, 576–577 |
| Función renal y electrolitos | BUN, ácido úrico, creatinina sérica, depuración de creatinina, fosfato | BUN, ácido úrico, creatinina adulta, CrCl y fosfato adulto verificados; Na/K/Cl conservan banco previo | 162–174, 194 |
| Perfil hepático | bilirrubina total/directa/indirecta, GGT, LDH | Bilirrubinas y LDH verificadas; GGT pendiente de localizar con contexto por sexo | 198, 233 |
| Leucograma diferencial | neutrófilos, linfocitos, monocitos, eosinófilos y basófilos, en porcentaje y absoluto | Verificado para adulto/niño mayor de 2 años | 80 |
| Orina y sedimento | glucosa, apariencia, color, olor, pH, proteína, densidad, esterasa leucocitaria, nitritos, cetonas, bilirrubina, urobilinógeno, cristales, cilindros, eritrocitos, leucocitos y células epiteliales | 25 referencias verificadas y habilitadas para uso personal; sangre/hemoglobina, bacterias y levaduras permanecen pendientes | 400–409 |

En el uroanálisis se conservan por separado la glucosa de muestra fresca y la
recolección de 24 horas, además de los resultados cualitativos y los recuentos
microscópicos. La referencia de células epiteliales es cualitativa: “ocasionales”
no es inusual; cantidades grandes se describen como anormales (p. 408), sin
asignar un recuento o campo que la fuente no proporciona.

Hay cinco referencias verificadas con criterio normal unilateral: colesterol
total `< 200 mg/dL`, HDL-C `> 45 mg/dL` en hombre, HDL-C `> 55 mg/dL` en mujer,
LDL-C `< 130 mg/dL` y proteína urinaria de 24 horas durante ejercicio `< 250
mg/24 h`. La interfaz conserva ahora el operador (`<` o `>`) y no las presenta
como si fueran intervalos bilaterales. La auditoría no encontró analitos
históricos con límites faltantes o iguales.

La tabla de valores normales indica “ninguno” para cilindros (pp. 400–401),
mientras que la explicación posterior menciona que pueden observarse algunos
cilindros hialinos después de ejercicio intenso (p. 408). Se conserva la tabla
como referencia del ejercicio y se deja documentada esta diferencia para una
revisión posterior; no se ha creado una regla clínica adicional.

## Valores críticos transversales

El catálogo incorpora los criterios seleccionados del recuadro 1-3 de las páginas
44–45, incluidos coombs directa, cultivo de sangre y digoxina. Los
operadores se conservan literalmente como `<`, `<=`, `>` y `>=` en la
representación estructurada; no se sustituyen por un operador “equivalente”.

Cuando una sección individual utilice un límite distinto del recuadro, ambos
registros podrán coexistir con su cita. Las preguntas de criticidad usarán el
registro del recuadro y mostrarán “Según Pagana, recuadro 1-3”. La discrepancia
se documentará antes de habilitar la tarea.

## Reglas de activación

- Los registros `pending_source` no generan tareas.
- `enabled: false` mantiene los analitos sin referencia verificada fuera del
  banco personal.
- `personal_use` habilita referencias verificadas para esta instalación local;
  no equivale a aprobación editorial para distribución general.
- Una referencia verificada no convierte automáticamente una regla de
  interpretación en contenido aprobado.
- Normalidad, deseabilidad, riesgo, objetivo terapéutico y criticidad son
  criterios distintos y no se mezclan en la misma respuesta.
- Porcentaje y recuento absoluto tienen identidades separadas.
- Sangre arterial, sangre venosa, suero, plasma y orina no se intercambian.
- El catálogo es local y versionado; los intentos históricos del banco vigente
  no se reescriben.

## Pendientes de revisión

1. Completar extracción de todos los analitos solicitados, incluyendo método,
   edad y sexo cuando la tabla los diferencie.
2. Localizar y revisar los críticos individuales de cada prueba y registrar
   sus diferencias frente al recuadro.
3. Resolver el operador del exceso de base crítico expresado con `±`; mientras
   tanto queda fuera de tareas programables.
4. Confirmar el criterio normal y la forma de reporte de sangre/hemoglobina,
   bacterias y levaduras urinarias; estas entradas no generan preguntas.
5. Separar puntos de corte lipídicos de riesgo y objetivos terapéuticos, con su
   contexto y fecha, sin presentarlos como “normal”.
6. Regenerar el documento de revisión por bloque; las referencias nuevas
   verificadas quedan activas para uso personal y no constituyen aprobación para
   distribución general.

La fuente primaria no se completa con memoria del modelo. Si un dato no se
encuentra en Pagana, conserva `pending_source` hasta proponer y aprobar otra
fuente.
