# Elementary Flow · Overhaul visual

## 1. Auditoría (diciembre 2026)

**Arquitectura gráfica.** Flutter 3.47 (Impeller en Android), Material 3 y Riverpod. Toda la interfaz vive en `lib/ui`: `home_experience.dart` (Inicio, Explorar, entrada a Práctica), `practice.dart` (sesión y resumen), `shell.dart` (bancos, Progreso, informes, ajustes), `story_screens.dart` (Historia) y `theme.dart` (paleta y tema). El dibujo propio usa `CustomPainter` (anillo de progreso, onda de partículas, carriles de Historia, tinta). No hay shaders de fragmento ni paquetes gráficos externos.

**Lo que funciona.** La base es sólida: el tema se centraliza en `navigationTheme()`, se respeta la reducción de movimiento (`MediaQuery.disableAnimations`), hay un reloj semántico separado del color de marca y las pruebas de interfaz capturan cada recorrido en `build/qa`.

**Lo que falla.**
- *Monotonía.* Casi todas las pantallas son una columna de tarjetas iguales: mismo radio, borde de 1 px y fondo `nightSurface`. Progreso, Resumen, Ajustes y Práctica se distinguen solo por el texto.
- *Identidad difusa.* El logo (azul profundo, cinta luminosa, partículas que se ordenan en una onda) aparece solo como un `Image.asset`. El cian (`accentCyan`) domina acciones, bordes y la palabra «Flow», aunque el logo no lo usa.
- *Color funcional mezclado con el de marca.* El coral de error se confunde con el salmón de marca y el verde de acierto es pastel. La barra de tiempo empieza en coral en vez de rojo.
- *Sin materialidad.* Las superficies son planas o tienen sombras genéricas. No hay una luz coherente ni jerarquía de elevación.
- *Movimiento superficial.* Solo hay un fundido de entrada en Inicio y una transición de página. Las respuestas, los logros y el progreso no responden con movimiento, y casi no hay hápticos.
- *Deuda.* Hay 31 colores escritos directamente en Inicio y 30 en `shell.dart`, y medidas mágicas repetidas (radios 18, 22, 24 y 26).

## 2. Dirección artística

**Concepto: «del dato a la comprensión».** El logo muestra partículas sueltas que se ordenan en una onda continua. Esa es la metáfora del producto: preguntas sueltas que se vuelven conocimiento estable. Todo el sistema visual la expresa:
- **Partículas** = información pendiente (dispersa, tenue).
- **Cinta luminosa** = dominio (continua, iluminada, con el gradiente azul → blanco → salmón → amarillo del logo).
- **Hélice de ADN** en Inicio: cada par de bases es una fracción del banco clínico. Se encienden a medida que se aprende. La identidad es literalmente el progreso.

**Referencias.** Del logo: paleta, cinta, wordmark («Elementary» pesado, «Flow» liviano y espaciado). Del kit educativo: jerarquías marcadas, cifras grandes, bloques de color y composiciones distintas por tarea. No se copia su estética clara ni sus listas: Elementary Flow es nocturno, para estudiar de noche y en turnos.

**Tono.** Premium y sereno, como un instrumento clínico bien hecho. Se juega con el material, no con ornamentos. Nada de cyberpunk, neón saturado ni vidrio esmerilado como recurso por defecto.

## 3. Sistema de diseño (`lib/ui/flow_design.dart`)

