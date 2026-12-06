# Integración de mapas y pantallas principales (Flutter)

> Fecha: 2026-12-05
> Estado: migrado a OpenStreetMap (`flutter_map`) sin claves de API, con vista principal map-first.

## 1. Decisión de proveedor

Se usa `flutter_map` sobre tiles de OpenStreetMap (OSM) porque:

- No requiere claves de API ni cuentas de facturación (no hay `GOOGLE_MAPS_API_KEY`).
- Permite mapa interactivo con zoom, paneo, marcadores y polilíneas propias de BusTrack.
- La app sigue consumiendo rutas, paradas y geometrías únicamente desde la API central de BusTrack (sin acceso directo a Cosmos DB).

La URL de tiles, el User-Agent y la atribución viven en `lib/core/map/map_config.dart` y son
configurables por `--dart-define` (sin cambiar código):

- `tileUrlTemplate` — por defecto `https://tile.openstreetmap.org/{z}/{x}/{y}.png`;
  se sobreescribe con `--dart-define=BTRK_TILE_URL=https://tiles.mi-proveedor/{z}/{x}/{y}.png`.
- `tileUserAgentPackageName` — por defecto `com.bustrackapp` (User-Agent identificable);
  se sobreescribe con `--dart-define=BTRK_TILE_USER_AGENT=com.midominio.app`.
- `tileAttribution` — por defecto `© OpenStreetMap contributors` (visible con
  `SimpleAttributionLayer`); se sobreescribe con
  `--dart-define=BTRK_TILE_ATTRIBUTION="© Mi Proveedor"`.
- `osmTileUrlTemplate`, `osmAttribution` y `tileUserAgentPackageName` conservan los valores por
  defecto de OSM para pruebas y compatibilidad.

> **Política de uso de OSM:** el servidor público de tiles es para tráfico moderado. Para un
> despliegue de producción con volumen alto debe configurarse un proveedor de tiles propio o
> comercial mediante `BTRK_TILE_URL` / `BTRK_TILE_ATTRIBUTION`.

## 2. Dependencias

| Paquete | Versión | Uso |
| --- | --- | --- |
| `flutter_map` | ^8.4.0 | Mapa interactivo OSM, marcadores, polilíneas y cámara. |
| `latlong2` | ^0.10.1 | Tipo `LatLng` usado por `flutter_map`. |
| `geolocator` | ^14.1.2 | Ubicación del usuario en primer plano, solo con consentimiento. |
| `dio` | ^5.7.0 | Cliente HTTP para la API central y OSRM opcional. |

## 3. Arquitectura reutilizable

```text
lib/core/map/
  models/geo_point.dart          # Coordenada propia (lat/lng) -> LatLng de latlong2
  models/app_map_marker.dart     # Marcador semántico (tipo, título, selección)
  models/app_route_polyline.dart # Polilínea de una ruta (+ isApproximate)
  map_config.dart                # Proveedor OSM, zoom, cobertura, demo y OSRM
  map_utils.dart                 # Distancias, formato y punto medio
  map_controller_service.dart    # Cámara FlutterMap: mover, zoom y ajustar a ruta
  location_service.dart          # Geolocalización y permisos de primer plano
  osrm_route_service.dart        # Geometría vial opcional (OSRM), deshabilitada por defecto
  map_view.dart                  # AppMapView (FlutterMap reutilizable)
```

`AppMapView` recibe marcadores, polilíneas, ubicación opcional, `tileProvider` y callbacks; las
pantallas no manipulan `MapController` directamente salvo a través de `MapControllerService`,
que expone `moveTo`, `fitPoints`, `zoomIn`, `zoomOut`, `centerOnPoints` y `dispose`.

## 4. Pantallas y vista principal Map-First

- `ExploreRoutesScreen` (pestaña inicial de `MainShellScreen`): inicia con el buscador colapsado
  (`_buildCollapsedSearchBar`) y el panel de resultados minimizado (`initialChildSize: 0.20`), de
  modo que el mapa ocupa prácticamente toda la pantalla desde el primer momento. Carga también
  destinos turísticos con coordenadas válidas desde `GET /api/v1/destinos`
  (`AppMapMarkerKind.touristDestination`), muestra hoja de detalle al seleccionarlos y soporta
  rutas personalizadas desde GPS hasta un punto marcado en el mapa.
- `DiscoverScreen`: al tocar un destino turístico con coordenadas válidas abre su ficha con vista
  previa de mapa.
- `RouteDetailScreen`, `TripInProgressScreen`, `AdminRouteEditorScreen` (con `onMapTap` para
  agregar paradas tocando el mapa), `DemoMapScreen` (primera pestaña de `DemoShellScreen`) y
  `DemoRouteDetailScreen` renderizan el mapa mediante `AppMapView` (`FlutterMap`).

