# Informe técnico — Migración del sistema de mapas a OpenStreetMap (`flutter_map`)

> Repositorio: BusTrack Mobile · Fecha: 2026-12-05 · Versión: `1.1.4+11` (AAB release firmado)
> Autor: auditoría e implementación asistida por IA
> Documentos relacionados: `docs/map-integration.md`, `Memoria.md`, `specs/11-mapa-de-consulta/`

## 1. Resumen ejecutivo

Se migró la capa cartográfica de BusTrack de `google_maps_flutter` (Google Maps SDK con
`GOOGLE_MAPS_API_KEY`) a `flutter_map` + `latlong2` sobre tiles de OpenStreetMap, **sin claves de
API ni secretos**. Se conservó la API pública de `AppMapView` y `MapControllerService`, por lo que
todas las pantallas consumidoras mantienen su comportamiento. Se añadió trazado punteado para
geometrías aproximadas, deduplicación de marcadores/políneas y un servicio OSRM **opcional y
deshabilitado por defecto** que no se presenta como recorrido oficial del autobús.

Estado verificado: `flutter analyze` sin incidencias, `flutter test` **408/408**, `flutter build apk
--debug` correcto (`app-debug.apk`, ~157 MB). La app ya no requiere ninguna clave de mapas para
compilar ni para renderizar en un dispositivo con red.

## 2. Objetivo y alcance

- **Objetivo:** visualizar rutas, paradas y destinos registrados en un mapa de consulta, con el mapa
  como vista principal, sin depender de una API key de Google, preservando funcionalidad y UI.
- **Incluye:** mapa interactivo de solo consulta, marcadores, polilíneas, cámara (centrar/zoom/ajustar),
  ubicación opcional en primer plano, buscador colapsable, destinos y ruta personalizada.
- **No incluye:** rastreo GPS en vivo, navegación turn-by-turn ni ubicación continua en segundo plano.

## 3. Estado inicial y problema detectado

- La implementación previa usaba `google_maps_flutter` con `GOOGLE_MAPS_API_KEY` inyectada por
  Gradle. Sin clave válida el mapa quedaba en lienzo vacío en dispositivo físico, y la clave
  introducía dependencia de una cuenta de facturación y de configuración de secretos.
- La especificación `specs/11-mapa-de-consulta/` y `docs/map-integration.md` describían Google Maps,
  por lo que no reflejaban el objetivo sin claves.

## 4. Decisión de arquitectura

- **Proveedor:** `flutter_map` (^8.4.0) + `latlong2` (^0.10.1) sobre OpenStreetMap.
- **Tiles:** `https://tile.openstreetmap.org/{z}/{x}/{y}.png` con User-Agent identificable
  (`com.bustrackapp`) y atribución visible (`© OpenStreetMap contributors`).
- **Configurabilidad:** URL, User-Agent y atribución se pueden apuntar a un proveedor propio o
  comercial sin tocar código mediante `--dart-define=BTRK_TILE_URL`,
  `BTRK_TILE_USER_AGENT` y `BTRK_TILE_ATTRIBUTION`.
- **Compatibilidad:** se mantienen las firmas públicas de `AppMapView` y `MapControllerService`; las
  pantallas no se reescribieron.
- **Honestidad del trazo:** la geometría real de la API se dibuja sólida; los trazos que solo unen
  paradas/puntos se dibujan punteados (`isApproximate`). OSRM (red vial para automóvil) no se usa para
  "fabricar" el recorrido del bus.

## 5. Dependencias

| Paquete | Versión | Uso |
| --- | --- | --- |
| `flutter_map` | ^8.4.0 | Mapa OSM interactivo. |
| `latlong2` | ^0.10.1 | `LatLng` usado por `flutter_map`. |
| `geolocator` | ^14.1.2 | Ubicación en primer plano (con consentimiento). |
| `dio` | ^5.7.0 | API central y OSRM opcional. |

Se retiró `google_maps_flutter` de `pubspec.yaml`.

## 6. Componentes de la capa de mapas

```text
lib/core/map/
  models/geo_point.dart          # lat/lng + validación + conversión a LatLng
  models/app_map_marker.dart     # marcador semántico (origin, stop, destination, ...)
  models/app_route_polyline.dart # polilínea + isApproximate
  map_config.dart                # OSM, zoom, cobertura, demo y OSRM
  map_utils.dart                 # distancias, formato y punto medio
  map_controller_service.dart    # cámara: moveTo/fitPoints/zoom/centerOnPoints
  location_service.dart          # geolocalización y permisos
  osrm_route_service.dart        # geometría vial opcional (deshabilitada)
  map_view.dart                  # AppMapView -> FlutterMap
```

## 7. Modelo geográfico y validación

- `GeoPoint` usa `latlong2` internamente y expone `isValid`, `isUsable`, `toLatLng` y `fromLatLng`.
- Se descartan coordenadas fuera de rango y el centinela `(0, 0)` antes de dibujar.
- `AppRoutePolyline.hasValidPoints` exige al menos dos puntos utilizables.

## 8. Integración con la API central

- Se mantiene el consumo de `/api/v1/rutas`, `/api/v1/rutas/{id}`, `/api/v1/paradas/cercanas` y
  `/api/v1/destinos`.
- La app no accede a Cosmos DB ni cambia contratos; el mapa solo pinta datos recibidos.

## 9. Marcadores y polilíneas

- Deduplicación por `id` y filtrado de puntos inválidos en `AppMapView`.
- Marcador de ubicación del usuario circular; el resto con icono y color por tipo.
- Trazo sólido con borde para geometría real; trazo punteado (`StrokePattern.dashed`) cuando
  `isApproximate = true`.