| Capa | Decisión |
|---|---|
| **Color de identidad** | `abyss` #040A19 (lienzo), `deep` #0A1834, `navy` #10285A, `blue` #3E8BFF (acción), `ice` #AFCFFF (acento de texto), `white` #F4F7FD. Neutros `mist` #B4C0D6 y `slate` #74829E. Acentos cálidos `salmon` #FF9C86 y `amber` #FFD35A, reservados para logros, Historia y la cinta. |
| **Color funcional** | Acierto `success` #34D399 (verde), error `danger` #FF4D5E (rojo, nunca salmón). Tiempo: verde → amarillo → naranja → rojo según el tiempo restante. El color funcional siempre va con icono y texto. |
| **Lila (segundo tono)** | `lilac` #B9A4FF, `violet` #7C5CFF, `plum` #1C1442. Es el puente entre el azul y el salmón del logo. Rompe el monocromo con la luz de fondo, la profundidad de los materiales, los eyebrows, la segunda mitad de los botones primarios y el acento de Laboratorio y Explorar. Cada sección tiene su propio tono: Clínica azul, Laboratorio lila, Fármacos durazno, Historia cálido. |
| **Cian** | Eliminado como acento. `accentCyan` se conserva como alias de `blue` para no romper rutas antiguas. |
| **Tipografía** | Roboto (familia `Elemental`). Display w900 con tracking negativo para cifras y títulos. Eyebrow en 11 pt, w700, MAYÚSCULAS y tracking 1.6. Wordmark: «Elementary» w900 + «flow» w400 con tracking amplio en `ice`. Cifras tabulares en contadores y relojes. |
| **Espacio y forma** | Escala de 4 pt (`FlowSpace`). Radios por jerarquía (`FlowRadius`): 10 para chips, 16 para controles, 24 para superficies y 32 para héroes. |
| **Material** | Una sola luz: arriba a la izquierda. `FlowSurface` tiene tres niveles: *sunken* (pistas, campos), *raised* (contenedores) y *hero* (acción principal). Cada nivel combina un gradiente vertical, un borde de luz especular que se desvanece hacia abajo y una sombra ambiental teñida de azul. |
| **Fondo** | `FlowBackdrop`: dos fuentes de luz estáticas (azul arriba, salmón tenue a la derecha). Se pintan una vez y quedan en caché con `RepaintBoundary`. |
| **Movimiento** | `FlowMotion`: 120/220/360/600 ms, curvas *emphasized* (decelera largo) y *exit* (acelera). Presión: escala 0,975 con resorte y háptico de selección. Las entradas se escalonan con `FlowReveal`. Con reducción de movimiento todo es instantáneo. |
| **Reposo** | En reposo nada se mueve. Las animaciones son respuesta: tocar, girar, acertar, avanzar. Ningún ticker queda activo sin interacción, y hay pruebas que lo verifican. |
| **Háptica** | Selección: `selectionClick`. Acierto: `lightImpact`. Error: `mediumImpact`. Logro: `heavyImpact`. |

## 4. Roadmap

1. **Sistema + Inicio (sección piloto).** Tokens, materiales y componentes. En Inicio: hélice de ADN 3D interactiva (se gira con el dedo, tiene inercia y sus pares de bases se encienden con el progreso), wordmark, nueva composición asimétrica de Práctica, Explorar e Historia.
2. **Práctica.** Encabezado de sesión, barra de tiempo funcional, opciones con respuesta animada (acierto: barrido verde y check; error: sacudida y rojo), panel de corrección con superficie propia y hápticos.
3. **Entrada a Práctica, Explorar y Resumen.** Composiciones distintas: selector de bancos con jerarquía, biblioteca con pestañas de material y resumen con cifra protagonista.
4. **Progreso, Ajustes, carga e Historia.** Mismo material y tipografía. Historia conserva su mundo y gana la paleta cálida de logros.
5. **Refinamiento.** Rendimiento (repintado aislado, sin desenfoques por frame), texto escalado al 200 %, apaisado, reducción de movimiento y revisión en emulador.

## 5. Registro de implementación

Ver la sección *Estado* al final, que se actualiza en cada iteración.

## Estado

**Iteración 1 (3 dic 2026)**
- [x] Sistema de diseño en `lib/ui/flow_design.dart`: tokens, `FlowSurface` (sunken/raised/hero con borde especular), `FlowBackdrop`, `FlowReveal`, `FlowMeter`, `FlowFigure`, `FlowChip`, `FlowWordmark`, `FlowResultRing`, `FlowMotion` y `FlowHaptics`.
- [x] `theme.dart`: los alias históricos apuntan a `FlowColors`. Tema completo de componentes, botones primarios en dos tonos y transición espacial global (`FlowPageTransitionsBuilder`) que pinta el fondo de luz bajo cada ruta.
- [x] Inicio: hélice 3D interactiva (`flow_helix.dart`) que muestra el avance, wordmark, Práctica en material héroe con cifra del día, Explorar en franja e Historia como escena al atardecer.
- [x] Práctica: pista segmentada con el resultado de cada tarea, opciones con barrido verde o sacudida roja, panel de corrección con tono funcional, hápticos por resultado y aviso de logro con resorte.
- [x] Entrada a Práctica: Clínica como héroe con cifras y bancos secundarios en baldosas con acento propio.
- [x] Clínica: materias en bento según su peso en el banco, carpetas legibles (antes los nombres se partían letra a letra) y un tono por carpeta.
- [x] Resumen y Progreso: anillo de resultado verde/rojo como protagonista, filtros desplazables y accesos compactos.
- [x] Lila como segundo tono de identidad, tras la revisión del usuario («demasiado azul»).

