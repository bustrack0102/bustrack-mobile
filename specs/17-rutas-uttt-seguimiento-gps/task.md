# Tareas — 17-rutas-uttt-seguimiento-gps — Rutas UTTT y seguimiento GPS

> Spec: `spec.md` · Plan: `plan.md` · Estado: Implementado y validado.
> Marcar solo con evidencia. No marcar por documentar.

## Dependencias

1. T01 antes de T02
2. T02 antes de T03
3. T03 antes de T04
4. T04 antes de T05
5. T05 antes de T06

## Actividades

### [x] T01. Modelo de procedencia y calificación

- Agregar `RouteSource` y `requiresRating` a `TransportRoute`.
- Añadir `proximityRadiusMeters` a `RouteStop`.
- Exponer precisión GPS en `UserLocationResult`.

**Archivos:** `lib/features/routes/domain/models/route_source.dart`,
`lib/features/routes/domain/models/transport_route.dart`,
`lib/features/routes/domain/models/route_stop.dart`,
`lib/core/map/location_service.dart`

**Evidencia:** modelo compila y las rutas existentes conservan `source = api` y
`requiresRating = true` por defecto.

**Terminado cuando:** `flutter analyze` sin incidencias.

### [x] T02. Catálogo estático UTTT

- Definir los ocho puntos publicados del campus.
- Construir las tres rutas peatonales en memoria.
- Implementar repositorio local sin red.

**Archivos:** `lib/features/routes/data/static_demo/uttt_campus_data.dart`,
`lib/features/routes/data/static_demo/static_demo_route_repository.dart`

**Evidencia:** `static_demo_route_repository_test.dart` verifica tres rutas,
coordenadas, paradas ordenadas y ausencia de campos de API.

**Terminado cuando:** las rutas existen solo en memoria y las pruebas pasan.

### [x] T03. Progreso y máquina de estados

- Calcular proyección, progreso y distancia restante.
- Implementar estados, histéresis, desvío y avisos deduplicados.

**Archivos:** `lib/features/trip/domain/route_progress.dart`,
`lib/features/trip/domain/trip_navigation.dart`

**Evidencia:** `trip_navigation_test.dart` cubre próxima parada, acercamiento, llegada,
destino, no duplicados, progreso monotónico, desvío y precisión.

**Terminado cuando:** las pruebas de dominio pasan.

### [x] T04. Notificaciones locales y detección de origen

- Servicio de notificaciones locales con deduplicación y reset.
- Detector de origen por nombre/proximidad.

**Archivos:** `lib/features/notifications/data/local_trip_notification_service.dart`,
`lib/features/routes/domain/services/nearest_origin_detector.dart`

**Evidencia:** prueba de deduplicación/reset; detector integrado en el catálogo estático.

**Terminado cuando:** no se repite un aviso ni se detecta un origen fuera de radio.

### [x] T05. Integración de UI

- Mostrar y atenuar alternativas en `ExploreRoutesScreen`.
- Detección automática de Entrada UTTT por GPS.
- Estados, progreso y avisos en `TripInProgressScreen`.
- Calificación condicionada en `RouteDetailScreen`.
- Botón "Finalizar viaje" con limpieza de estado.

**Archivos:** pantallas y `RouteCard` citadas en `plan.md`.

**Evidencia:** `explore_static_demo_utt_test.dart` y `route_detail_flow_test.dart`.

**Terminado cuando:** la UI muestra la información y los flujos pasan.

### [x] T06. Validación y documentación

- Ejecutar `flutter analyze` y `flutter test`.
- Registrar el estado en `Memoria.md`.
- Declarar limitaciones de geometría y notificaciones.

**Archivos:** `Memoria.md`, `specs/17-rutas-uttt-seguimiento-gps/*`

**Evidencia:** salida real de los comandos en el informe de entrega.

**Terminado cuando:** no quedan fallos de análisis ni pruebas y la memoria refleja el
cambio.
