import 'models/geo_point.dart';

/// Proveedores de mapas soportados por BusTrack.
enum MapProvider { openStreetMap }

/// Configuración centralizada del proveedor de mapas (OpenStreetMap).
///
/// No requiere claves de API: los tiles se solicitan al servidor público de
/// OpenStreetMap respetando su política de uso (User-Agent identificable y
/// atribución visible). Para despliegues de alto tráfico debe configurarse un
/// proveedor de tiles propio.
class MapConfig {
  MapConfig._();

  static const MapProvider provider = MapProvider.openStreetMap;

  /// Plantilla de tiles de OpenStreetMap (sin subdominios, según su política).
  static const String osmTileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// Plantilla de tiles efectiva.
  ///
  /// Por defecto usa OpenStreetMap. Para producción de alto tráfico debe
  /// apuntarse a un proveedor propio o comercial sin cambiar código:
  /// `--dart-define=BTRK_TILE_URL=https://tiles.mi-proveedor/{z}/{x}/{y}.png`.
  static const String tileUrlTemplate = String.fromEnvironment(
    'BTRK_TILE_URL',
    defaultValue: osmTileUrlTemplate,
  );

  /// Identificador enviado en el User-Agent de las solicitudes de tiles.
  ///
  /// Configurable para proveedores alternos con
  /// `--dart-define=BTRK_TILE_USER_AGENT=com.midominio.app`.
  static const String tileUserAgentPackageName = String.fromEnvironment(
    'BTRK_TILE_USER_AGENT',
    defaultValue: 'com.bustrackapp',
  );

  /// Atribución obligatoria de OpenStreetMap.
  static const String osmAttribution = '© OpenStreetMap contributors';

  /// Atribución visible en el mapa.
  ///
  /// Configurable con `--dart-define=BTRK_TILE_ATTRIBUTION="© Mi Proveedor"`
  /// cuando se use un servidor de tiles distinto de OpenStreetMap.
  static const String tileAttribution = String.fromEnvironment(
    'BTRK_TILE_ATTRIBUTION',
    defaultValue: osmAttribution,
  );

  static const String osmCopyrightUrl =
      'https://www.openstreetmap.org/copyright';

  /// Mínimo y máximo de zoom disponibles en el mapa.
  static const double minZoom = 3.0;
  static const double maxZoom = 18.0;
  static const double defaultZoom = 8.0;

  /// Zoom usado al centrar una sola coordenada.
  static const double singlePointZoom = 15.0;

  /// Límite de zoom al encuadrar el recorrido de una ruta.
  static const double fitMaxZoom = 16.0;

  // --- OSRM opcional -------------------------------------------------------

  /// Enrutamiento complementario por red vial (OSRM). Deshabilitado por
  /// defecto porque OSRM describe vialidades para automóvil y no el trazo
  /// operativo del autobús; solo debe habilitarse de forma explícita.
  static const bool osrmEnabled = bool.fromEnvironment(
    'BTRK_OSRM_ENABLED',
    defaultValue: false,
  );

  /// Servidor OSRM de demostración. Para producción debe apuntarse a una
  /// instancia propia con `--dart-define=BTRK_OSRM_BASE_URL=...`.
  static const String osrmBaseUrl = String.fromEnvironment(
    'BTRK_OSRM_BASE_URL',
    defaultValue: 'https://router.project-osrm.org',
  );

  /// Vista general de la zona de cobertura: Ciudad de México e Hidalgo.
  ///
  /// Es una referencia geográfica neutral, no una parada ni la ubicación del
  /// dispositivo. Comprende aproximadamente:
  /// - Latitud 18.90 (sur de CDMX) a 21.05 (norte de Hidalgo).
  /// - Longitud -100.00 (poniente de Hidalgo) a -97.70 (oriente de Hidalgo).
  static const GeoPoint coverageSouthWest = GeoPoint(18.90, -100.00);
  static const GeoPoint coverageNorthEast = GeoPoint(21.05, -97.70);

  /// Esquinas que delimitan la cobertura para encuadrar la cámara.
  static const List<GeoPoint> coverageBoundsCorners = [
    coverageSouthWest,
    coverageNorthEast,
  ];

  /// Centro neutro de la vista general de CDMX e Hidalgo.
  static const GeoPoint defaultCenter = GeoPoint(19.98, -98.85);

  static const String demoNotice =
      'Datos de demostración. Las rutas, paradas y coordenadas reales deben '
      'provenir de la API central de BusTrack.';
}
