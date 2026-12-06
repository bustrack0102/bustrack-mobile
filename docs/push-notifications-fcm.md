# Notificaciones Push FCM y alertas de proximidad

> Estado: **código implementado, validación en dispositivo pendiente**. No se
> versionan credenciales ni `google-services.json`.

## 1. Arquitectura

- La app se registra contra la API existente:
  - `POST /api/v1/dispositivos` con `{ "tokenFcm": "...", "plataforma": "android" }`.
  - `GET /api/v1/dispositivos/mios`.
  - `DELETE /api/v1/dispositivos/{id}`.
- El token se obtiene con `firebase_messaging` después de iniciar sesión y se
  vuelve a registrar cuando Firebase lo rota (`onTokenRefresh`).
- En logout o eliminación de cuenta se llama `DELETE /dispositivos/{id}` y se
  elimina el token local. Si la red falla, la sesión local se limpia igual.
- La API envía con FCM HTTP v1 usando `Firebase:CredentialsJson`.
- Si FCM responde `UNREGISTERED` o `INVALID_ARGUMENT`, la API elimina el
  dispositivo para no reintentar contra un token muerto.

## 2. Configuración del cliente (Flutter)

La configuración se inyecta en compilación, sin archivos de secretos:

```bash
flutter build apk --debug \
  --dart-define=FIREBASE_API_KEY=... \
  --dart-define=FIREBASE_APP_ID=... \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=... \
  --dart-define=FIREBASE_PROJECT_ID=...
```

`FIREBASE_STORAGE_BUCKET` es opcional. Si faltan los cuatro valores mínimos, la
app arranca normalmente y `PushNotificationService.lastError` explica que el
Push está deshabilitado. No se inventan valores ni se usa un proyecto Firebase
ajeno.

`google-services.json` **no** se versiona. La app inicializa Firebase con
`FirebaseOptions` explícitas, por lo que no se aplica el plugin Gradle de Google
Services. Si el equipo decide usar el flujo estándar con `google-services.json`,
debe añadirse fuera del repositorio y aplicar el plugin correspondiente.

## 3. Configuración del backend

La API ya soporta FCM HTTP v1. En el entorno de Azure Container Apps debe existir
la variable/ secreto:

```
Firebase__CredentialsJson = { ...JSON de la cuenta de servicio... }
```

Sin esa variable, `PushNotificationService` usa el modo `SimulatedLocal` y **no
envía Push reales**. Esto es una degradación segura, no una confirmación de
entrega.

No se modificaron secretos ni la configuración de Azure en este cambio.

## 4. Permisos Android

`AndroidManifest.xml` declara `android.permission.POST_NOTIFICATIONS` (Android
13+). El permiso se solicita en runtime con
`FirebaseMessaging.requestPermission`. El acelerómetro no requiere permiso.

## 5. Comportamiento por estado de la app

| Estado | Comportamiento |
| --- | --- |
| Primer plano | `FirebaseMessaging.onMessage` emite el mensaje y `MainShellScreen` lo muestra como aviso dentro de la app. |
| Segundo plano | Android muestra la notificación del bloque `notification`. |
| App cerrada | Android muestra la notificación; al abrirla, `getInitialMessage`/`onMessageOpenedApp` entrega el mensaje y la app muestra el detalle. |
| Data-only en segundo plano | `_firebaseBackgroundHandler` es un no-op explícito. Las notificaciones locales del plugin se usan solo para avisos de viaje, no para mensajes data-only de FCM. Limitación documentada. |

## 6. Alertas de proximidad

`StopProximityService` compara la ubicación del **teléfono** con las coordenadas
reales de las paradas de la ruta:

- Radio de activación: 250 m.
- Una sola alerta por parada y recorrido (`alertedStopIds`).
- Muestra nombre real de la parada, distancia y tiempo caminando estimado
  (5 km/h).
- Si la ruta trae `nextArrivalMinutes`, lo etiqueta como **programado**, nunca
  como tiempo real.
- No asume GPS en las unidades del transporte.
- Solo se evalúa mientras la pantalla de viaje está visible (consulta cada 30 s).
  El viaje en curso usa además un flujo continuo con servicio en primer plano
  para seguir con la app en segundo plano; ver
  `docs/seguimiento-gps-notificaciones.md`.

## 7. Validación pendiente (bloqueante para cerrar la fase)

No se pudo validar en dispositivo físico porque no hay dispositivo Android
conectado ni credenciales Firebase en este entorno. Falta:

- [ ] Compilar con las cuatro `--dart-define` reales.
- [ ] Verificar recepción en primer plano, segundo plano y app cerrada.
- [ ] Verificar apertura desde la notificación.
- [ ] Verificar registro del token y asociación con el usuario.
- [ ] Verificar logout y rotación de token.
- [ ] Verificar que un token inválido se elimina en la API.
- [ ] Verificar alertas de proximidad con recorrido real.

Sin estas pruebas, la Fase 3 queda **parcial**, no completada.
