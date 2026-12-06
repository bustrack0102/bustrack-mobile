# Diagramas — 11-mapa-de-consulta — Mapa de consulta

> Spec: `spec.md` · Plan: `plan.md`.

## 1. Flujo funcional

```mermaid
flowchart TD
  A[Pantalla principal Map-First] --> B[Buscador colapsado / Detalle API]
  B --> C[Marcadores y Polilíneas]
  C --> D["FlutterMap (AppMapView)"]
  D --> E[TileLayer OpenStreetMap]
  D --> F[Marcadores / Polilíneas / Atribución]
  G[OSRM opcional deshabilitado] -.-> C
```

## 2. Componentes

```mermaid
flowchart LR
  C[Cliente] --> A[Servicio]
  A --> D[(Datos)]
```

## 3. Secuencia

```mermaid
sequenceDiagram
  participant D as Dev
  participant C as CI
  D->>C: push
  C-->>D: lint + pruebas
```

## 4. Notas

Diagramas de proceso; no representan recursos desplegados.
