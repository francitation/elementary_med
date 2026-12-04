$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$installedSdk = Join-Path $env:LOCALAPPDATA 'MedicinaElemental/flutter'
$localSdk = Join-Path $projectRoot '.tools/flutter'
if (Test-Path -LiteralPath $localSdk) { $flutterSdk = $localSdk }
elseif (Test-Path -LiteralPath $installedSdk) { $flutterSdk = $installedSdk }
else { throw 'Instala Flutter estable y agrega su carpeta bin al PATH, o configura flutterSdk en tool/env.ps1.' }
$env:PATH = (Join-Path $flutterSdk 'bin') + ';' + $env:PATH
# Caché de paquetes en el proyecto: AppData puede estar virtualizado por apps empaquetadas (p. ej. Claude).
$env:PUB_CACHE = Join-Path $projectRoot '.tools/pub-cache'
$javaFolder = Get-ChildItem (Join-Path $projectRoot '.tools/java') -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
if ($javaFolder) { $env:JAVA_HOME = $javaFolder.FullName }
$androidFolder = Join-Path $projectRoot '.tools/android-sdk'
if (Test-Path -LiteralPath $androidFolder) {
  # Windows SDK/NDK tools need a path without spaces. This reads its 8.3 alias.
  $env:ANDROID_HOME = (cmd /c "for %I in (`"$androidFolder`") do @echo %~sI").Trim()
  $env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
}
$env:ANDROID_USER_HOME = Join-Path $projectRoot '.tools/android-user'
$env:ANDROID_AVD_HOME = Join-Path $env:ANDROID_USER_HOME 'avd'
$env:GRADLE_USER_HOME = Join-Path $projectRoot '.tools/gradle-cache'
