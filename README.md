# Medicina Elemental

MVP Flutter para internos de medicina y médicos recién egresados. Práctica breve, adaptativa y sin conexión: Laboratorio, sesiones de 10/30 tareas, ¡Zombiecitos!, progreso local y resumen.

## Abrir el proyecto

Entorno usado: Flutter 3.47.4 estable, Dart 3.13.3, Java 17, Android API 36. El mínimo Android lo establece Flutter (API 24). Las versiones resueltas están fijadas en `pubspec.lock`.

En este equipo se instalaron herramientas dedicadas sin modificar el PATH global. Flutter está en `%LOCALAPPDATA%/MedicinaElemental/flutter` para evitar un fallo de las herramientas nativas cuando la ruta del SDK contiene espacios. Java y Android SDK están en `.tools/`, excluidos del repositorio.

```powershell
. ./tool/env.ps1
flutter pub get
dart run build_runner build
flutter analyze
flutter test
```

En otro equipo basta instalar Flutter estable y Android Studio/SDK, usar los comandos anteriores sin cargar `env.ps1` y aceptar las licencias Android. `tool/env.ps1` es una comodidad para las herramientas instaladas en este equipo, no una dependencia de la aplicación.

## Ver la app mientras se trabaja

```powershell
./tool/preview.ps1
```

Abre el emulador `elementary_phone` (si no está abierto) y corre la app con el banco de vista previa. En esa terminal: `r` aplica los cambios al instante, `R` reinicia la app y `q` sale. El emulador y su imagen están en `.tools/` (crearlos de nuevo: `sdkmanager "emulator" "system-images;android-36;google_apis;x86_64"` y `avdmanager create avd -n elementary_phone -k "system-images;android-36;google_apis;x86_64" -d pixel_4`).

Captura de lo que muestra el emulador: `cmd /c ".tools\android-sdk\platform-tools\adb.exe exec-out screencap -p > build\qa\emulador.png"`.

Para revisar pantallas sin abrir el emulador, `flutter test test/ui_test.dart` guarda capturas de teléfono y tablet en `build/qa/`.

## Probar el APK de vista previa

```powershell
./tool/build_preview.ps1
# Salida: build/app/outputs/flutter-apk/app-release.apk
```

Se compila en modo release para ARM64 (Galaxy S10e) y x86-64 (emulador), con la clave de desarrollo Android. **No es una publicación ni una firma para Google Play.** El identificador es `cl.medicinaelemental.medicina_elemental`.

Para instalar mediante USB, habilitar opciones de desarrollador y depuración USB en el teléfono, conectarlo y autorizar el equipo. Después:

```powershell
. ./tool/env.ps1
& "$env:ANDROID_HOME/platform-tools/adb.exe" devices
& "$env:ANDROID_HOME/platform-tools/adb.exe" install -r build/app/outputs/flutter-apk/app-release.apk
flutter test integration_test/app_test.dart -d ID_DEL_DISPOSITIVO --dart-define=PREVIEW_CONTENT=true
```

También se puede transferir el APK al teléfono e instalarlo desde Archivos. Conservar el mismo identificador y clave permite actualizar sin desinstalar. Desinstalar elimina el progreso.

## Estado del contenido

Hay **100 plantillas en borrador**, 20 analitos y cinco temas. El propietario debe revisar su corrección médica antes de distribuirlas. La vista previa permite usarlas y muestra ese estado. Una compilación normal (`flutter build apk --release`) **no selecciona borradores**; con el banco actual mostrará que el contenido está en revisión.

- `docs/BANCO_REVISION.md`: ejemplos, respuestas y fuentes para revisar.
- `docs/CONTENIDO.md`: estructura, variantes, versionado y aprobación humana.
- `docs/PILOTO.md`: pruebas en dispositivo y registro de observaciones.
- `docs/VERIFICACION.md`: resultados reales de las verificaciones realizadas.

La magnitud inicial es matemática (múltiplos del límite superior) y los patrones son descriptivos. No se clasifican gravedad, etiología ni tratamiento de forma automática. El nivel 0, “Acercamiento”, muestra los intervalos como apoyo; los niveles 1 a 4 los ocultan para entrenar su recuerdo.

## Organización

- `lib/domain`: preguntas y sesiones serializables, banco, reloj monotónico, métricas y selección adaptativa.
- `lib/application`: un controlador Riverpod compartido por práctica y ¡Zombiecitos!.
- `lib/data`: SQLite/Drift, esquema versión 1, transacciones y reintentos idempotentes.
- `lib/ui`: inicio, configuración de Laboratorio, práctica, resumen, progreso y dibujo del zombie.
- `assets/content`: banco local versionado, sin descargas en ejecución.
- `test`: lógica, contenido, SQLite real y pruebas de interfaz. Las pruebas visuales generan PNG en `build/qa`.
- `integration_test/app_test.dart`: guion preparado para prueba Android conectada; se mantiene separado del APK del MVP porque el plugin de integración del SDK actual se registra como plugin de producción en Windows. Las pruebas automáticas locales están en `test/`.

Los intentos guardan la pregunta completa, alternativas, respuesta, versión, modalidad, fecha, tiempo y dominio previo/posterior. La sesión y su intento se guardan en una transacción; un error detiene la sesión y ofrece reintento sin duplicar intentos. La versión de esquema está declarada desde el inicio; toda futura modificación requerirá incrementar versión y escribir/probar la migración, sin recrear destructivamente la base.

El dominio y la repetición adaptativa usan una ventana reciente de hasta 20 intentos por concepto; no certifican competencia clínica. La meta de progreso por laboratorio calcula su precisión con los últimos 10 intentos evaluables del concepto, mientras conserva el historial completo. Inicio muestra precisión reciente de las últimas 20 respuestas. La mediana incluye únicamente respuestas correctas no interrumpidas.

La selección da peso 9 al último error, 5 al acierto lento, 3 a contenido nuevo y 1 al acierto fluido, más hasta 4 por tiempo sin repaso. Excluye los tres conceptos recientes distintos cuando hay alternativas. El avance recomendado requiere al menos 18/20 aciertos del nivel en dos sesiones normales. Los umbrales provisionales son 4/6/10 segundos. Todos los niveles se pueden elegir manualmente.

¡Zombiecitos! comparte ese núcleo: tres vidas, veinte tareas como máximo y movimiento basado en tiempo activo. Parte con el doble del umbral; cada cinco aciertos reduce ese factor un 10 %, hasta 1; cada error lo aumenta un 10 %, hasta 2. Las pausas detienen al zombie y excluyen ese intento de la velocidad.

## Límites de esta entrega

Solo Android es objetivo de compilación. Las pruebas de interfaz incluyen dimensiones de teléfono/tablet y texto ampliado; no sustituyen pruebas de rendimiento en S10e. Sin cuentas, nube, telemetría, exportación de progreso ni respaldo. La vista previa usa una base separada del futuro contenido aprobado. Los siguientes módulos son parte del catálogo de próximos capítulos, todavía sin contenido.

