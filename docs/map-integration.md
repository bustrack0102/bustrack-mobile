# Integración de mapas y pantallas principales (Flutter)

> Fecha: 2026-12-04
> Estado: migrado a Google Maps (`google_maps_flutter`) con vista principal map-first.

## 1. Decisión de proveedor

Se usa `google_maps_flutter` (Google Maps SDK) porque:

- Permite mapa nativo de Google Maps con zoom, paneo, marcadores, polilíneas y controles propios de BusTrack.
- La API Key de Android se inyecta de forma segura vía Gradle (`GOOGLE_MAPS_API_KEY` en variables de entorno o `android/local.properties` / `android/key.properties`), sin almacenar secretos en el repositorio.
- La app sigue consumiendo rutas, paradas y geometrías únicamente desde la API central de BusTrack (sin acceso directo a Cosmos DB).

Configuración central en `lib/core/map/map_config.dart`:

- Proveedor: `MapProvider.googleMaps`.
- Vista general inicial de la zona de cobertura CDMX e Hidalgo
  (`defaultCenter = 19.98, -98.85`, `defaultZoom = 8.0`).
- `coverageSouthWest = 18.90, -100.00` y
  `coverageNorthEast = 21.05, -97.70`, usados para encuadrar ambas regiones al abrir la pantalla Explorar.
- `demoNotice`: texto reutilizable que aclara que los datos mostrados en modo demo son de demostración.

## 2. Dependencias

| Paquete | Versión | Uso |
| --- | --- | --- |
| `google_maps_flutter` | ^2.20.1 | Mapa interactivo Google Maps, marcadores, polilíneas y cámara. |
| `geolocator` | ^14.1.2 | Ubicación del usuario en primer plano, solo con consentimiento. |

## 3. Arquitectura reutilizable

```text
lib/core/map/
  models/geo_point.dart          # Coordenada propia convertida a Google Maps LatLng
  models/app_map_marker.dart     # Marcador semántico (tipo, título, selección)
  models/app_route_polyline.dart # Polilínea de una ruta
  map_config.dart                # Proveedor Google Maps, zoom, cobertura y aviso demo
  map_utils.dart                 # Distancias, formato y punto medio
  map_controller_service.dart    # Cámara GoogleMapController: mover, zoom y ajustar a ruta
  location_service.dart          # Geolocalización y permisos de primer plano
  map_view.dart                  # AppMapView (GoogleMap reutilizable)
```

`AppMapView` recibe marcadores, polilíneas, ubicación opcional y callbacks; las
pantallas no manipulan `GoogleMapController` directamente salvo a través de
`MapControllerService`.

## 4. Pantallas y vista principal Map-First

- `ExploreRoutesScreen` (pestaña inicial de `MainShellScreen`): inicia con el buscador colapsado (`_buildCollapsedSearchBar`) y el panel de resultados minimizado (`initialChildSize: 0.20`), de modo que el mapa de Google Maps ocupa prácticamente toda la pantalla desde el primer momento. Carga también los destinos turísticos con coordenadas válidas desde `GET /api/v1/destinos` (`AppMapMarkerKind.touristDestination`) con hoja de detalle al seleccionarlos y soporta rutas personalizadas desde GPS hasta un punto marcado en el mapa.
- `DiscoverScreen`: al tocar un destino turístico con coordenadas válidas abre su ficha con vista previa en `GoogleMap`.
- `RouteDetailScreen`, `TripInProgressScreen`, `AdminRouteEditorScreen` (con `onMapTap` para agregar paradas tocando el mapa), `DemoMapScreen` (primera pestaña de `DemoShellScreen`) y `DemoRouteDetailScreen` renderizan el mapa mediante `AppMapView` (`GoogleMap`).

## 5. Configuración segura de API Key en Android

La clave de Google Maps no se guarda en el repositorio. Para compilar en local con tiles reales en Android, agrega tu clave en `android/local.properties` (gitignored) o como variable de entorno:

```properties
GOOGLE_MAPS_API_KEY=TU_API_KEY_CON_RESTRICCION_ANDROID
```

En Google Cloud Console, restringe la clave por nombre de paquete (`com.bustrackapp`) y huella SHA-1/SHA-256 de tu keystore, habilitando **Maps SDK for Android**.

La navegación principal vive en
`lib/features/home/presentation/screens/main_shell_screen.dart` con una
`NavigationBar` de tres destinos: Explorar, Historial y Perfil. `lib/main.dart`
usa `MainShellScreen` después de iniciar sesión o entrar en modo demo.

Flujo: Explorar → Detalle → Viaje en curso; Detalle → Calificar y contribuir;
Historial / Perfil como destinos del shell inferior.

Al abrir Explorar por primera vez, el mapa encuadra la cobertura CDMX–Hidalgo y
no se recentra en la primera ruta cargada. El ajuste a una ruta ocurre cuando el
usuario la selecciona, busca o pulsa "Centrar ruta".

## 5. Consentimiento y privacidad

- La ubicación es opcional y solo en primer plano.
- Permisos declarados en `android/app/src/main/AndroidManifest.xml`:
  `ACCESS_COARSE_LOCATION`, `ACCESS_FINE_LOCATION` e `INTERNET`.
- No se solicita ubicación en segundo plano ni se rastrea al usuario de forma continua.
- Si el usuario niega el permiso, el mapa sigue funcionando con el centro por defecto.
- No se envían coordenadas a la API central.

## 6. Datos de demostración (honestidad)

- `DemoRouteRepository` entrega rutas con `isDemo: true`.
- La UI muestra `DemoDataBadge` y `MapConfig.demoNotice`.
- No se simulan posiciones de autobuses ni ETA en tiempo real. Cuando no hay
  datos reales, la interfaz lo indica explícitamente.
- Contratos previstos, aún no disponibles:
  `GET /api/v1/rutas` y `GET /api/v1/rutas/{id}/paradas`.
- Las contribuciones se guardan solo en memoria local
  (`syncedWithApi: false`); no hay recompensas implementadas.
- La eliminación de cuenta reporta honestamente que el endpoint no está disponible.

## 7. Pruebas

```text
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

Cobertura agregada:

- `test/core/map/map_utils_test.dart`
- `test/features/routes/demo_route_repository_test.dart`
- `test/features/routes/route_card_test.dart`
- `test/features/history/journey_history_service_test.dart`
- `test/features/history/trip_history_screen_test.dart`
- `test/features/feedback/contribution_service_test.dart`
- `test/features/feedback/rate_contribute_screen_test.dart`

## 8. Pendientes

- Sustituir `DemoRouteRepository` por un repositorio HTTP cuando exista el contrato
  oficial de rutas y paradas.
- Persistir historial y contribuciones de forma segura cuando se apruebe el
  almacenamiento correspondiente.
- Validar el mapa en un dispositivo/emulador real; el entorno local no tiene
  Android SDK ni JDK para compilar.
