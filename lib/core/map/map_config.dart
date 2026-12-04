import 'models/geo_point.dart';

/// Proveedores de mapas soportados por BusTrack.
enum MapProvider { googleMaps }

/// Configuración centralizada del proveedor de mapas (Google Maps SDK).
///
/// La clave de Android se inyecta en tiempo de compilación mediante Gradle
/// (`GOOGLE_MAPS_API_KEY` en variables de entorno o `android/local.properties`),
/// sin almacenar secretos en el código fuente.
class MapConfig {
  MapConfig._();

  static const MapProvider provider = MapProvider.googleMaps;

  /// Clave opcional inyectada vía `--dart-define=GOOGLE_MAPS_API_KEY=...`
  /// para diagnósticos o entornos web; en Android la consume `AndroidManifest.xml`.
  static const String apiKeyFromEnv =
      String.fromEnvironment('GOOGLE_MAPS_API_KEY');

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
