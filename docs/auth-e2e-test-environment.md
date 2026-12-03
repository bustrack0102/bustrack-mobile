# Entorno controlado para E2E de autenticación

> Estado: **pendiente de aprovisionamiento**. No existe un entorno de pruebas
> dedicado en este repositorio. Por eso el E2E de autenticación **no** se ha
> ejecutado y no se han creado usuarios ficticios en producción.

## 1. Por qué no se ejecuta contra producción

El flujo de autenticación crea cuentas, envía correos y revoca sesiones. La regla
del proyecto prohíbe crear usuarios ficticios en `BusTrackDB_Import` o en la
base de producción. Además, un E2E que registra cuentas contamina el catálogo y
las métricas reales.

## 2. Requisitos del entorno de pruebas

| Requisito | Detalle |
| --- | --- |
| API desplegada | Instancia independiente de la de producción, con su propia base de datos de pruebas (nunca `BusTrackDB_Import`). |
| Base de datos | Vacía o con datos sintéticos; sin datos personales reales. |
| Correo | Buzón controlado (p. ej. Mailpit, MailHog o una cuenta de pruebas) para verificar envío y tokens. |
| Cuenta E2E | Una cuenta ya provisionada, con correo verificado y contraseña conocida por el responsable. No se crea desde el script. |
| Secretos | Variables de entorno del runner/CI, nunca en el repositorio. |
| Firebase | Opcional para este E2E; no es necesario para login/perfil/refresh/logout. |
| Red | El runner debe poder alcanzar la API de pruebas. |

## 3. Variables de entorno

| Variable | Obligatoria | Descripción |
| --- | --- | --- |
| `BUSTRACK_E2E_BASE_URL` | Sí | URL del entorno de pruebas, sin `/` final. |
| `BUSTRACK_E2E_EMAIL` | Sí | Correo de la cuenta de pruebas. |
| `BUSTRACK_E2E_PASSWORD` | Sí | Contraseña de la cuenta de pruebas. |
| `BUSTRACK_E2E_ALLOW_PRODUCTION` | No | Solo `true` si el responsable autoriza usar una cuenta **real** en producción. Por defecto el script bloquea el host de producción. |
| `BUSTRACK_E2E_RECOVERY` | No | `true` para probar el envío de recuperación de contraseña. |

## 4. Cobertura del script

`tool/auth_e2e_smoke.dart` valida, sin crear ni borrar cuentas:

1. `POST /api/v1/auth/login` devuelve `accessToken` y `refreshToken`.
2. `GET /api/v1/usuarios/me` responde 200 con el correo de la cuenta.
3. `POST /api/v1/auth/refresh` renueva la sesión.
4. `POST /api/v1/auth/logout` revoca la sesión.
5. El access token deja de ser aceptado después del logout (401).
6. Opcionalmente, `POST /api/v1/auth/recuperar-password` acepta la solicitud.

Lo que **no** automatiza:

- Registro de cuenta (requiere provisión controlada y limpieza posterior).
- Verificación de correo (no existe endpoint público en la API actual; se valida por el buzón controlado).
- Cambio de contraseña con token (requiere leer el buzón; se hace manualmente).
- Eliminación de cuenta.

## 5. Ejecución

```bash
export BUSTRACK_E2E_BASE_URL="https://api.pruebas.example.internal"
export BUSTRACK_E2E_EMAIL="cuenta.prueba@example.test"
export BUSTRACK_E2E_PASSWORD="***"
dart run tool/auth_e2e_smoke.dart
```

En PowerShell:

```powershell
$env:BUSTRACK_E2E_BASE_URL = "https://api.pruebas.example.internal"
$env:BUSTRACK_E2E_EMAIL = "cuenta.prueba@example.test"
$env:BUSTRACK_E2E_PASSWORD = "***"
dart run tool/auth_e2e_smoke.dart
```

## 6. Criterio de terminado

- [ ] Entorno de pruebas desplegado con base independiente.
- [ ] Cuenta E2E provisionada y correo verificado.
- [ ] `dart run tool/auth_e2e_smoke.dart` termina con `AUTH E2E OK`.
- [ ] Evidencia adjunta al informe (salida del script, sin secretos).
- [ ] Prueba manual de persistencia de sesión, recuperación y logout en la app.

Mientras estos puntos no se cumplan, la Fase 4 permanece **bloqueada**, no
"completada".