**Iteración 2 (3 dic 2026) · movimiento y detalle**
- [x] Hélice v2: gira sola al abrir y se detiene con suavidad (sin ticker en reposo), responde al desplazamiento (giro, inclinación y paralaje), al toque (campo de luz y pulso) y al arrastre con topes hápticos. Polvo de partículas, brillo que recorre las hebras y nucleótidos con volumen.
- [x] Transición de profundidad (reemplaza la apertura desde el botón, que se sentía antigua): la ruta nueva entra con escala y fundido; la anterior retrocede y se oscurece.
- [x] Controles propios: `FlowSegmented` (indicador con resorte) y `FlowOptionTile` (filas de opción única). Reemplazan chips sueltos y `ListTile` en Ajustes, Clínica, Laboratorio, Observaciones y Pomodoro.
- [x] Cifras con separador de miles (`flowNumber`), iconos por especialidad (`flowTopicIcon`) y estados vacíos con forma (Progreso, Puntajes).
- [x] Revisión crítica externa: sombras sin bloques, anillo de resultado verde/rojo, menos títulos duplicados, colores de estado de aprendizaje en rampa y ajuste del espacio muerto en Práctica.

**Iteración 3 (3 dic 2026) · pantallas secundarias**
- [x] Laboratorio: prioridad clínica y nivel (`Auto`, N0–N6) como controles segmentados, secciones con eyebrow, modos con acento lila y barra de niveles con más aire.
- [x] Practicar: tarjeta «Continuar donde quedaste» cuando hay una sesión pendiente y nota de cierre.
- [x] Progreso: accesos de igual altura con flecha, nota metodológica en un pozo silencioso y filas por nivel (insignia N, nombre, aciertos a la derecha).
- [x] Informes: héroe con contador hacia el próximo informe, cifras de cada informe y chips funcionales (verde/rojo).
- [x] Mejores puntajes: podio con medallas (oro, hielo, durazno) y estado vacío con podio fantasma.
- [x] Observaciones: filtro segmentado con conteos, tarjeta con estado (pendiente ámbar, resuelta verde) y respuestas en un pozo.
- [x] Historia: estrellas sobre una píldora oscura (legibles en el paisaje) y sin «Etapa N» repetido.
- [x] Prueba nueva que captura Observaciones y Puntajes con datos en 360 px (`build/qa/flow-review-flags-phone.png`, `flow-personal-scores-phone.png`).

**Iteración 4 (3 dic 2026) · sesiones pendientes y temporizador**
- [x] Una sesión pendiente ya no bloquea: todas las entradas (Laboratorio, Clínica, Fármacos, Historia) pasan por `settlePendingSession`, que continúa la misma sesión o pregunta si continuar la otra o cerrarla. Una partida de Historia sin terminar se puede abandonar (`finish(abandon: true)`, sin estrellas).
- [x] Pomodoro: el botón activo es un anillo con los minutos restantes y la hoja tiene un dial (estudio azul → lila, descanso verde) en lugar de la barra de tiempo roja/verde.
- [x] Práctica: la pregunta queda bajo el encabezado y el espacio libre se abre sobre las respuestas.
- [x] Luz por shader (`shaders/backdrop.frag`): el fondo se pinta con un shader de fragmento estático (pozos de luz suaves, un haz tenue desde la luz superior izquierda, viñeta y dither contra el bandeado). Se pinta una vez y queda en caché; si el shader no carga, se usa el degradado anterior.
- [x] Reflejo especular: al presionar una tarjeta, una franja de luz la cruza una vez (760 ms). Sin ticker en reposo y desactivado con reducción de movimiento.

