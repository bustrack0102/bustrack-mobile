import '../../routes/domain/models/route_stop.dart';
import '../../../core/map/map_utils.dart';
import '../../../core/map/models/geo_point.dart';

/// Alerta de proximidad a una parada real de la ruta.
class StopProximityAlert {
  final RouteStop stop;
  final double distanceKm;
  final int walkingMinutes;

  const StopProximityAlert({
    required this.stop,
    required this.distanceKm,
    required this.walkingMinutes,
  });

  String get distanceLabel => MapUtils.formatDistance(distanceKm);
}

/// Evalúa la distancia entre la ubicación del teléfono y las paradas reales de
/// la ruta para emitir una sola alerta por parada.
///
/// No usa ni asume GPS de unidades del transporte: solo la ubicación del
/// usuario y las coordenadas registradas de las paradas.
class StopProximityService {
  StopProximityService({this.triggerRadiusMeters = 250});

  /// Radio de activación en metros.
  final double triggerRadiusMeters;

  final Set<String> _alertedStopIds = <String>{};

  /// Paradas ya notificadas en este recorrido.
  Set<String> get alertedStopIds => Set.unmodifiable(_alertedStopIds);

  /// Devuelve la parada más cercana dentro del radio si aún no fue notificada.
  StopProximityAlert? evaluate(
    GeoPoint userLocation,
    List<RouteStop> upcomingStops,
  ) {
    if (!userLocation.isValid) return null;

    RouteStop? nearest;
    var nearestKm = double.infinity;

    for (final stop in upcomingStops) {
      if (!stop.hasValidCoordinates) continue;
      if (_alertedStopIds.contains(stop.id)) continue;

      final distanceKm = MapUtils.distanceKm(userLocation, stop.location);
      if (distanceKm < nearestKm) {
        nearestKm = distanceKm;
        nearest = stop;
      }
    }

    if (nearest == null) return null;
    if (nearestKm * 1000 > triggerRadiusMeters) return null;

    _alertedStopIds.add(nearest.id);
    return StopProximityAlert(
      stop: nearest,
      distanceKm: nearestKm,
      walkingMinutes: _walkingMinutes(nearestKm),
    );
  }

  /// Reinicia el estado para un nuevo recorrido.
  void reset() => _alertedStopIds.clear();

  static int _walkingMinutes(double distanceKm) {
    // Velocidad peatonal de referencia: 5 km/h.
    final minutes = (distanceKm * 12).ceil();
    return minutes < 1 ? 1 : minutes;
  }
}
