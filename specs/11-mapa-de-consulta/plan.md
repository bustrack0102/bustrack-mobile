# Plan técnico — 11-mapa-de-consulta — Mapa de consulta

> Spec: `spec.md` · Repositorio: BusTrack Mobile · Estado: En progreso.

## 1. Estrategia

Migrar la capa de presentación cartográfica (`lib/core/map/`) a `flutter_map` + `latlong2` sobre OpenStreetMap conservando los modelos agnósticos del dominio (`GeoPoint`, `AppMapMarker`, `AppRoutePolyline`) y la API pública de `AppMapView`/`MapControllerService`, eliminar cualquier clave de API de mapas y minimizar los paneles superpuestos en la pantalla principal para priorizar la vista del mapa.

## 2. Arquitectura y componentes

- Stack objetivo: Flutter + Dart, arquitectura feature-first.
- Proveedor cartográfico: `flutter_map` (OpenStreetMap), sin claves de API.
- Enrutamiento vial complementario opcional: OSRM (`OsrmRouteService`), deshabilitado por defecto.
- Componentes afectados: `lib/core/map/*`, `ExploreRoutesScreen`, `RouteDetailScreen`, `TripInProgressScreen`, `AdminRouteEditorScreen`, `DemoShellScreen`, `DemoMapScreen`, `DemoRouteDetailScreen`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `android/gradle.properties`.

## 3. Archivos y estructura

```text
lib/core/map/
  map_config.dart
  map_controller_service.dart
  map_view.dart
  models/geo_point.dart
```

## 4. Seguridad

- Almacenamiento seguro de tokens, TLS, cero secretos en el repositorio.
- OpenStreetMap no requiere clave: la URL de tiles, el User-Agent y la atribución son constantes en `MapConfig`, sin secretos.
- El servidor público de tiles de OSM se usa con User-Agent identificable y atribución visible; para producción de alto tráfico se recomienda un proveedor de tiles propio.
- OSRM está deshabilitado por defecto y configurable por `--dart-define`; su geometría vial no se presenta como recorrido oficial del autobús.
- Ubicación opcional en primer plano con consentimiento explícito; sin rastreo GPS continuo.

## 5. Riesgos

- Confundir el estado actual con el objetivo.
- Dependencias con otros repositorios no documentadas.
- Ampliar el alcance sin spec aprobada.
- Dependencia de la política de uso del servidor público de tiles de OSM en producción.
- Fallo de cachés incrementales de Kotlin en rutas con espacios/paréntesis; mitigado con
  `kotlin.incremental=false` en `android/gradle.properties`.

## 6. Estrategia de pruebas

- Unitarias/widget de la capa de mapas con `FakeTileProvider` (sin red): render de `FlutterMap`,
  filtrado/deduplicación de marcadores y polilíneas, `GeoPoint`, `MapConfig`,
  `MapControllerService`, OSRM (deshabilitado, error y parseo GeoJSON).
- Pruebas de pantallas Explorar/Demo/editor de rutas y destino personalizado.
- Gates: `dart format`, `flutter analyze`, `flutter test`, `flutter build apk --debug`.

## 7. Trazabilidad

Cada tarea de `task.md` referencia un requisito de `spec.md`; los diagramas viven en `chart.md`.
