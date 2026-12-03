# Resultados E2E

- **Fecha:** 2026-12-03
- **Alcance:** autenticación real y notificaciones push.
- **Resultado global:** **BLOQUEADO**. No se crearon cuentas ni se usó
  infraestructura de producción fuera de consultas de solo lectura.

## 1. E2E de autenticación

### Estado

**BLOQUEADO.** No existe un entorno de pruebas aprovisionado y no se
proporcionaron credenciales de una cuenta de prueba.

### Requisitos exactos

| Requisito | Detalle |
|---|---|
| API de pruebas | Instancia independiente de producción, con base de datos de pruebas. |
| Base de datos | Vacía o con datos sintéticos; nunca `BusTrackDB_Import` ni datos personales reales. |
| Buzón controlado | Mailpit/MailHog o cuenta de pruebas para verificar correos y tokens. |
| Cuenta E2E | Provisionada previamente, con correo verificado y contraseña conocida. |
| Secretos | En variables de entorno del runner, fuera del repositorio. |
| Red | El runner/emulador debe alcanzar la API de pruebas. |

### Variables necesarias

| Variable | Obligatoria |
|---|---|
| `BUSTRACK_E2E_BASE_URL` | Sí |
| `BUSTRACK_E2E_EMAIL` | Sí |
| `BUSTRACK_E2E_PASSWORD` | Sí |
| `BUSTRACK_E2E_ALLOW_PRODUCTION` | No (`true` solo con autorización explícita) |
| `BUSTRACK_E2E_RECOVERY` | No (`true` para disparar recuperación) |

### Script preparado

`tool/auth_e2e_smoke.dart` valida:

1. `POST /api/v1/auth/login` → `accessToken` y `refreshToken`.
2. `GET /api/v1/usuarios/me` → 200 con el correo.
3. `POST /api/v1/auth/refresh` → renovación.
4. `POST /api/v1/auth/logout` → revocación.
5. Token revocado → 401.
6. Opcional: recuperación de contraseña.

No automatiza registro, verificación de correo, cambio de contraseña ni
eliminación de cuenta.

### Ejecución prevista

```powershell
$env:BUSTRACK_E2E_BASE_URL = "https://api.pruebas.example.internal"
$env:BUSTRACK_E2E_EMAIL = "cuenta.prueba@example.test"
$env:BUSTRACK_E2E_PASSWORD = "***"
dart run tool/auth_e2e_smoke.dart
```

Criterio de terminado: salida `AUTH E2E OK`, evidencia sin secretos y prueba
manual de persistencia de sesión, recuperación y logout.

### Lo que sí se verificó

- Login con credenciales inválidas contra la API real → error controlado
  (API 34, escenario 5).
- Manejo de error sin red → diálogo de error y recuperación posterior
  (API 34, escenarios 6 y 7).
- Validaciones locales de correo/contraseña (API 34 y API 35).

## 2. E2E de notificaciones push

### Estado

**BLOQUEADO.** El build auditado se compiló sin `--dart-define` de Firebase y
el repositorio no contiene `google-services.json`. Según
`lib/features/notifications/data/push_notification_service.dart`, si faltan
`FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID` y
`FIREBASE_PROJECT_ID`, el servicio queda `isConfigured=false` y no inicializa
FCM.

### Requisitos exactos

1. Proyecto Firebase **de pruebas** autorizado (no producción).
2. App Android registrada con el package `com.bustrackapp`.
3. Credenciales inyectadas en build:
   - `FIREBASE_API_KEY`
   - `FIREBASE_APP_ID`
   - `FIREBASE_MESSAGING_SENDER_ID`
   - `FIREBASE_PROJECT_ID`
   - `FIREBASE_STORAGE_BUCKET` (opcional)
4. Cuenta/servicio autorizado para enviar mensajes de prueba.
5. Dispositivo/emulador con Google Play Services y red saliente.

### Evidencia de bloqueo

- `Test-Path android/app/google-services.json` → `False`.
- Las variables `FIREBASE_*` no se pasaron en los builds debug/profile de esta
  auditoría.
- El permiso `POST_NOTIFICATIONS` está declarado en el manifest, pero no se
  solicitó en runtime durante los flujos probados (`granted=false`).

### Qué falta para aprobar

- Compilar con los `--dart-define` del proyecto de pruebas.
- Verificar `isConfigured=true` y token FCM.
- Enviar notificación desde consola/servicio de pruebas.
- Comprobar recepción en foreground, background y con app cerrada.
- Adjuntar token enmascarado, `messageId` y captura, sin secretos.

## 3. Conclusión

Ningún E2E autenticado ni de push se declara aprobado. Ambas fases quedan
**BLOQUEADAS** hasta que se aprovisionen el entorno y las credenciales
descritas. Los scripts y la documentación están listos para ejecutarse en
cuanto exista el entorno.

---

## 4. Revisión de cierre — 2026-12-03

### 4.1 Autenticación

Se revisó de nuevo `tool/auth_e2e_smoke.dart`. El script cubre login, `/usuarios/me`,
refresh, logout y rechazo posterior, pero **no puede ejecutarse**:

- No existen variables `BUSTRACK_E2E_BASE_URL`, `BUSTRACK_E2E_EMAIL` ni
  `BUSTRACK_E2E_PASSWORD`.
- No se proporcionó una cuenta de prueba no productiva.
- La API de Azure no acepta conexiones desde el host ni desde el emulador.

No se creó ninguna cuenta ni se enviaron credenciales. El escenario permanece
**BLOQUEADO**.

Además, el flujo solicitado “Registro → Verificación de correo → Login” no está
automatizado por el script actual; para ejecutarlo hace falta un buzón
controlado (Mailpit/MailHog o equivalente) y autorización expresa. Se documenta
como pendiente, no como aprobado.

### 4.2 Notificaciones push

- `android/app/google-services.json` no existe.
- No hay variables `FIREBASE_*` en el entorno.
- El APK auditado se compiló sin `--dart-define` de Firebase.
- `POST_NOTIFICATIONS` está declarado pero no concedido (`granted=false`).

Permanece **BLOQUEADO**. No se inventaron tokens, mensajes ni recepciones.

### 4.3 Requisitos mínimos para desbloquear

1. Entorno API de pruebas (no producción) con datos sintéticos.
2. Cuenta E2E con correo verificado y contraseña en variables de entorno.
3. Buzón controlado para verificación de correo.
4. Proyecto Firebase de pruebas con package `com.bustrackapp`.
5. Credenciales FCM inyectadas de forma segura (nunca versionadas).
6. Red que alcance la API de pruebas desde el runner/emulador.
