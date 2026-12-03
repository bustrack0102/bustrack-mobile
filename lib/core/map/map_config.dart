import 'models/geo_point.dart';

/// Proveedores de mapas evaluados por BusTrack.
enum MapProvider { openStreetMap }

/// Configuración centralizada del proveedor de mapas.
///
/// Decisión: se usa `flutter_map` con OpenStreetMap porque el proyecto no
/// cuenta con una API Key de Google Maps. Para migrar a `google_maps_flutter`
/// basta con sustituir la capa de presentación del mapa, manteniendo este
/// contrato de configuración.
class MapConfig {
  MapConfig._();

  static const MapProvider provider = MapProvider.openStreetMap;

  static const String tileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  static const String attributionText = 'OpenStreetMap contributors';

  /// Identifica la app ante el servicio de tiles de OpenStreetMap.
  static const String userAgentPackageName = 'com.bustrackapp';

  static const double minZoom = 3.0;
  static const double maxZoom = 18.0;
  static const double defaultZoom = 8.0;

  /// Vista general de la zona de cobertura: Ciudad de México e Hidalgo.
  ///
  /// Es una referencia geográfica neutral, no una parada ni la ubicación del
  /// dispositivo. Comprende aproximadamente:
  /// - Latitud 18.90 (sur de CDMX) a 21.05 (norte de Hidalgo).
  /// - Longitud -100.00 (poniente de Hidalgo) a -97.70 (oriente de Hidalgo).
  static const GeoPoint coverageSouthWest = GeoPoint(18.90, -100.00);
  static const GeoPoint coverageNorthEast = GeoPoint(21.05, -97.70);

  /// Esquinas que delimitan la cobertura para `CameraFit.bounds`.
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
