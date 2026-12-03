import 'package:flutter/material.dart';

import 'geo_point.dart';

/// Polilínea reutilizable para representar un recorrido.
class AppRoutePolyline {
  final String id;
  final List<GeoPoint> points;
  final Color color;
  final double strokeWidth;

  const AppRoutePolyline({
    required this.id,
    required this.points,
    required this.color,
    this.strokeWidth = 5.0,
  });

  /// Hay al menos dos puntos utilizables; los inválidos se descartan al
  /// construir la capa para no romper el recorrido completo.
  bool get hasValidPoints =>
      points.where((point) => point.isUsable).length >= 2;
}
