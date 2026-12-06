# Plan técnico — 17-rutas-uttt-seguimiento-gps — Rutas UTTT y seguimiento GPS

> Spec: `spec.md` · Repositorio: BusTrack Mobile · Estado: Implementado y validado.

## 1. Estrategia

Extender el dominio existente en lugar de duplicarlo. `TransportRoute` gana procedencia
explícita (`RouteSource`) y `requiresRating`; las rutas UTTT se construyen una sola vez
en `UtttCampus` y se sirven con un repositorio local de solo lectura. El seguimiento se
resuelve con una máquina de estados independiente del widget (`TripNavigationService`)
y las notificaciones con un servicio de deduplicación local. La UI existente
(`ExploreRoutesScreen`, `RouteCard`, `RouteDetailScreen`, `TripInProgressScreen`) se
adapta sin reemplazar la Vista DEMO.

## 2. Arquitectura y componentes

- Capa de dominio:
  - `RouteSource` (`api`, `offlineDemo`, `staticDemo`).
  - `TransportRoute.requiresRating` / `isStaticDemo`.
  - `TripNavigationService`, `TripAnnouncement`, `StopNavigationState`.
  - `RouteProgressCalculator` (proyección local, sin proveedor de mapas).
  - `NearestOriginDetector` (detección de origen con precisión GPS).
- Capa de datos:
  - `UtttCampus` (coordenadas y tres rutas en memoria).
  - `StaticDemoRouteRepository` (solo lectura, sin red).
- Presentación:
  - `ExploreRoutesScreen` (alternativas, atenuación, detección UTTT).
  - `RouteCard` (procedencia, paradas, demo estática).
  - `RouteDetailScreen` (calificación condicionada).
  - `TripInProgressScreen` (estados, progreso, avisos, finalizar).
- Notificaciones:
  - `LocalTripNotificationService` (deduplicación e historial de sesión).
  - `SystemTripNotificationService` (permiso, canal propio, publicación y
    cancelación en la bandeja del sistema).
- Ubicación continua:
  - `ContinuousLocationService` + `GeolocatorLocationService` con servicio en
    primer plano en Android.

## 3. Archivos y estructura

```text
lib/features/routes/domain/models/route_source.dart
lib/features/routes/domain/services/nearest_origin_detector.dart
lib/features/routes/data/static_demo/uttt_campus_data.dart
lib/features/routes/data/static_demo/static_demo_route_repository.dart
lib/features/trip/domain/route_progress.dart
lib/features/trip/domain/trip_navigation.dart
lib/features/notifications/data/local_trip_notification_service.dart
lib/features/notifications/data/system_trip_notification_service.dart
lib/core/map/location_service.dart
lib/features/trip/presentation/screens/trip_in_progress_screen.dart
lib/features/routes/presentation/screens/explore_routes_screen.dart
lib/features/routes/presentation/screens/route_detail_screen.dart
lib/features/routes/presentation/widgets/route_card.dart
```

## 4. Almacenamiento y no persistencia

- `UtttCampus.routes` es una lista `const`/`final` en memoria.
- `StaticDemoRouteRepository` no tiene cliente HTTP ni acceso a datos remotos.
- No se crean empresas, medios, rutas ni paradas en la API.
- El historial del viaje sigue siendo local en memoria (`JourneyHistoryService`).

## 5. Seguridad y privacidad

- Consentimiento explícito antes de iniciar el seguimiento GPS.
- Ubicación solo con un viaje activo y solo con autorización.
- Sin envío de la ubicación a la API.
- FCM existente intacto; las notificaciones del viaje usan un canal local
  independiente (`bustrack_trip_proximity`).
- Sin secretos nuevos ni cambios en configuración de Azure.
- No se solicita `ACCESS_BACKGROUND_LOCATION`; se usa el servicio en primer
  plano iniciado desde la pantalla visible.

## 6. Configuración de plataforma

- `android/app/build.gradle.kts`: desugaring habilitado y
  `desugar_jdk_libs:2.1.4` para `flutter_local_notifications`.
- `android/app/src/main/AndroidManifest.xml`: `FOREGROUND_SERVICE`,
  `FOREGROUND_SERVICE_LOCATION` y `POST_NOTIFICATIONS`; el servicio de
  geolocator se declara con `foregroundServiceType="location"`.
- iOS: sin proyecto `ios/`; no se puede configurar ni validar.
- Dependencia añadida: `flutter_local_notifications: 19.5.0` (solicitada).

## 7. Riesgos

- Confundir la demo estática con la Vista DEMO: mitigado con `RouteSource.staticDemo`
  y textos "DEMO ESTÁTICA".
- GPS impreciso que marque llegadas falsas: mitigado con tolerancia acotada y radio
  por parada.
- Rebote de estado por variaciones GPS: histéresis del 25 % y progreso monotónico.
- Duplicación de avisos: claves estables por estado y parada.
- Presentar distancias como verificadas: se declaran estimaciones y limitaciones.

## 8. Pruebas

- `test/features/routes/static_demo_route_repository_test.dart`: catálogo, coordenadas,
  búsqueda, alternativas, geometría aproximada, distancias y ausencia de calificación.
- `test/features/trip/trip_navigation_test.dart`: estados, avisos, deduplicación,
  progreso monotónico, desvío y tolerancia de precisión.
- `test/features/notifications/local_trip_notification_service_test.dart`: deduplicación
  y reset.
- `test/features/notifications/system_trip_notification_service_test.dart`: permiso
  único, títulos/cuerpos, no duplicados y cancelación al iniciar/finalizar.
- `test/features/trip/trip_notifications_flow_test.dart`: consentimiento, publicación
  de avisos del sistema sin duplicados y cancelación al finalizar en una ruta UTTT.
- `test/features/routes/explore_static_demo_utt_test.dart`: detección de Entrada UTTT
  por GPS, visualización y selección individual de las tres alternativas.
- `test/features/routes/route_detail_flow_test.dart`: inicio/fin de viaje con el nuevo
  botón "Finalizar viaje".
- Pruebas de integración (dispositivo): no ejecutadas, no hay dispositivo Android ni
  emulador conectado. Se sustituyen por las pruebas de widget anteriores.

## 9. Validación

```text
flutter analyze
flutter test
flutter build apk --debug
```

No se declara una prueba como superada sin ejecutarla.
