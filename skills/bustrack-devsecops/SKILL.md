---
name: bustrack-devsecops
description: Controles DevSecOps, OWASP Mobile Top 10, almacenamiento seguro y publicación en Google Play para BusTrack Mobile.
---

# BusTrack DevSecOps

1. Nunca versionar secretos, tokens, `.env` ni `google-services.json` (inyectar Firebase vía `--dart-define`).
2. Usar `SecureStorageService` (`flutter_secure_storage`) para tokens JWT y datos sensibles.
3. Incrementar `versionCode` en `pubspec.yaml` antes de generar un AAB para Google Play Console.
4. Verificar los workflows `.github/workflows/s01-*.yml` a `s20-*.yml` antes de hacer merge.
