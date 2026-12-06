import 'package:flutter/material.dart';

import 'geo_point.dart';

/// Polilínea reutilizable para representar un recorrido.
class AppRoutePolyline {
  final String id;
  final List<GeoPoint> points;
  final Color color;
  final double strokeWidth;

  /// Indica que la línea solo conecta paradas o puntos y no representa la
  /// geometría vial real de la ruta. Se dibuja punteada para no presentarla
  /// como un trazado operativo verificado.
  final bool isApproximate;

  const AppRoutePolyline({
    required this.id,
    required this.points,
    required this.color,
    this.strokeWidth = 5.0,
    this.isApproximate = false,
  });

  /// Hay al menos dos puntos utilizables; los inválidos se descartan al
  /// construir la capa para no romper el recorrido completo.
  bool get hasValidPoints =>
      points.where((point) => point.isUsable).length >= 2;
}
