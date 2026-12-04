# Regresiones y correcciones — BusTrack Mobile

- **Fecha:** 2026-12-03
- **Versión:** `1.1.3+9`
- **Commit actual:** `68e5d77` (base de auditoría `c7a1b3b`)
- **Estado de cambios:** árbol de trabajo, sin commit ni push

## 1. Correcciones de producto verificadas

| ID | Archivo | Cambio | Verificación |
|---|---|---|---|
| PROD-01 | `lib/core/widgets/live_status_card.dart` | “Transporte en Vivo / EN SERVICIO” → “Consulta de Transporte / DISPONIBLE” y aviso “Sin rastreo GPS de unidades”. | Capturas API 34 (`api34_final/04_login.png`) y API 35 (`api35_final/03_login.png`). |
| PROD-02 | `lib/features/splash/presentation/screens/splash_screen.dart` | “V2.0 OFICIAL” → “VERSIÓN MÓVIL”. | Splash API 34 y API 35 (`api35_final/01_install_splash.png`). |
| PROD-03 | `lib/features/profile/presentation/screens/privacy_policy_screen.dart` | `ExpansionTile` envuelto en `Material(type: MaterialType.transparency)` para evitar la aserción de `Material` ancestro. | Widget test de privacidad y modal API 34/35. |

Estas correcciones ya estaban incluidas en el commit `68e5d77`. En esta sesión
**no se modificó código de producción**; solo se re-ejecutó la regresión y se
generó documentación.

## 2. Cambios de testabilidad (solo pruebas)

Se mantienen las costuras de inyección introducidas en la segunda auditoría:

- `ApiClient.forTesting(Dio)` con `@visibleForTesting`.
- `AuthRepositoryImpl.forTesting(...)`.
- Inyección opcional de `ApiClient` en data sources de auth, consentimientos,
  dispositivos, catálogo y recomendaciones.
- Dependencias inyectables en pantallas de login, perfil y asistente IA.

**No se usa ningún mock en runtime de producción.** La app sigue consultando
datos reales mediante la API.

## 3. Regresión ejecutada en esta sesión

| Verificación | Resultado |
|---|---|
| `flutter pub get` | Correcto |
| `dart format --output=none --set-exit-if-changed lib test` | 122 archivos, 0 cambios |
| `flutter analyze` | No issues found |
| `flutter test --coverage` | 184/184 aprobadas |
| Cobertura | 60.86 % (LF 6071, LH 3695) |
| `flutter build apk --release` | Bloqueado por guard de firma |
| `flutter build appbundle --release` | Bloqueado por guard de firma |
| API de solo lectura | 13/13 comprobaciones HTTP correctas |

No se observaron regresiones funcionales en los flujos cubiertos por pruebas
automatizadas.

## 4. Búsqueda de textos engañosos

Se mantiene la revisión de la segunda auditoría sobre `lib/` para “tiempo real”,
“rastreo”, “GPS”, “en vivo” y “seguimiento”. Las apariciones son avisos,
descargos de responsabilidad o descripciones del acelerómetro; ninguna promete
rastreo GPS de unidades ni transporte en tiempo real.

## 5. Cambios en el árbol de trabajo

`git status` al cierre de la inspección:

```text
 M coverage/lcov.info
 M pubspec.lock
?? docs/QA_FINAL/
```

| Archivo | Motivo | Acción |
|---|---|---|
| `coverage/lcov.info` | Regenerado por `flutter test --coverage` | Evidencia de la corrida; no se revierte |
| `pubspec.lock` | Delta de resolución ya presente al iniciar la sesión y mantenido tras `flutter pub get` (`listen` retirado, `test_api` 0.7.15 → 0.7.12) | **Pendiente de decisión**; no se actualizaron dependencias directas |
| `docs/QA_FINAL/` | Documentación y evidencias de esta fase | Nuevo, sin commit |

`pubspec.yaml` no cambió. El delta del lock debe revisarse antes de un commit
para no introducir una resolución distinta a la auditada.

## 6. Limitación de formato

`dart format --output=none --set-exit-if-changed .` falla por un directorio
transformado obsoleto dentro de `build/` (`PathNotFoundException`), no por el
código. El alcance `lib test` pasa con 0 cambios. No se borró `build/` ni
archivos no rastreados sin autorización.

## 7. Regresiones abiertas / riesgos no verificados

No hay regresiones confirmadas. Quedan riesgos **no verificados**:

1. Flujos autenticados con datos reales (sin credenciales).
2. Push FCM (sin proyecto Firebase de pruebas).
3. Matriz Android 14/15 completa (sin AVD/dispositivo en esta sesión).
4. Release firmado y profiling release (sin keystore).
5. Permisos de ubicación/notificaciones en runtime.
6. Dependencias nativas sin SBOM/CVE.

## 8. Conclusión

La regresión automatizada está **APROBADA** y no se detectaron regresiones en
los flujos cubiertos. Las correcciones PROD-01/02/03 siguen vigentes. Los
riesgos abiertos son de verificación externa, no fallos confirmados.