**Iteración 5 (3 dic 2026) · revisión crítica en orden**
- [x] Hélice: ahora se lee como ADN. La perspectiva ya no dobla las hebras sobre sí mismas (eso la hacía parecer un resorte), la segunda hebra va desfasada como en el ADN real (surcos mayor y menor) y los peldaños se ven aunque el avance sea 0 %.
- [x] Historia: resultado con héroe, estrellas que aparecen una a una (doradas o vacías con contorno) y cifras en la grilla común; «No recuerdo» como píldora discreta bajo las respuestas.
- [x] `FlowReveal` ya no remonta su contenido al terminar la entrada (reiniciaba los contadores y animaciones de dentro).
- [x] Diálogos y avisos con el material de las tarjetas (borde de luz, sombra profunda); el de sesión pendiente con icono y dos opciones a todo el ancho.
- [x] Resumen: anillo junto al título cuando cabe y «mejor racha» como chip en el héroe (sin panel huérfano).
- [x] Detalles: plurales («1 correcta»), unidades que no se parten («mg/dL»), sin título duplicado en Progreso, sin la línea débil en Practicar y meta diaria explicada («para ir al día con el plan», «revisadas en total»).

**Iteración 6 (3 dic 2026) · pantallas restantes**
- [x] Clínica: materias en filas de igual altura, «Repaso por ensayos» con icono por especialidad y el material común, carpetas con margen ajustado, una indicación de cómo elegir temas y el punto de color que se vuelve contador al marcar temas.
- [x] Explorar: pestaña activa con el color de su sección.
- [x] Práctica de Fármacos: título corto para que quepa junto a los iconos en 360 px.
- [x] Prueba nueva: Laboratorio, Practicar, Progreso, Puntajes, Observaciones, Resumen y resultado de Historia con texto al 200 %, apaisado y tablet (sin desbordes). Encontró y corrigió un desborde real en Laboratorio.

**Iteración 7 (3 dic 2026) · sonido y cierre**
- [x] Sonidos de interfaz: cinco sonidos cortos y tonales sintetizados por `tool/make_ui_sounds.py` (toque, elección, acierto, error y un arpegio al tocar la hélice). Suenan por `SoundPool` en `MainActivity` y van atados a `FlowHaptics`, así cada toque de las piezas del sistema de diseño suena sin tocar cada pantalla.
- [x] Mesura: el toque de una respuesta solo vibra, porque el acierto o el error suenan justo después. La fanfarria de racha reemplaza al sonido de acierto. Se callan en modo silencio o vibración y con el silencio de Práctica, y hay un interruptor «Sonidos de la interfaz» en Ajustes que se guarda en el dispositivo.
- [x] Práctica: la bandera de reporte va primera en la barra, así el silencio y el temporizador no se corren bajo el dedo al responder.
- [x] Fármacos: las tres tarjetas de práctica comparten estructura, con un solo botón principal y los demás delineados a todo el ancho. «Cómo se corrige» pasa a nota discreta.
- [x] Detalles: la secuencia de repaso ya no se corta en Ajustes y el texto del Pomodoro dice «pantalla» en vez de «tablet».

**Iteración 8 (3 dic 2026) · entrada a combate y tamaño de toque**
- [x] Historia: el combate se abre como un iris desde la etapa elegida en el mapa, con un borde cálido que se apaga al abrirse, y se cierra sobre el mapa al volver. Con reducción de movimiento usa la transición normal.
- [x] Tamaño de toque: los controles chicos pasaron a 48 dp: los segmentos (antes 44), «Elegir un laboratorio», los botones de tareas del Pomodoro, «Reportar un problema» y las opciones de selección múltiple.

