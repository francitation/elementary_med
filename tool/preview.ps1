# Abre el emulador (si no está abierto) y corre la app con hot reload: r recarga, R reinicia, q sale.
. "$PSScriptRoot/env.ps1"
Set-Location (Split-Path -Parent $PSScriptRoot)
$adb = Join-Path $env:ANDROID_HOME 'platform-tools/adb.exe'
if (-not (& $adb devices | Select-String 'emulator-\d+\s+device')) {
  Start-Process (Join-Path $env:ANDROID_HOME 'emulator/emulator.exe') '-avd elementary_phone'
  & $adb wait-for-device
  while ((& $adb shell getprop sys.boot_completed).Trim() -ne '1') { Start-Sleep 2 }
}
flutter run -d emulator --dart-define=PREVIEW_CONTENT=true
