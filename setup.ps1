# House Finder - configura el proyecto Android en Windows (ejecutar una sola vez)
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

Write-Host "1/3 Generando carpeta android..." -ForegroundColor Cyan
flutter create . --org com.ander --project-name house_finder --platforms android,web

Write-Host "2/3 Agregando permiso de Internet y nombre de la app..." -ForegroundColor Cyan
$manifest = "android/app/src/main/AndroidManifest.xml"
$content = Get-Content $manifest -Raw
if ($content -notmatch "android.permission.INTERNET") {
  $content = $content -replace '(<manifest[^>]*>)', "`$1`r`n    <uses-permission android:name=`"android.permission.INTERNET`"/>"
}
$content = $content -replace 'android:label="house_finder"', 'android:label="House Finder"'
[IO.File]::WriteAllText((Resolve-Path $manifest).Path, $content)

Write-Host "3/3 Descargando dependencias y SQLite para web..." -ForegroundColor Cyan
flutter pub get
dart run sqflite_common_ffi_web:setup

Write-Host "`nListo. Web:  flutter run -d chrome   |   Celular:  flutter run" -ForegroundColor Green
