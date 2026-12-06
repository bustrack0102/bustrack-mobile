import '../../../../core/map/map_utils.dart';
import '../../../../core/map/models/geo_point.dart';
import '../../domain/models/route_source.dart';
import '../../domain/models/route_stop.dart';
import '../../domain/models/transport_route.dart';

/// Punto del campus UTTT disponible para detección de origen y selección de
/// destino.
class CampusPoint {
  const CampusPoint({
    required this.id,
    required this.name,
    required this.point,
  });

  final String id;
  final String name;
  final GeoPoint point;
}

/// Datos estáticos de demostración del campus de la Universidad Tecnológica de
/// Tula-Tepeji (UTTT).
///
/// Se mantienen **solo en memoria**: no se envían a la API ni se insertan en la
/// base de datos. Las coordenadas son las proporcionadas para la demostración.
class UtttCampus {
  UtttCampus._();

  /// Identificador del conjunto de datos para no confundirlo con la Vista DEMO.
  static const String datasetId = 'UTTT-CAMPUS-DEMO';
  static const String datasetName = 'Campus UTTT (demostración estática)';

  static const CampusPoint entrada = CampusPoint(
    id: 'uttt-entrada',
    name: 'Entrada UTTT',
    point: GeoPoint(20.008257672455077, -99.34314005978031),
  );

  static const CampusPoint servicioMedico = CampusPoint(
    id: 'uttt-servicio-medico',
    name: 'Servicio Médico UTTT',
    point: GeoPoint(20.009242042649923, -99.34324849853621),
  );

  static const CampusPoint quimica = CampusPoint(
    id: 'uttt-quimica',
    name: 'Química UTTT',
    point: GeoPoint(20.010580438606613, -99.34366332646101),
  );

  static const CampusPoint vinculacion = CampusPoint(
    id: 'uttt-vinculacion',
    name: 'Vinculación UTTT',
    point: GeoPoint(20.008632787991594, -99.34384967150591),
  );

  static const CampusPoint biblioteca = CampusPoint(
    id: 'uttt-biblioteca',
    name: 'Biblioteca Dr. Miguel León Portilla UTTT',
    point: GeoPoint(20.009063936275936, -99.3450139887697),
  );

  static const CampusPoint multimedios = CampusPoint(
    id: 'uttt-multimedios',
    name: 'Edificio Multimedios UTTT',
    point: GeoPoint(20.009878023233956, -99.34579798532701),
  );

  static const CampusPoint desarrolloNegocios = CampusPoint(
    id: 'uttt-desarrollo-negocios',
    name: 'Desarrollo de Negocios UTTT',
    point: GeoPoint(20.009205969307235, -99.34558524603685),
  );

  static const CampusPoint idiomas = CampusPoint(
    id: 'uttt-idiomas',
    name: 'Edificio de Idiomas UTTT',
    point: GeoPoint(20.009985210123045, -99.3443820489459),
  );

  /// Todos los puntos del campus, en el orden publicado.
  static const List<CampusPoint> points = [
    entrada,
    servicioMedico,
    quimica,
    vinculacion,
    biblioteca,
    multimedios,
    desarrolloNegocios,
    idiomas,
  ];

  /// Nombres de las paradas de las rutas UTTT (para detección de origen).
  static List<RouteStop> get stops => [
        for (var index = 0; index < points.length; index++)
          RouteStop(
            id: points[index].id,
            name: points[index].name,
            location: points[index].point,
            order: index + 1,
            reference: datasetName,
            proximityRadiusMeters: 30,
          ),
      ];

  /// Distancias de referencia publicadas (metros, línea recta acumulada).
  /// Se usan solo como comprobación documental, no como distancia peatonal.
  static const Map<String, double> referenceDistanceMeters = {
    'UTTT-PEATONAL-001': 338,
    'UTTT-PEATONAL-002': 403,
    'UTTT-PEATONAL-003': 514,
  };

  /// Limitación explícita de la geometría.
  ///
  /// Auditoría del 2026-12-06 (OpenStreetMap + API principal): el campus no
  /// tiene vías `footway`/`path`/`pedestrian`/`steps` mapeadas, por lo que no
  /// existe una geometría peatonal verificada. Ver `docs/geometria-uttt.md`.
  static const String geometrySource =
      'OpenStreetMap, consulta 2026-12-06: sin andadores peatonales mapeados.';

  static const String geometryDisclaimer =
      'Trazado aproximado: une las paradas en línea recta. No hay geometría '
      'peatonal verificada disponible (OpenStreetMap no tiene andadores del '
      'campus) y no se inventaron puntos intermedios.';

  /// Rutas peatonales estáticas de demostración.
  ///
  /// `source = static_demo`, `isDemo = true`, `requiresRating = false`: nunca
  /// se registran en la base de datos ni se envían a la API.
  static final List<TransportRoute> routes = List.unmodifiable([
    _buildRoute(
      id: 'UTTT-PEATONAL-001',
      name: 'Entrada - Vinculación - Biblioteca - Multimedios',
      stops: [entrada, vinculacion, biblioteca, multimedios],
    ),
    _buildRoute(
      id: 'UTTT-PEATONAL-002',
      name: 'Entrada - Servicio Médico - Idiomas - Multimedios',
      stops: [entrada, servicioMedico, idiomas, multimedios],
    ),
    _buildRoute(
      id: 'UTTT-PEATONAL-003',
      name: 'Entrada - Servicio Médico - Química - Idiomas - Multimedios',
      stops: [entrada, servicioMedico, quimica, idiomas, multimedios],
    ),
  ]);

  static TransportRoute _buildRoute({
    required String id,
    required String name,
    required List<CampusPoint> stops,
  }) {
    final routeStops = <RouteStop>[
      for (var index = 0; index < stops.length; index++)
        RouteStop(
          id: '${stops[index].id}-$id',
          name: stops[index].name,
          location: stops[index].point,
          order: index + 1,
          reference: '${stops[index].id} · $datasetName',
          proximityRadiusMeters: 30,
        ),
    ];

    final distanceKm = _accumulatedDistanceKm(routeStops);
    // Velocidad peatonal de referencia: 5 km/h.
    final minutes = (distanceKm / 5.0 * 60.0).ceil().clamp(1, 999);

    return TransportRoute(
      id: id,
      code: id.replaceFirst('UTTT-PEATONAL-', 'UTTT-'),
      name: name,
      companyName: datasetName,
      mode: TransportMode.pedestrian,
      originName: stops.first.name,
      destinationName: stops.last.name,
      fare: 0.0,
      estimatedDurationMinutes: minutes,
      distanceKm: distanceKm,
      stops: routeStops,
      isDemo: true,
      source: RouteSource.staticDemo,
      requiresRating: false,
    );
  }

  static double _accumulatedDistanceKm(List<RouteStop> stops) {
    var total = 0.0;
    for (var index = 1; index < stops.length; index++) {
      total += MapUtils.distanceKm(
        stops[index - 1].location,
        stops[index].location,
      );
    }
    return total;
  }
}
