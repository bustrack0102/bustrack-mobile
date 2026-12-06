$ErrorActionPreference = "Stop"

Write-Host "1. Formato y Linting Dart/Flutter..."
# Se limita a los directorios de codigo: `dart format .` en Windows falla por
# rutas largas dentro de build/ (artefactos generados por Gradle).
dart format --output=none --set-exit-if-changed lib test integration_test tool
if ($LASTEXITCODE -ne 0) { throw "dart format detecto archivos sin formatear." }
flutter analyze
if ($LASTEXITCODE -ne 0) { throw "flutter analyze reporto problemas." }

Write-Host "2. Pruebas Unitarias, Widget, Integracion, Contrato, Snapshot y Concurrencia + Cobertura..."
flutter test --coverage

Write-Host "3. Dependencias desactualizadas o sin usar..."
flutter pub outdated

Write-Host "4. Validacion SDD..."
powershell -File scripts/check_sdd.ps1

Write-Host "MOBILE-QUALITY-GATE-OK"
