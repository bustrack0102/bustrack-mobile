# Tareas — 11-mapa-de-consulta — Mapa de consulta

> Spec: `spec.md` · Plan: `plan.md` · Estado: Parcial.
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

- Mapas (`google_maps_flutter`).
- Marcadores, polilíneas, cámara y vista principal map-first.

**Archivos:** `lib/core/map/**`, `lib/features/routes/presentation/screens/explore_routes_screen.dart`, `lib/features/routes/presentation/screens/route_detail_screen.dart`, `lib/features/trip/presentation/screens/trip_in_progress_screen.dart`, `lib/features/routes/presentation/screens/admin_route_editor_screen.dart`, `lib/features/demo/presentation/screens/{demo_shell_screen.dart,demo_map_screen.dart,demo_route_detail_screen.dart}`

**Evidencia:** Migración completa de `flutter_map` a `google_maps_flutter` (Maps SDK) con API Key inyectada por Gradle (`manifestPlaceholders`), buscador colapsable en pantalla principal y mapas en todas las vistas de consulta/viaje/edición/demo.

**Terminado cuando:** existe evidencia verificable en código, prueba o documento.

### [-] T03. Definir pruebas

- Marcadores.
- Sin permiso.

**Archivos:** `test/core/map/map_utils_test.dart`, `test/features/routes/demo_route_repository_test.dart`

**Evidencia:** pruebas de distancias, coordenadas válidas y geometría de rutas demo. Falta prueba de widget para marcadores y para el flujo sin permiso de ubicación.

**Terminado cuando:** existe evidencia verificable en código, prueba o documento.

## Cierre

- [ ] Todas las tareas con evidencia.
- [x] `Memoria.md` actualizado.
- [x] Pruebas y gates ejecutados (`flutter analyze` y `flutter test`: 26 pruebas).
- [x] Sin afirmaciones de implementación no verificadas.