## 5. Marcadores, polilíneas y honestidad del trazo

- Los marcadores y polilíneas se **deduplican por `id`** y se descartan puntos no utilizables
  (`GeoPoint.isUsable`) y el centinela `(0, 0)` antes de dibujar.
- El marcador de ubicación del usuario se dibuja como punto circular; el resto con icono.
- `AppRoutePolyline.isApproximate = true` dibuja la línea **punteada**
  (`StrokePattern.dashed`) para indicar que solo une paradas/puntos y **no** representa la
  geometría vial real verificada.

## 6. Cámara y navegación

- La vista general inicial encuadra la cobertura CDMX–Hidalgo con
  `CameraFit.bounds` (`defaultCenter = 19.98, -98.85`, esquinas `18.90, -100.00` /
  `21.05, -97.70`, zoom de referencia `8.0`).
- El ajuste a una ruta ocurre cuando el usuario la selecciona, busca o pulsa "Centrar ruta".
- Si el controlador aún no tiene viewport, `MapControllerService` guarda el movimiento como
  pendiente y lo aplica en `onMapReady`.

## 7. OSRM opcional (deshabilitado por defecto)

- `OsrmRouteService` obtiene geometría por red vial (perfil `driving`) desde un servidor OSRM.
- **No se usa para "fabricar" el recorrido de una ruta de autobús**: OSRM describe vialidades
  para automóvil, no el trazo operativo del bus.
- Está deshabilitado por defecto (`MapConfig.osrmEnabled == false`); solo se activa con
  `--dart-define=BTRK_OSRM_ENABLED=true` y opcionalmente
  `--dart-define=BTRK_OSRM_BASE_URL=https://mi-osrm`. Ante error o menos de 2 puntos devuelve
  lista vacía; nunca inventa coordenadas.

## 8. Consentimiento y privacidad

- La ubicación es opcional y solo en primer plano; sin rastreo GPS continuo ni segundo plano.
- Permisos declarados en `android/app/src/main/AndroidManifest.xml`:
  `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION` e `INTERNET`.
- Si el usuario niega el permiso, el mapa sigue funcionando con el centro por defecto.
- No se envían coordenadas a la API central.

## 9. Configuración Android (sin secretos)

- Se retiró la meta-data `com.google.android.geo.API_KEY` del `AndroidManifest.xml`.
- Se retiró `googleMapsApiKey` y el `manifestPlaceholder` de `android/app/build.gradle.kts`.
- `keys.properties.example` documenta que el mapa OSM no requiere clave y que OSRM es opcional vía
  `--dart-define`.
- `android/gradle.properties` define `kotlin.incremental=false` para evitar el fallo
  "Could not close incremental caches" en rutas con espacios/paréntesis (p. ej. `bustrack (2)`).

## 10. Datos de demostración (honestidad)

- `DemoRouteRepository` entrega rutas con `isDemo: true`.
- La UI muestra `DemoDataBadge` y `MapConfig.demoNotice`.
- No se simulan posiciones de autobuses ni ETA en tiempo real. Cuando no hay datos reales, la
  interfaz lo indica explícitamente.
- Las contribuciones se guardan solo en memoria local (`syncedWithApi: false`).
- La eliminación de cuenta reporta honestamente que el endpoint no está disponible.

## 11. Pruebas

```text
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze && flutter test
```

Cobertura de la capa de mapas:

- `test/core/map/flutter_map_integration_test.dart` (render, filtrado/dedup de marcadores y
  polilíneas, `MapConfig`, `GeoPoint`, `MapControllerService`, Explorar, Demo, editor de rutas).
- `test/core/map/custom_map_route_test.dart`, `test/explore_map_destination_test.dart`.
- `test/core/map/osrm_route_service_test.dart` (OSRM deshabilitado, error y parseo GeoJSON real).
- `test/core/map/map_config_test.dart`, `test/core/map/map_utils_test.dart`.
- En pruebas se inyecta `FakeTileProvider` (imagen transparente) mediante
  `test/flutter_test_config.dart` para evitar solicitudes de red a OSM.

## 12. Pendientes

- Sustituir `DemoRouteRepository` por un repositorio HTTP cuando exista el contrato oficial de rutas
  y paradas.
- Configurar el proveedor de tiles propio en el build de producción con
  `--dart-define=BTRK_TILE_URL=...` y `BTRK_TILE_ATTRIBUTION=...` (la app ya lo soporta; falta la
  decisión operativa del proveedor).
- Validar tiles reales de OSM en un dispositivo/emulador con red; la compilación de depuración ya
  se validó (`app-debug.apk`).
- Persistir historial y contribuciones de forma segura cuando se apruebe el almacenamiento.
