import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;

/// Coordenada geográfica independiente del proveedor de mapas.
class GeoPoint {
  final double latitude;
  final double longitude;

  const GeoPoint(this.latitude, this.longitude);

  bool get isValid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  /// Coordenada utilizable en el mapa.
  ///
  /// Además del rango geográfico, descarta `(0, 0)`, valor centinela que
  /// algunos documentos usan cuando no tienen coordenadas registradas.
  bool get isUsable => isValid && (latitude != 0 || longitude != 0);

  gmaps.LatLng toLatLng() => gmaps.LatLng(latitude, longitude);

  factory GeoPoint.fromLatLng(gmaps.LatLng value) =>
      GeoPoint(value.latitude, value.longitude);

  @override
  String toString() => 'GeoPoint($latitude, $longitude)';
}
