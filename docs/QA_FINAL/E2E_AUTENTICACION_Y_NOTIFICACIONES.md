# E2E de autenticación y notificaciones — BusTrack Mobile

- **Fecha:** 2026-12-03
- **Versión:** `1.1.3+9`
- **Commit actual:** `68e5d77` (base de auditoría `c7a1b3b`)
- **Estado global:** **BLOQUEADO** para autenticación y FCM
- **Resultado adicional:** smoke de API de solo lectura **APROBADO** (13/13)

## 1. Smoke de API de solo lectura

La API de auditoría estuvo alcanzable desde el host en esta sesión. Se ejecutó
un subconjunto **GET de solo lectura** de `tool/live_api_smoke.dart` (sin los
POST de recomendaciones/telemetría y sin credenciales) para verificar contratos
públicos:

| Comprobación | Resultado |
|---|---|
| `GET /health` | HTTP 200 |
| `GET /health/ready` | HTTP 200 |
| `GET /api/v1/empresas` | HTTP 200 |
| `GET /api/v1/rutas?pagina=1&tamanoPagina=100` | HTTP 200 |
| `GET /api/v1/rutas/{id}` | HTTP 200 |
| `GET /api/v1/rutas/{id}/paradas` | HTTP 200 |
| `GET /api/v1/rutas/{id}/geometria` | HTTP 200 |
| `GET /api/v1/paradas/autocompletar` | HTTP 200 |
| `GET /api/v1/paradas/cercanas` | HTTP 200 |
| `GET /api/v1/destinos/categorias` | HTTP 200 |
| `GET /api/v1/horarios/siguiente` | HTTP 200 |
| `GET /api/v1/catalogos/estado-actualizacion` | HTTP 200 |
| `GET /api/v1/viajes` sin JWT | HTTP 401 |

Resultado: **0 fallos**. Evidencia:
`docs/QA_FINAL/evidence/live_api_readonly_final.txt`.

Esto confirma que la API y los contratos públicos responden, pero **no**
valida login exitoso, sesión autenticada, refresh, logout ni datos privados.

## 2. E2E de autenticación

### Estado

**BLOQUEADO.** No se ejecutó. No existe un entorno de pruebas aprovisionado ni
una cuenta autorizada, y está prohibido crear usuarios en producción.

### Requisitos exactos

| Requisito | Detalle |
|---|---|
| API de pruebas | Instancia no productiva con base de datos de pruebas |
| Base de datos | Vacía o con datos sintéticos; nunca `BusTrackDB_Import` |
| Buzón controlado | Mailpit/MailHog o cuenta de pruebas para verificar correos |
| Cuenta E2E | Provisionada, con correo verificado y contraseña conocida |
| Secretos | Variables de entorno del runner, fuera del repositorio |
| Red | Runner/emulador con acceso a la API de pruebas |

### Variables necesarias

| Variable | Obligatoria |
|---|---|
| `BUSTRACK_E2E_BASE_URL` | Sí |
| `BUSTRACK_E2E_EMAIL` | Sí |
| `BUSTRACK_E2E_PASSWORD` | Sí |
| `BUSTRACK_E2E_ALLOW_PRODUCTION` | No (`true` solo con autorización expresa) |
| `BUSTRACK_E2E_RECOVERY` | No (`true` para disparar recuperación) |

En esta sesión **ninguna** de esas variables estaba definida. Tampoco se
proporcionó una cuenta de prueba.

### Cobertura del script existente

`tool/auth_e2e_smoke.dart` cubre login, `/api/v1/usuarios/me`, refresh, logout y
rechazo de token revocado. **No automatiza** registro, verificación de correo,
cambio de contraseña ni eliminación de cuenta. Un E2E completo de registro
requiere además un buzón controlado y autorización expresa.

### Lo que sí se verificó

- Validaciones locales de correo/contraseña (pruebas widget y capturas Android
  heredadas).
- Login con credenciales inválidas contra la API real en la sesión anterior
  (API 34, escenario 5).
- Manejo de error sin red y recuperación (API 34, escenarios 6 y 7).
- Contratos públicos GET contra la API actual (§1).

## 3. E2E de notificaciones push (FCM)

### Estado

**BLOQUEADO.** El build auditado se compiló sin configuración Firebase de
pruebas.

### Evidencia de bloqueo

| Comprobación | Resultado |
|---|---|
| `android/app/google-services.json` | No existe |
| Variables `FIREBASE_*` | Ausentes |
| `--dart-define` de Firebase en el build | No aplicados |
| Permiso `POST_NOTIFICATIONS` | Declarado en manifest, no concedido en runtime |

Según `lib/features/notifications/data/push_notification_service.dart`, si
faltan `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID` y
`FIREBASE_PROJECT_ID`, el servicio queda `isConfigured=false` y no inicializa
FCM.

### Requisitos exactos

1. Proyecto Firebase **de pruebas** autorizado (no producción).
2. App Android registrada con el package `com.bustrackapp`.
3. Credenciales inyectadas en build:
   `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`,
   `FIREBASE_PROJECT_ID` y, opcionalmente, `FIREBASE_STORAGE_BUCKET`.
4. Cuenta/servicio autorizado para enviar mensajes de prueba.
5. Dispositivo/emulador con Google Play Services y red saliente.
6. Conceder `POST_NOTIFICATIONS` en runtime (Android 13+).

### Criterio de terminado

- `isConfigured=true` y token FCM obtenido.
- Notificación recibida en foreground, background y app cerrada.
- Token enmascarado, `messageId` y captura adjuntos, sin secretos.

No se inventaron tokens, mensajes ni recepciones.

## 4. Conclusión

| Prueba | Estado |
|---|---|
| Smoke API de solo lectura | APROBADO (13/13) |
| Auth E2E | BLOQUEADO |
| Push FCM E2E | BLOQUEADO |

La alcanzabilidad actual de la API no sustituye el entorno de pruebas ni las
credenciales. Ningún E2E autenticado o de push se declara aprobado.
