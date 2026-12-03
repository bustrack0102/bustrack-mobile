# Correcciones y regresiones

- **Fecha:** 2026-12-03
- **Commit base:** `c7a1b3b`
- **Versión:** `1.1.3+9`
- **Estado de cambios:** en árbol de trabajo, sin commit ni push (no autorizado).

## 1. Correcciones funcionales

| ID | Archivo | Cambio | Verificación |
|---|---|---|---|
| PROD-01 | `lib/core/widgets/live_status_card.dart` | “Transporte en Vivo / EN SERVICIO” → “Consulta de Transporte / DISPONIBLE” y texto “Sin rastreo GPS de unidades”. | API 34 login (`03_login.png`), API 35 login (`02_login.png`). |
| PROD-02 | `lib/features/splash/presentation/screens/splash_screen.dart` | “V2.0 OFICIAL” → “VERSIÓN MÓVIL”. | Splash API 34 (`01_splash.png`), API 35 (`01_splash.png`). |
| PROD-03 | `lib/features/profile/presentation/screens/privacy_policy_screen.dart` | `ExpansionTile` envuelto en `Material(type: MaterialType.transparency)` para evitar la aserción de `Material` ancestro. | Widget test de privacidad + modal API 34 (`16_privacy_modal.png`). |

## 2. Cambios de testabilidad (solo pruebas)

Estos cambios permiten inyectar dobles en pruebas automatizadas. **No se usa
ningún mock en runtime de producción.**

| Archivo | Cambio |
|---|---|
| `lib/core/network/api_client.dart` | `ApiClient.forTesting(Dio)` con `@visibleForTesting`; construcción de `Dio` extraída a `_buildDio()`. |
| `lib/features/auth/data/auth_remote_data_source.dart` | Constructor con `ApiClient` opcional. |
| `lib/features/auth/data/auth_repository_impl.dart` | `AuthRepositoryImpl.forTesting(...)`. |
| `lib/features/profile/data/consentimientos_remote_data_source.dart` | Inyección opcional de `ApiClient`. |
| `lib/features/profile/data/dispositivos_remote_data_source.dart` | Inyección opcional de `ApiClient`. |
| `lib/features/routes/data/azure_catalog_remote_data_source.dart` | Inyección opcional de `ApiClient`. |
| `lib/features/routes/data/recomendaciones_remote_data_source.dart` | Inyección opcional de `ApiClient`. |
| `lib/features/routes/presentation/screens/ai_trip_assistant_screen.dart` | Dependencia inyectable para pruebas de UI. |
| `lib/features/profile/presentation/screens/edit_profile_screen.dart` | Dependencia inyectable para pruebas de UI. |
| `lib/features/auth/presentation/screens/login_screen.dart` | Repositorio inyectable para pruebas. |

## 3. Pruebas añadidas

- `test/helpers/fake_http_adapter.dart`: adaptador HTTP simulado, solo test.
- `test/core/network/api_client_error_test.dart`: mapeo de errores Dio.
- `test/features/auth/`: login, refresh, logout, errores de red y 401.
- `test/features/notifications/push_notification_service_test.dart`:
  `PushMessage.fromRemoteMessage` y estado no configurado.
- `test/features/profile/`: consentimientos, dispositivos y privacidad.
- `test/features/routes/azure_catalog_remote_data_source_test.dart`.
- `test/features/routes/recomendaciones_remote_data_source_test.dart`.
- `test/features/ui/second_audit_screens_test.dart`: privacidad, edición de
  perfil, discover, asistente IA y administración.

## 4. Ajustes de pruebas existentes

| Archivo | Motivo |
|---|---|
| `test/snapshot_structure_test.dart` | Texto esperado actualizado por PROD-01/PROD-02. |
| `test/widget_test.dart` | Textos/estructura actualizados por los mismos cambios. |
| `test/features/notifications/push_notification_service_test.dart` | Corrección de `const`/`final` para `flutter analyze`. |

## 5. Regresiones detectadas y corregidas durante la auditoría

1. **Aserción de `Material` en privacidad.** Al abrir las secciones del
   `ExpansionTile` en pruebas, Flutter lanzaba una aserción por falta de
   `Material` ancestro. Se corrigió con `Material` transparente; la prueba y la
   verificación manual pasan.
2. **Lints en prueba de notificaciones.** `prefer_const_declarations` y
   `unnecessary_const` en `push_notification_service_test.dart`. Corregido; el
   análisis queda limpio.
3. **Textos desactualizados en pruebas estructurales.** Los cambios PROD-01/02
   rompían aserciones de snapshot; se actualizaron las expectativas.

## 6. Verificación final

