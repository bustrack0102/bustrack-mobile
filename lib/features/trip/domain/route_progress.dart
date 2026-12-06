import 'dart:math' as math;

import '../../../core/map/models/geo_point.dart';

/// Posición de un punto respecto a una polilínea de ruta.
class RouteProjection {
  const RouteProjection({
    required this.alongMeters,
    required this.totalMeters,
    required this.offsetMeters,
    required this.closestPoint,
    required this.fraction,
    required this.isUsable,
  });

  /// Distancia recorrida desde el inicio de la ruta.
  final double alongMeters;

  /// Longitud total de la polilínea.
  final double totalMeters;

  /// Distancia perpendicular mínima a la polilínea.
  final double offsetMeters;

  /// Punto de la polilínea más cercano a la ubicación.
  final GeoPoint closestPoint;

  /// Progreso como fracción 0..1.
  final double fraction;

  /// Si la proyección pudo calcularse.
  final bool isUsable;

  double get remainingMeters => math.max(0, totalMeters - alongMeters);
}

/// Geometría de navegación calculada en el cliente.
///
/// No depende de proveedores de mapas: usa una proyección equirectangular
/// local, válida para distancias urbanas cortas.
class RouteProgressCalculator {
  RouteProgressCalculator._();

  /// Distancia total de la polilínea en metros.
  static double polylineLengthMeters(List<GeoPoint> points) {
    final usable = points.where((point) => point.isUsable).toList();
    var total = 0.0;
    for (var index = 1; index < usable.length; index++) {
      total += _segmentMeters(usable[index - 1], usable[index]);
    }
    return total;
  }

  /// Proyecta [location] sobre [points] y devuelve el progreso.
  static RouteProjection project({
    required List<GeoPoint> points,
    required GeoPoint location,
  }) {
    final usable = points.where((point) => point.isUsable).toList();
    if (!location.isUsable || usable.isEmpty) {
      return RouteProjection(
        alongMeters: 0,
        totalMeters: 0,
        offsetMeters: double.infinity,
        closestPoint: location,
        fraction: 0,
        isUsable: false,
      );
    }

    if (usable.length == 1) {
      final offset = _segmentMeters(usable.first, location);
      return RouteProjection(
        alongMeters: 0,
        totalMeters: 0,
        offsetMeters: offset,
        closestPoint: usable.first,
        fraction: 0,
        isUsable: true,
      );
    }

    final referenceLatitude =
        usable.map((point) => point.latitude).reduce((a, b) => a + b) /
            usable.length;
    final planar = usable
        .map((point) => _toPlanar(point, referenceLatitude))
        .toList(growable: false);
    final target = _toPlanar(location, referenceLatitude);

    var cumulative = 0.0;
    var bestOffset = double.infinity;
    var bestAlong = 0.0;
    var bestPoint = usable.first;
    var total = 0.0;

    for (var index = 1; index < planar.length; index++) {
      final start = planar[index - 1];
      final end = planar[index];
      final segmentLength = _distance(start, end);
      final projection = _projectOnSegment(target, start, end, segmentLength);
      final offset = _distance(target, projection.point);

      if (offset < bestOffset) {
        bestOffset = offset;
        bestAlong = cumulative + segmentLength * projection.t;
        bestPoint = _interpolate(
          usable[index - 1],
          usable[index],
          projection.t,
        );
      }
      cumulative += segmentLength;
      total += segmentLength;
    }

    final fraction = total <= 0 ? 0.0 : (bestAlong / total).clamp(0.0, 1.0);

    return RouteProjection(
      alongMeters: bestAlong,
      totalMeters: total,
      offsetMeters: bestOffset,
      closestPoint: bestPoint,
      fraction: fraction,
      isUsable: true,
    );
  }

  static _PlanarPoint _toPlanar(GeoPoint point, double referenceLatitude) {
    const metersPerDegree = 111320.0;
    final x = point.longitude *
        metersPerDegree *
        math.cos(referenceLatitude * math.pi / 180.0);
    final y = point.latitude * metersPerDegree;
    return _PlanarPoint(x, y);
  }

  static double _segmentMeters(GeoPoint from, GeoPoint to) {
    final reference = (from.latitude + to.latitude) / 2;
    return _distance(_toPlanar(from, reference), _toPlanar(to, reference));
  }

  static double _distance(_PlanarPoint a, _PlanarPoint b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  static ({_PlanarPoint point, double t}) _projectOnSegment(
    _PlanarPoint target,
    _PlanarPoint start,
    _PlanarPoint end,
    double segmentLength,
  ) {
    if (segmentLength <= 0) {
      return (point: start, t: 0);
    }
    final dx = end.x - start.x;
    final dy = end.y - start.y;
    final rawT = ((target.x - start.x) * dx + (target.y - start.y) * dy) /
        (segmentLength * segmentLength);
    final t = rawT.clamp(0.0, 1.0);
    return (
      point: _PlanarPoint(start.x + dx * t, start.y + dy * t),
      t: t,
    );
  }

  static GeoPoint _interpolate(GeoPoint from, GeoPoint to, double t) {
    return GeoPoint(
      from.latitude + (to.latitude - from.latitude) * t,
      from.longitude + (to.longitude - from.longitude) * t,
    );
  }
}

class _PlanarPoint {
  const _PlanarPoint(this.x, this.y);
  final double x;
  final double y;
}
