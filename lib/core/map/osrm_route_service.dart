import 'package:dio/dio.dart';

import 'map_config.dart';
import 'models/geo_point.dart';

/// Fuente de geometría vial para recorridos.
abstract class RouteGeometryProvider {
  /// Devuelve la geometría vial que conecta [waypoints] en orden.
  ///
  /// Un resultado vacío indica que no hay geometría disponible; nunca se
  /// inventan coordenadas.
  Future<List<GeoPoint>> fetchRoadGeometry(List<GeoPoint> waypoints);
}

/// Enrutamiento complementario opcional mediante OSRM.
///
/// **Importante:** OSRM describe la red vial para automóvil. Su geometría no
/// representa el trazo operativo real de una ruta de autobús, por lo que no
/// debe usarse para "fabricar" el recorrido de una ruta BusTrack. Está
/// deshabilitado por defecto (`MapConfig.osrmEnabled == false`) y solo debe
/// activarse de forma explícita para vistas complementarias donde un trazo por
/// vialidades sea apropiado (por ejemplo, un acercamiento peatonal o de
/// referencia), indicando claramente su naturaleza.
class OsrmRouteService implements RouteGeometryProvider {
  OsrmRouteService({
    Dio? dio,
    String? baseUrl,
    bool? enabled,
  })  : _dio = dio ?? Dio(),
        _baseUrl = baseUrl ?? MapConfig.osrmBaseUrl,
        _enabled = enabled ?? MapConfig.osrmEnabled;

  final Dio _dio;
  final String _baseUrl;
  final bool _enabled;

  bool get isEnabled => _enabled;

  @override
  Future<List<GeoPoint>> fetchRoadGeometry(List<GeoPoint> waypoints) async {
    final valid = waypoints.where((point) => point.isUsable).toList();
    if (!_enabled || valid.length < 2) return const [];

    final coordinates = valid
        .map((point) => '${point.longitude.toStringAsFixed(6)},'
            '${point.latitude.toStringAsFixed(6)}')
        .join(';');

    final url = '$_baseUrl/route/v1/driving/$coordinates';

    try {
      final response = await _dio.get<Map<String, dynamic>>(
        url,
        queryParameters: const {
          'overview': 'full',
          'geometries': 'geojson',
          'steps': 'false',
        },
      );

      return _parseGeometry(response.data);
    } on DioException {
      return const [];
    } catch (_) {
      return const [];
    }
  }

  List<GeoPoint> _parseGeometry(Map<String, dynamic>? data) {
    if (data == null) return const [];

    final routes = data['routes'];
    if (routes is! List || routes.isEmpty) return const [];

    final firstRoute = routes.first;
    if (firstRoute is! Map) return const [];

    final geometry = firstRoute['geometry'];
    if (geometry is! Map) return const [];

    final coordinates = geometry['coordinates'];
    if (coordinates is! List) return const [];

    final points = <GeoPoint>[];
    for (final coordinate in coordinates) {
      if (coordinate is! List || coordinate.length < 2) continue;
      final longitude = coordinate[0];
      final latitude = coordinate[1];
      if (latitude is! num || longitude is! num) continue;
      final point = GeoPoint(latitude.toDouble(), longitude.toDouble());
      if (point.isUsable) points.add(point);
    }

    return points;
  }
}
