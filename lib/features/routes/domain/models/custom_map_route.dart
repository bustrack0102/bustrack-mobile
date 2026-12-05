import '../../../../core/map/map_utils.dart';
import '../../../../core/map/models/geo_point.dart';
import 'route_stop.dart';
import 'transport_route.dart';

/// Ruta personalizada generada entre la ubicación GPS del usuario y un punto
/// marcado en el mapa.
class CustomMapRoute {
  final GeoPoint origin;
  final GeoPoint destination;
  final TransportRoute? matchedRoute;
  final String? originStopName;
  final String? destinationStopName;
  final List<GeoPoint> walkToOriginStop;
  final List<GeoPoint> walkFromDestinationStop;
  final double directDistanceKm;
  final int estimatedWalkingMinutes;

  const CustomMapRoute({
    required this.origin,
    required this.destination,
    required this.directDistanceKm,
    required this.estimatedWalkingMinutes,
    this.matchedRoute,
    this.originStopName,
    this.destinationStopName,
    this.walkToOriginStop = const [],
    this.walkFromDestinationStop = const [],
  });

  bool get usesBusTrackRoute => matchedRoute != null;

  List<GeoPoint> get allPoints => [
        origin,
        if (matchedRoute != null) ...matchedRoute!.polylinePoints,
        destination,
      ];

  String get distanceLabel => MapUtils.formatDistance(directDistanceKm);

  /// Construye una ruta directa entre [origin] y [destination] con cálculo real
  /// de distancia y tiempo estimado a pie (~5 km/h).
  factory CustomMapRoute.direct({
    required GeoPoint origin,
    required GeoPoint destination,
  }) {
    final distanceKm = MapUtils.distanceKm(origin, destination);
    final walkingMinutes = distanceKm <= 0.02
        ? 1
        : (distanceKm / 5.0 * 60.0).round().clamp(1, 999);
    return CustomMapRoute(
      origin: origin,
      destination: destination,
      directDistanceKm: distanceKm,
      estimatedWalkingMinutes: walkingMinutes,
    );
  }

  /// Convierte la ruta personalizada en un [TransportRoute] para poder
  /// iniciar el seguimiento en `TripInProgressScreen`.
  TransportRoute toTripRoute() {
    if (matchedRoute != null) return matchedRoute!;

    return TransportRoute(
      id: 'custom-gps-route',
      code: 'RUTA GPS',
      name: 'Ruta personalizada',
      companyName: 'Trazo directo GPS → Mapa',
      mode: TransportMode.urban,
      originName: 'Punto de salida (GPS)',
      destinationName: 'Destino marcado',
      fare: 0.0,
      distanceKm: directDistanceKm,
      estimatedDurationMinutes: estimatedWalkingMinutes,
      isDemo: false,
      geometry: [origin, destination],
      stops: [
        RouteStop(
          id: 'custom-origin-gps',
          name: 'Salida GPS',
          location: origin,
          order: 1,
        ),
        RouteStop(
          id: 'custom-map-destination',
          name: 'Destino marcado',
          location: destination,
          order: 2,
        ),
      ],
    );
  }
}
