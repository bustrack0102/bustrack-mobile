# Plan técnico — 11-mapa-de-consulta — Mapa de consulta

> Spec: `spec.md` · Repositorio: BusTrack Mobile · Estado: En progreso.

## 1. Estrategia

Migrar la capa de presentación cartográfica (`lib/core/map/`) a `google_maps_flutter` conservando los modelos agnósticos del dominio (`GeoPoint`, `AppMapMarker`, `AppRoutePolyline`), inyectar la API Key de Google Maps de forma segura mediante `manifestPlaceholders` y minimizar los paneles superpuestos en la pantalla principal para priorizar la vista del mapa.

## 2. Arquitectura y componentes

- Stack objetivo: Flutter + Dart, arquitectura feature-first.
- Proveedor cartográfico: `google_maps_flutter` (Google Maps SDK).
- Componentes afectados: `lib/core/map/*`, `ExploreRoutesScreen`, `RouteDetailScreen`, `TripInProgressScreen`, `AdminRouteEditorScreen`, `DemoShellScreen`, `DemoMapScreen`, `DemoRouteDetailScreen`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`.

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
- La clave `GOOGLE_MAPS_API_KEY` nunca se hardcodea: se lee desde variable de entorno `GOOGLE_MAPS_API_KEY` o `android/local.properties` / `android/key.properties` hacia `manifestPlaceholders["googleMapsApiKey"]`.
- Ubicación opcional en primer plano con consentimiento explícito; sin rastreo GPS continuo.

## 5. Riesgos

- Confundir el estado actual con el objetivo.
- Dependencias con otros repositorios no documentadas.
- Ampliar el alcance sin spec aprobada.

## 6. Estrategia de pruebas

Pruebas unitarias y de contrato cuando exista código; revisión documental mientras la tarea sea propuesta.

## 7. Trazabilidad

Cada tarea de `task.md` referencia un requisito de `spec.md`; los diagramas viven en `chart.md`.