**Iteración 9 (3 dic 2026) · espacio de la pregunta (prueba en teléfono)**
- [x] Práctica: la barra y el área de apuntes del lápiz ya no reservan espacio mientras están ocultas. Eso dejaba un hueco bajo la barra superior y una tarjeta de pregunta inflada y cortada. Ahora la tarjeta mide lo que su texto y las respuestas usan hasta el 72 % de la altura, así que la pregunta cede espacio primero. Las alternativas siguen sin moverse al activar el lápiz.
- [x] Sesiones con tiempo: dicen «TAREA 3» sin «/ 336», porque terminan con el reloj y el límite solo es el tamaño del banco. Ya no muestran una barra de avance que se veía como un punto; la barra del tiempo basta.
- [x] Prueba nueva con el caso del teléfono (cinco alternativas, dos en dos líneas) en 360×640, 360×740 y 412×915: todas las respuestas quedan dentro de la pantalla. Con el límite anterior de 320 px la prueba falla en la alternativa E.
- [x] Reparto inteligente del espacio: las respuestas pueden ocupar todo salvo una franja mínima de 160 px para el encabezado y el inicio de la pregunta (60 % en apaisado). Las opciones muy largas bajan un punto de tamaño. Cuatro opciones pasan a una columna si alguna supera tres líneas en media pantalla. Cada zona se desvanece en el borde donde hay más contenido, en vez de verse cortada.
- [x] Barrido de 191 preguntas reales (todas las de Fármacos, las 25 de Clínica con opciones más largas y una muestra de Laboratorio). En 412×915, un tamaño como el del teléfono de prueba, todas las respuestas caben menos una. En 360×640 todas las de Fármacos caben, y en los casos extremos de Clínica las respuestas usan casi toda la pantalla con un desvanecido que indica que hay más.
- Contenido para revisar: en `clinic_urologia_e9163be3bc49c200` una alternativa incluye el comienzo de la pregunta siguiente («Poliangeitis microscópica 2) El agente etiológico…»).

**Iteración 10 (3 dic 2026) · sonido medido**
- [x] Sonidos medidos, no solo escuchados en el emulador: sin clics, sin desplazamiento DC y sin recorte. Volumen igualado con los sonidos de interfaz de Android simulando el altavoz de un teléfono (paso alto a 500 Hz): toque −25,8 dB, selección −24,5, brillo −23,5, acierto −21,5, error −21,2, frente a −27,4 y −25,6 de Android. El sonido de error subió a G5→E♭5 porque en tonos graves el altavoz de un teléfono casi no lo reproducía. Latencia de Dart a la app nativa: mediana 7 ms; de la app nativa al audio: 0–2 ms.
- [x] Disparadores verificados en el emulador: tarjetas → toque, segmentos → selección, respuestas → acierto o error, hélice → brillo. Callan en modo vibración, con el altavoz de práctica apagado y con el ajuste «Sonido», que se conserva al reiniciar.

**Iteración 11 (3 dic 2026) · informes y contenido**
- [x] Informes: el período se mostraba como marcas de tiempo («2026-01-01T00:00:00.000Z»); ahora dice «Sesiones del 31/12/2025 al 09/01/2026». Prueba nueva con un informe de diez sesiones reales.
- [x] Fármacos: las 97 fuentes «Texto pegado.txt · fila X · material docente aportado» ahora dicen «Material docente aportado · fila X».
- [x] Clínica: dos enunciados empezaban con restos de la página de origen («◀ Cuestionario 2.1 Ir a…» y «◄ Capítulo 1 - Prueba Final 3 … Calificación 45,0 de 70,0»). Se quitaron esos restos. En `clinic_urologia_e9163be3bc49c200` la alternativa E incluía siete preguntas más; ahora dice solo «Poliangeitis microscópica».
- Contenido para revisar: en esa misma pregunta (niña de 5 años, fiebre de 3 semanas, exantema que cede con la fiebre y artritis), la respuesta marcada como correcta es «Poliangeitis microscópica». El cuadro sugiere artritis idiopática juvenil sistémica. La pregunta además está archivada en Urología aunque es de Reumatología pediátrica. No se cambió la respuesta: lo debe decidir quien conoce el material.

**Pendiente (requiere un teléfono real)**
- Escuchar los sonidos en el altavoz del teléfono. Están medidos y nivelados, pero el timbre real depende del altavoz.
- Medir la fluidez de la hélice y el shader en un teléfono. En el emulador (build profile) girar la hélice cuesta lo mismo que desplazar Ajustes, que no la tiene: construcción ~3 ms y rasterizado ~15 ms en ambos. El techo es la GPU emulada, no la hélice.
