import '../../../../core/map/map_utils.dart';
import '../../../../core/map/models/geo_point.dart';
import '../../domain/models/route_stop.dart';
import '../../domain/models/transport_route.dart';
import '../../domain/repositories/route_repository.dart';
import 'uttt_campus_data.dart';

/// Repositorio local de las rutas estáticas de demostración del campus UTTT.
///
/// **Solo lectura local.** No realiza peticiones HTTP, no escribe en la API y
/// no toca MongoDB. Las rutas se sirven desde [UtttCampus.routes].
class StaticDemoRouteRepository implements RouteRepository {
  const StaticDemoRouteRepository();

  /// Rutas estáticas disponibles.
  List<TransportRoute> get routes => UtttCampus.routes;

  @override
  Future<List<TransportRoute>> getRoutes({
    String query = '',
    TransportMode? mode,
  }) async {
    final normalized = _normalize(query);
    return routes.where((route) {
      if (mode != null && route.mode != mode) return false;
      if (normalized.isEmpty) return true;
      final searchable = [
        route.id,
        route.code,
        route.name,
        route.originName,
        route.destinationName,
        ...route.stops.map((stop) => stop.name),
      ].map(_normalize);
      return searchable.any((value) => value.contains(normalized));
    }).toList(growable: false);
  }

  @override
  Future<TransportRoute?> getRouteById(String id) async {
    for (final route in routes) {
      if (route.id == id) return route;
    }
    return null;
  }

  @override
  Future<List<RouteStop>> getStops(String routeId) async {
    final route = await getRouteById(routeId);
    return route?.orderedStops ?? const [];
  }

  /// Alternativas estáticas cuyo origen y destino coinciden con los indicados.
  ///
  /// La coincidencia se resuelve por nombre normalizado o por proximidad
  /// geográfica (radio de 60 m) para no depender del texto exacto.
  Future<List<TransportRoute>> findAlternatives({
    String? originName,
    String? destinationName,
    GeoPoint? originPoint,
    GeoPoint? destinationPoint,
  }) async {
    final normalizedOrigin = _normalize(originName ?? '');
    final normalizedDestination = _normalize(destinationName ?? '');

    final matches = <TransportRoute>[];
    for (final route in routes) {
      final originMatches = _locationMatches(
        expectedName: route.originName,
        expectedPoint: route.originPoint,
        actualName: normalizedOrigin,
        actualPoint: originPoint,
      );
      final destinationMatches = _locationMatches(
        expectedName: route.destinationName,
        expectedPoint: route.destinationPoint,
        actualName: normalizedDestination,
        actualPoint: destinationPoint,
      );
      if (originMatches && destinationMatches) matches.add(route);
    }
    return matches;
  }

  /// Punto del campus cuyo nombre coincide con [name] (normalizado).
  UtttPointMatch? matchPointByName(String name) {
    final normalized = _normalize(name);
    if (normalized.isEmpty) return null;
    for (final point in UtttCampus.points) {
      final pointName = _normalize(point.name);
      if (pointName == normalized || pointName.contains(normalized)) {
        return UtttPointMatch(point: point, exact: pointName == normalized);
      }
    }
    return null;
  }

  /// Punto del campus más cercano a [location] dentro de [radiusMeters].
  UtttPointMatch? matchPointByLocation(
    GeoPoint location, {
    double radiusMeters = 120,
  }) {
    if (!location.isUsable) return null;
    CampusPoint? nearest;
    var nearestMeters = double.infinity;
    for (final point in UtttCampus.points) {
      final meters = MapUtils.distanceKm(location, point.point) * 1000.0;
      if (meters < nearestMeters) {
        nearestMeters = meters;
        nearest = point;
      }
    }
    if (nearest == null || nearestMeters > radiusMeters) return null;
    return UtttPointMatch(
      point: nearest,
      distanceMeters: nearestMeters,
    );
  }

  bool _locationMatches({
    required String expectedName,
    required GeoPoint? expectedPoint,
    required String actualName,
    required GeoPoint? actualPoint,
  }) {
    if (actualName.isNotEmpty) {
      final expected = _normalize(expectedName);
      if (expected == actualName || expected.contains(actualName)) return true;
    }
    if (actualPoint != null &&
        expectedPoint != null &&
        actualPoint.isUsable &&
        expectedPoint.isUsable) {
      final meters = MapUtils.distanceKm(actualPoint, expectedPoint) * 1000.0;
      if (meters <= 60) return true;
    }
    return false;
  }

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll('á', 'a')
      .replaceAll('é', 'e')
      .replaceAll('í', 'i')
      .replaceAll('ó', 'o')
      .replaceAll('ú', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ñ', 'n')
      .trim();
}

/// Resultado de emparejar un punto del campus UTTT.
class UtttPointMatch {
  const UtttPointMatch({
    required this.point,
    this.distanceMeters,
    this.exact = false,
  });

  final CampusPoint point;
  final double? distanceMeters;
  final bool exact;
}
