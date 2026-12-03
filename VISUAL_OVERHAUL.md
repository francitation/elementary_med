# Elementary Flow

## Auditoría y dirección

Flutter y Material 3 ya ofrecen un tema común en `lib/ui/theme.dart`. Inicio y el acceso a Práctica están en `home_experience.dart`, el estudio en `practice.dart`, la navegación por bancos y progreso en `shell.dart` e Historia en `story_screens.dart`. Las pantallas alternan entre el tema común y colores escritos directamente en cada widget. Inicio también repintaba su onda continuamente.

La referencia educativa aporta una idea de jerarquía: una entrada dominante, navegación compacta y composiciones distintas según la tarea. Del logo se toma el azul profundo para las superficies, el azul luminoso para acciones y los tonos cálidos para hitos y momentos de juego. El blanco y los neutros sostienen la lectura. El contraste y los iconos acompañan los colores de respuesta.

## Implementación y siguientes etapas

La prioridad es Inicio y los recorridos completos de Práctica y Explorar. Historia y Configuración quedan en segundo plano, con ajustes puntuales de coherencia y accesibilidad.

1. **Inicio y tema común.** Unificar la marca visible, dar profundidad a la superficie de Práctica y dejar la onda en reposo entre cambios. Mantener el progreso, los accesos y la reanudación en sus recorridos habituales.
2. **Práctica.** Clínica ya usa una superficie de lectura con iluminación estática y un bloque diferenciado para la respuesta correcta. La barra de tiempo compartida con Pomodoro usa una escala semántica y mantiene el contador numérico. Queda revisar la composición completa y medir la escritura con el reloj activo.
3. **Explorar y selección de temas.** Teoría médica ya comparte la superficie y tipografía de lectura de Clínica, con una columna acotada en tablet y separadores entre explicaciones. Queda verificar cómo se alinean las anotaciones guardadas tras el cambio de ancho y extender la dirección a las fichas y a la selección de temas.
4. **Progreso, ajustes e Historia.** Dar una composición propia a cada recorrido. Integrar los escenarios de Historia en la misma identidad y reservar los efectos más expresivos para logros y resultados.
5. **Refinamiento.** Revisar reducción de movimiento, escalado del texto, contraste, lápiz y fluidez en dispositivo. Medir frames de escritura y desplazamiento antes de introducir efectos costosos.

## Capturas por iteración

La prueba `transición de Inicio a Práctica con movimiento activo` comprueba el desplazamiento durante el fundido, que Clínica queda accesible al terminar y que Atrás devuelve a Inicio. `flow-practice-transition-midpoint.png` captura el fotograma intermedio a 110 ms. El fondo opaco de la pantalla entrante evita que se crucen los encabezados.

Inicio, los bancos de Práctica y el acceso a la sesión comparten `flowRoute`: fundido y desplazamiento leve de 220 ms al entrar y 180 ms al volver. Con movimiento reducido, el cambio es inmediato. Los recorridos de teléfono y tablet pasaron con esa preferencia activada.

La pausa de Práctica usa la superficie compartida y diferencia las acciones de seguir, guardar para después y terminar. El recorrido de teléfono guarda `flow-practice-pause-phone.png` y comprueba guardado y reanudación.

Laboratorio en Práctica usa un encabezado de lectura que distingue el repaso recomendado del dirigido. Los controles de prioridad y nivel quedan agrupados debajo. Los recorridos de teléfono y tablet pasaron y la captura de Laboratorio se guarda como `flow-practice-laboratory-tablet.png`.

La entrada de Fármacos en Práctica reúne la descripción, las métricas y la acción de tratamientos en una superficie destacada. El recorrido en teléfono genera `flow-practice-pharmacology-phone.png`. También pasó la prueba que mantiene la corrección visible hasta pulsar Continuar.

La entrada a Práctica da todo el ancho a Clínica y agrupa Laboratorio y Fármacos bajo «Otros bancos». Estos dos accesos quedan en paralelo cuando el ancho y la escala de texto lo permiten. Los recorridos de teléfono y tablet pasaron. La captura `flow-practice-hub-tablet.png` usa un banco de prueba sin preguntas clínicas.

Las fichas de Laboratorio y Fármacos comparten el contenedor desplegable y la escala de lectura. Sus iconos distinguen el tipo de ficha y Fármacos separa posología, consideraciones y fuente con encabezados azules. El recorrido de teléfono captura las fichas abiertas y comprueba que se recuperen la búsqueda y el desplazamiento.

Inicio presenta Práctica a todo el ancho y coloca Avance de Práctica debajo, seguido de Explorar e Historia. El orden se mantiene también en tablet. La captura principal es `home-tablet.png`.

Ajustes abre con una explicación de los controles de repaso. La acción de restablecer usa un icono con etiqueta accesible para dejar más ancho al encabezado. La prueba `learning settings are reachable and update the controller policy` verifica la modificación y guardado del umbral y genera `flow-settings-phone.png`.

El resumen de Práctica abre con las respuestas registradas y agrupa las métricas en dos columnas a 360 puntos. El recorrido de teléfono verifica que se pueda llegar al resumen tras finalizar la sesión y genera `summary-phone.png`.

En el selector de temas, los ajustes y el botón de inicio quedan en una columna con desplazamiento independiente en tablet. En teléfono y con texto ampliado, aparecen debajo de los temas. La captura `flow-clinica-configurar-tablet.png` muestra Asma seleccionada. Se verificaron las carpetas contraídas y la sesión de diez minutos sin practicar.

Cada iteración visual se entrega en el chat con una captura de cada pantalla modificada. Usar el widget real de Flutter con datos de prueba y fijar tamaño, escala de texto y estado de la pantalla. Para una interacción visual, capturar sus estados relevantes. Conservar los PNG con nombres de pantalla e iteración para poder compararlos.

El helper `capture` de `test/ui_test.dart` guarda PNG en `build/qa`. Para reproducir las vistas iniciales, ejecutar desde la ruta de trabajo sin espacios:

```powershell
flutter test --no-pub test/ui_test.dart --name '360px phone: start|CL-2782 muestra|tablet layout'
```

En este equipo se usa `R:\` y el SDK del proyecto en `.tools/flutter/bin`. Flutter Tester necesita acceso a localhost. Revisar los PNG generados en esa ejecución y distinguir las capturas de Flutter Tester de las tomadas mediante ADB en un dispositivo Android. Para verificar lápiz y tiempos de frame usar la tablet en modo profile.

La ejecución de referencia pasó las tres pruebas seleccionadas. Cubre el recorrido de teléfono, la disposición de Inicio en tablet y el orden del enunciado y la tabla de CL-2782. Genera también capturas del resumen y de Teoría médica.

El selector de Clínica presenta Materias y Repaso por ensayos en columnas paralelas a partir de 760 puntos de ancho útil con escala de texto de hasta 130 %. En tamaños menores se apilan. El caso `captura el selector de Clínica en tablet y teléfono` usa el índice real y genera `flow-clinica-selector-tablet.png` y `flow-clinica-selector-phone.png`.
