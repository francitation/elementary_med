$ErrorActionPreference = 'Stop'
. "$PSScriptRoot/env.ps1"
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'Falló la descarga de dependencias.' }
dart run build_runner build
if ($LASTEXITCODE -ne 0) { throw 'Falló la generación Drift.' }
flutter build apk --release --dart-define=PREVIEW_CONTENT=true --target-platform=android-arm64,android-x64
if ($LASTEXITCODE -ne 0) { throw 'Falló la compilación Android.' }
