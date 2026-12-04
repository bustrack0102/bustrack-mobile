---
name: bustrack-testing
description: Validación mínima, pruebas unitarias, de seguridad/PII y de integración E2E para BusTrack Mobile.
---

# BusTrack Testing

Ejecutar siempre antes de reportar avances:
```bash
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze && flutter test
```
Incluir pruebas de seguridad/PII en `test/security_fintech_test.dart` y pruebas E2E en `integration_test/app_e2e_test.dart`.