| Comando | Resultado |
|---|---|
| `dart format --output=none --set-exit-if-changed lib test` | 0 archivos por cambiar |
| `flutter analyze` | No issues found! |
| `flutter test --coverage` | 184/184 aprobadas |
| Cobertura | 60.85 % (LF 6071, LH 3694) |
| `flutter build apk --debug` | APK generado |
| `flutter build apk --profile` | APK generado |
| `flutter build apk --release` | Bloqueado por firma ausente |
| `flutter build appbundle --release` | Bloqueado por firma ausente |

## 7. Regresiones abiertas

No se observaron regresiones funcionales en los flujos ejecutados. Quedan
riesgos no verificados, no regresiones confirmadas:

- Flujos autenticados y datos reales (sin credenciales).
- Push FCM (sin configuración Firebase).
- API 35 completo (sin red saliente en el emulador).
- Release firmado (sin keystore).

## 8. Archivos modificados en el árbol de trabajo

```text
lib/core/network/api_client.dart
lib/core/widgets/live_status_card.dart
lib/features/auth/data/auth_remote_data_source.dart
lib/features/auth/data/auth_repository_impl.dart
lib/features/auth/presentation/screens/login_screen.dart
lib/features/profile/data/consentimientos_remote_data_source.dart
lib/features/profile/data/dispositivos_remote_data_source.dart
lib/features/profile/presentation/screens/edit_profile_screen.dart
lib/features/profile/presentation/screens/privacy_policy_screen.dart
lib/features/routes/data/azure_catalog_remote_data_source.dart
lib/features/routes/data/recomendaciones_remote_data_source.dart
lib/features/routes/presentation/screens/ai_trip_assistant_screen.dart
lib/features/splash/presentation/screens/splash_screen.dart
test/snapshot_structure_test.dart
test/widget_test.dart
```

Nuevos: `test/core/network/api_client_error_test.dart`, `test/features/auth/`,
`test/features/notifications/`, `test/features/profile/`,
`test/features/routes/*`, `test/features/ui/second_audit_screens_test.dart`,
`test/helpers/fake_http_adapter.dart`, `tool/osv_scan.ps1`.

---

## 9. Revisión de cierre — 2026-12-03

### 9.1 PROD-01/02/03 revalidados

| ID | Estado | Evidencia nueva |
|---|---|---|
| PROD-01 | Sin regresión | API 34 `api34_final/04_login.png`; API 35 `api35_final/03_login.png` |
| PROD-02 | Sin regresión | API 34 `api34_final/03_splash_or_login.png`; API 35 `api35_final/01_install_splash.png` |
| PROD-03 | Sin regresión | API 34 `api34_final/13_privacy_modal.png`; API 35 `api35_final/12_privacy_modal.png` |

### 9.2 Búsqueda de textos engañosos

Se revisó `lib/` para `tiempo real`, `rastreo`, `GPS`, `en vivo` y
`seguimiento`. Todas las apariciones son avisos o descargos de
responsabilidad, o describen el acelerómetro, no un rastreo de unidades:

- `live_status_card.dart`: “Sin rastreo GPS de unidades”.
- `privacy_policy_screen.dart`: restricción estricta de rastreo y sin
  seguimiento en segundo plano.
- `trip_in_progress_screen.dart`: “no es tiempo real” y “no hay datos en tiempo
  real de la unidad”.
- `stop_proximity_service.dart` y `explore_routes_screen.dart`: no se asume GPS
  de unidades.

No se encontró ningún texto que prometa rastreo GPS ni transporte en tiempo
real.

### 9.3 Verificación final ejecutada

| Comando | Resultado |
|---|---|
| `flutter pub get` | Correcto |
| `dart format --output=none --set-exit-if-changed lib test` | 0 cambios |
| `flutter analyze` | No issues found |
| `flutter test` | 184/184 |
| `flutter test --coverage` | 184/184, 60.85 % |
| `flutter build apk --release` | Bloqueado por firma incompleta (guard real) |

Salida real del guard de release:

```text
Firma Release incompleta. Define ANDROID_KEYSTORE_PATH,
ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS y ANDROID_KEY_PASSWORD,
o crea android/key.properties ...
BUILD FAILED
```

No se fabricó keystore ni se desactivó el guard.

### 9.4 Regresiones

No se observaron regresiones funcionales en los flujos ejecutados. Los flujos
autenticados, push, permisos runtime y release siguen **sin verificar**, no
“aprobados por omisión”.

### 9.5 Evidencia nueva de esta fase

- `evidence/api34_final/` — 27 capturas/UI dumps y logcat.
- `evidence/api35_final/` — 26 capturas/UI dumps y logcat.
- `evidence/flutter_test_final.txt`
- `evidence/flutter_test_coverage_final.txt`

No se modificaron Azure, Cosmos DB, `BusTrackDB_Import`, secretos ni workflows.
No se hizo commit, push ni publicación.
