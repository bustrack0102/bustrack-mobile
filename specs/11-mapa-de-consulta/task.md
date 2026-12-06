# Tareas — 11-mapa-de-consulta — Mapa de consulta

> Spec: `spec.md` · Plan: `plan.md` · Estado: Implementado y validado.
> Marcar solo con evidencia. No marcar por documentar.

## Dependencias

1. T01 antes de T02
2. T02 antes de T03

## Actividades

### [x] T01. Definir alcance del mapa

- Datos.
- Permisos.
- Límites.

**Archivos:** `lib/core/map/map_config.dart`, `android/app/src/main/AndroidManifest.xml`, `docs/map-integration.md`

**Evidencia:** alcance de solo consulta, permisos de ubicación en primer plano y límites documentados; sin rastreo en vivo ni segundo plano.

**Terminado cuando:** existe evidencia verificable en código, prueba o documento.

### [x] T02. Definir integración

- Mapas (`flutter_map` / OpenStreetMap, sin claves).
- Marcadores, polilíneas, cámara y vista principal map-first.
- OSRM opcional y deshabilitado por defecto.

**Archivos:** `lib/core/map/**`, `lib/features/routes/presentation/screens/explore_routes_screen.dart`, `lib/features/routes/presentation/screens/route_detail_screen.dart`, `lib/features/trip/presentation/screens/trip_in_progress_screen.dart`, `lib/features/routes/presentation/screens/admin_route_editor_screen.dart`, `lib/features/demo/presentation/screens/{demo_shell_screen.dart,demo_map_screen.dart,demo_route_detail_screen.dart}`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `android/gradle.properties`

**Evidencia:** Migración completa de `google_maps_flutter` a `flutter_map` + `latlong2` (OpenStreetMap) con User-Agent y atribución de OSM, sin `GOOGLE_MAPS_API_KEY`; eliminación de la meta-data y del `manifestPlaceholder` de Google; `AppRoutePolyline.isApproximate` para trazos no viales (punteados); `OsrmRouteService` opcional deshabilitado por defecto; buscador colapsable y mapas en todas las vistas de consulta/viaje/edición/demo.

**Terminado cuando:** existe evidencia verificable en código, prueba o documento.

### [x] T03. Definir pruebas

- Marcadores y polilíneas (filtrado/dedup).
- OSRM deshabilitado/error/parseo.
- Pantallas Explorar/Demo/editor y destino personalizado.

**Archivos:** `test/core/map/flutter_map_integration_test.dart`, `test/core/map/custom_map_route_test.dart`, `test/explore_map_destination_test.dart`, `test/core/map/osrm_route_service_test.dart`, `test/core/map/map_config_test.dart`, `test/core/map/map_utils_test.dart`, `test/flutter_test_config.dart`, `test/helpers/fake_tile_provider.dart`

**Evidencia:** `flutter test` 406/406; `FakeTileProvider` inyectado globalmente en pruebas para evitar red; `flutter analyze` sin incidencias y `flutter build apk --debug` correcto.

**Terminado cuando:** existe evidencia verificable en código, prueba o documento.

## Cierre

- [x] Todas las tareas con evidencia.
- [x] `Memoria.md` actualizado.
- [x] Gates ejecutados (`flutter analyze` 0 incidencias, `flutter test` 406/406, `flutter build apk --debug` correcto).
- [x] Sin afirmaciones de implementación no verificadas.
