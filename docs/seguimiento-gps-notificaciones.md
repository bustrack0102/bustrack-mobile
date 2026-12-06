# Seguimiento GPS y notificaciones de viaje — BusTrack Mobile

> Fecha: 2026-12-06. Alcance: Android. El repositorio no contiene proyecto iOS
> (`ios/` ausente), por lo que no se puede validar ni configurar ese destino.

## 1. Componentes

| Componente | Archivo | Función |
| --- | --- | --- |
| `ContinuousLocationService` | `lib/core/map/location_service.dart` | Contrato del flujo GPS continuo. |
| `GeolocatorLocationService` | `lib/core/map/location_service.dart` | Implementación con `geolocator` y servicio en primer plano. |
| `SystemTripNotificationService` | `lib/features/notifications/data/system_trip_notification_service.dart` | Solicita permiso, publica y cancela notificaciones del sistema. |
| `FlutterLocalTripNotificationChannel` | mismo archivo | Canal real `bustrack_trip_proximity` con `flutter_local_notifications`. |
| `LocalTripNotificationService` | `lib/features/notifications/data/local_trip_notification_service.dart` | Historial y deduplicación por viaje. |
| `TripInProgressScreen` | `lib/features/trip/presentation/screens/trip_in_progress_screen.dart` | Consentimiento, flujo GPS, avisos y finalización. |

## 2. Notificaciones del sistema

- Dependencia nueva: `flutter_local_notifications: 19.5.0`.
- Canal Android propio: `bustrack_trip_proximity` ("Avisos de viaje BusTrack").
- Títulos: `Próxima parada`, `Acercándote`, `En parada`, `Destino alcanzado`.
- Cuerpos: exactamente los cuatro mensajes solicitados.
- Deduplicación: `TripNavigationService` evita repetir la clave
  `estado:parada`; `SystemTripNotificationService` vuelve a verificar la clave
  y reutiliza el identificador numérico.
- Al iniciar y al finalizar el viaje se llama `cancelAll()`, por lo que no
  quedan avisos de viajes anteriores.
- Los SnackBar se conservan como complemento dentro de la app.
- FCM no se modifica: `PushNotificationService` y su canal remoto siguen
  intactos. El canal local es independiente.

### Permisos

- `POST_NOTIFICATIONS` (Android 13+): se solicita al aceptar el consentimiento
  de seguimiento mediante `requestNotificationsPermission()`.
- `FOREGROUND_SERVICE` y `FOREGROUND_SERVICE_LOCATION`: necesarios para el
  servicio de ubicación en primer plano.
- No se declara `ACCESS_BACKGROUND_LOCATION`; ver sección 3.
- Si el usuario rechaza las notificaciones, el viaje continúa y los avisos se
  muestran solo dentro de la app.

## 3. Seguimiento en segundo plano

Android:

- Se usa `Geolocator.getPositionStream` con `AndroidSettings` y
  `ForegroundNotificationConfig`, que arranca el servicio
  `GeolocatorLocationService` (`foregroundServiceType="location"`).
- El servicio se inicia desde la pantalla visible del viaje y muestra una
  notificación persistente ("BusTrack · viaje en curso").
- Permite seguir recibiendo ubicación al cambiar de aplicación o apagar la
  pantalla, dentro de las restricciones de Android.
- No requiere el permiso "Permitir todo el tiempo": el servicio en primer plano
  es la vía admitida.
- Android puede detener el proceso por batería o memoria. Si el proceso muere,
  el viaje no se reanuda automáticamente; al volver a abrir la app se inicia un
  viaje nuevo desde la pantalla de ruta.
- Publicar en Play Console requiere declarar el uso de servicio en primer plano
  de tipo ubicación. No se realizó ninguna publicación.

iOS:

- No existe carpeta `ios/` en este repositorio, por lo que no hay
  `Info.plist`, `AppDelegate` ni capacidades que configurar.
- El código incluye el permiso Darwin del plugin de notificaciones, pero el
  seguimiento en segundo plano de iOS **no está implementado ni probado**.
- Para habilitarlo haría falta crear el proyecto iOS, añadir
  `NSLocationWhenInUseUsageDescription`, `NSLocationAlwaysAndWhenInUseUsageDescription`,
  `UIBackgroundModes = location` y `AppleSettings(allowBackgroundLocationUpdates: true)`.

Privacidad:

- Consentimiento explícito antes de iniciar.
- Solo hay seguimiento con un viaje activo.
- Las coordenadas no se envían a la API ni a la base de datos.
- "Finalizar viaje" cancela el flujo, el temporizador de respaldo y las
  notificaciones.

## 4. Recuperación del estado

Mientras el proceso de la app siga vivo, el estado del viaje (progreso,
paradas y avisos) permanece en memoria al cambiar de aplicación. No se
persiste en disco; tras un cierre forzado no se reanuda el viaje anterior.

## 5. Validación

- `flutter analyze`: sin incidencias.
- `flutter test`: 432/432.
- `flutter build apk --debug`: correcto.
- Manifiesto fusionado: contiene `FOREGROUND_SERVICE`,
  `FOREGROUND_SERVICE_LOCATION`, `POST_NOTIFICATIONS` y el servicio
  `GeolocatorLocationService` con `foregroundServiceType="location"`; no
  contiene `ACCESS_BACKGROUND_LOCATION`.
- No hay dispositivo Android ni emulador conectado, por lo que no se pudo
  comprobar la bandeja del sistema ni el comportamiento real en segundo plano.
  Las pruebas automáticas usan un canal falso y verifican deduplicación,
  permiso y cancelación.