## 10. Cámara y control del mapa

- `MapControllerService` envuelve `MapController`: `moveTo`, `fitPoints`, `zoomIn`, `zoomOut`,
  `centerOnPoints`, `markReady`, `updateCameraPosition`, `dispose`.
- Movimientos solicitados antes de `onMapReady` se guardan como pendientes y se aplican al estar listo.
- Vista inicial con `CameraFit.bounds` sobre CDMX–Hidalgo; el ajuste a una ruta ocurre por acción del
  usuario (selección, búsqueda o "Centrar ruta").

## 11. OSRM opcional

- `OsrmRouteService` consulta `/route/v1/driving/...` con `geometries=geojson`.
- Deshabilitado por defecto (`BTRK_OSRM_ENABLED=false`). Configurable con
  `--dart-define=BTRK_OSRM_ENABLED=true` y `--dart-define=BTRK_OSRM_BASE_URL=...`.
- Ante error, bandera desactivada o menos de 2 puntos devuelve lista vacía; nunca inventa coordenadas.

## 12. Privacidad y permisos

- Ubicación opcional y solo en primer plano; sin rastreo continuo ni segundo plano.
- Permisos: `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION`, `INTERNET`.
- Si se niega el permiso, el mapa funciona con el centro por defecto; no se envían coordenadas a la API.

## 13. Limpieza de configuración Android

- Retirada la meta-data `com.google.android.geo.API_KEY` de `AndroidManifest.xml`.
- Retirados `googleMapsApiKey` y el `manifestPlaceholder` de `android/app/build.gradle.kts`.
- `keys.properties.example` actualizado: OSM no requiere clave; OSRM es opcional vía `--dart-define`.
- `android/gradle.properties` añade `kotlin.incremental=false` como mitigación del error
  "Could not close incremental caches" en rutas con espacios/paréntesis.

## 14. Pruebas y validación

| Gate | Comando | Resultado |
| --- | --- | --- |
| Dependencias | `flutter pub get` | OK |
| Formato | `dart format --output=none --set-exit-if-changed .` | OK |
| Análisis | `flutter analyze --no-fatal-infos` | 0 incidencias |
| Pruebas | `flutter test` | 408/408 |
| Build Android | `flutter build apk --debug` | OK (`app-debug.apk`, ~157 MB) |
| Build release | `flutter build appbundle --release` | OK (`app-release.aab`, 53.3 MB, firmado) |
| Firma | `jarsigner -verify app-release.aab` | OK (exit 0, `CN=XimenaGarcia, ...`) |

- Pruebas nuevas/actualizadas: `flutter_map_integration_test.dart`, `custom_map_route_test.dart`,
  `osrm_route_service_test.dart`, `explore_map_destination_test.dart`, `map_config_test.dart`,
  `map_utils_test.dart`.
- `test/flutter_test_config.dart` inyecta `FakeTileProvider` (imagen transparente) para evitar red.

## 15. Clasificación final, riesgos y pendientes

### CORREGIDO Y VALIDADO
- Migración completa a `flutter_map` + OSM sin claves de API.
- Marcadores/polilíneas con filtrado, deduplicación y trazo punteado para geometrías aproximadas.
- Cámara, vista inicial CDMX–Hidalgo y ajuste por acción del usuario.
- Eliminación de la API key y del `manifestPlaceholder` de Google.
- `flutter analyze` limpio, `flutter test` 408/408, `flutter build apk --debug` correcto.
- **AAB release firmado:** Upload Key local creada fuera del repositorio, `android/key.properties`
  gitignored y `flutter build appbundle --release` correcto (53.3 MB, `jarsigner -verify` exit 0).
- **cmdline-tools** instalado en el Android SDK para que Flutter verifique el stripping de símbolos.

### CORREGIDO CON CONFIGURACIÓN PENDIENTE
- **Tiles en dispositivo real:** requiere red; validar render de OSM en un dispositivo/emulador
  (no hay dispositivo conectado; solo un AVD de Wear OS).
- **Producción de alto tráfico:** la app ya acepta un proveedor propio/comercial por
  `--dart-define` (`BTRK_TILE_URL` / `BTRK_TILE_USER_AGENT` / `BTRK_TILE_ATTRIBUTION`); falta la
  decisión operativa del proveedor y sus credenciales.
- **CI/Play:** registrar los secrets de firma (`ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD`, `ANDROID_KEY_ALIAS`) y respaldar la keystore.
- **OSRM:** deshabilitado por defecto; si se habilita, apuntar a una instancia propia y señalar su
  naturaleza vial (no es el trazo oficial del bus).

### NO CORREGIDO (fuera de alcance, por diseño)
- Rastreo GPS en vivo, navegación turn-by-turn y ubicación continua en segundo plano: no forman parte
  del alcance del mapa de consulta.

### Riesgos
- Dependencia de la política de uso del servidor público de tiles de OSM.
- Diferencias de redondeo/cobertura entre proveedores de tiles si se cambia de servidor.
- El fallo de cachés incrementales de Kotlin se mitiga con `kotlin.incremental=false` (builds algo
  más lentos) en entornos con rutas que contienen espacios/paréntesis.

### Gestión de disco durante la validación
- C: estaba lleno; se fijó `GRADLE_USER_HOME=D:\gradle-home` a nivel de usuario para no saturar C:.
- Tras verificar el APK se limpió la caché de Gradle en D: (se repuebla en el siguiente build).
- Se liberaron restos antiguos de opencode en `C:\Users\dp869\AppData\Local\Temp\opencode`.
