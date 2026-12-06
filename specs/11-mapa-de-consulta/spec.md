# 11-mapa-de-consulta — Mapa de consulta

> Repositorio: BusTrack Mobile · Estado: Implementado y validado (OpenStreetMap) · Fecha: 2026-12-05.

## 1. Objetivo

Mostrar rutas, paradas y destinos registrados en un mapa de consulta basado en OpenStreetMap (`flutter_map`), sin claves de API, priorizando el mapa a pantalla completa como vista principal al entrar a la app.

## 2. Contexto

Migrado de `google_maps_flutter` (Google Maps SDK) a `flutter_map` + `latlong2` (OpenStreetMap) con tiles públicos de OSM, User-Agent identificable y atribución visible. Elimina la dependencia de `GOOGLE_MAPS_API_KEY` y de secretos de mapas. Mantiene mapa interactivo de solo consulta, marcadores de paradas/destinos, trazado de ruta (sólido para geometría real y punteado para trazos aproximados), ubicación opcional del usuario en primer plano, buscador colapsable para priorizar el mapa y sin rastreo GPS continuo. Incluye OSRM opcional y deshabilitado por defecto para geometría vial, sin presentarla como trazo operativo del bus. Evidencia en `docs/map-integration.md`.

## 3. Alcance

**Incluye:**

- Mapa de solo consulta.
- Marcadores de paradas/destinos.
- Trazado de ruta registrada.

**No incluye:**

- Rastreo GPS en vivo.
- Navegación turn-by-turn.
- Ubicación continua en segundo plano.

## 4. Requisitos funcionales

1. Solo mostrar datos registrados.
2. Permisos de ubicación opcionales y mínimos.
3. Sin seguimiento en segundo plano.

## 5. Requisitos no funcionales

1. Documentación verificable y sin secretos.
2. Cambios incrementales y reversibles.
3. Trazabilidad tarea -> prueba -> evidencia.

## 6. Reglas de negocio

- Flutter/Dart es la tecnología objetivo; Kotlin/Compose queda como referencia funcional.
- La app consume únicamente la API central; no accede a Cosmos DB.
- La captura de acelerómetro requiere consentimiento explícito y revocable.

## 7. Criterios de aceptación

- [x] El mapa renderiza con OpenStreetMap (`flutter_map`) sin claves de API.
- [x] Marcadores y polilíneas se filtran por coordenadas válidas y se deduplican por `id`.
- [x] Los trazos sin geometría vial real se muestran punteados (`isApproximate`).
- [x] La vista inicial encuadra la cobertura CDMX–Hidalgo y el ajuste a ruta es por acción del usuario.
- [x] No se declara implementado lo que no existe en código o pruebas.
- [x] Los contratos consumidos o expuestos quedan documentados en `docs/map-integration.md`.
- [x] `Memoria.md` refleja el estado resultante.
- [x] `flutter analyze` sin incidencias y `flutter test` en verde; `flutter build apk --debug` correcto.

## 8. Dependencias

- `constitution.md`
- `docs/contratos-integracion.md`

## 9. Trazabilidad

- Plan: `plan.md` · Tareas: `task.md` · Diagramas: `chart.md`.
- Estado real: `../../Memoria.md`.
- Contratos: `../../docs/contratos-integracion.md`.

## Aprobación

- [x] Revisión de arquitectura móvil (Flutter/Kotlin) realizada — fecha: 2026-11-11
- [x] CHECKLIST_PR.md validado
- [x] Sin conflicto con constitution.md
