import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/routes/data/static_demo/static_demo_route_repository.dart';
import 'package:bustrack_mobile/features/routes/data/static_demo/uttt_campus_data.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_source.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const repository = StaticDemoRouteRepository();

  group('StaticDemoRouteRepository', () {
    test('expone exactamente tres rutas peatonales UTTT estáticas', () async {
      final routes = await repository.getRoutes();

      expect(routes, hasLength(3));
      expect(
        routes.map((route) => route.id),
        [
          'UTTT-PEATONAL-001',
          'UTTT-PEATONAL-002',
          'UTTT-PEATONAL-003',
        ],
      );
      expect(
        routes.map((route) => route.name),
        [
          'Entrada - Vinculación - Biblioteca - Multimedios',
          'Entrada - Servicio Médico - Idiomas - Multimedios',
          'Entrada - Servicio Médico - Química - Idiomas - Multimedios',
        ],
      );
      for (final route in routes) {
        expect(route.isDemo, isTrue);
        expect(route.isStaticDemo, isTrue);
        expect(route.source, RouteSource.staticDemo);
        expect(route.requiresRating, isFalse);
        expect(route.mode, TransportMode.pedestrian);
        expect(route.fare, 0);
        expect(route.orderedStops.length, greaterThanOrEqualTo(4));
        expect(route.originName, 'Entrada UTTT');
        expect(route.destinationName, 'Edificio Multimedios UTTT');
        expect(route.polylinePoints.length, route.orderedStops.length);
      }
    });

    test('las coordenadas publicadas del campus se conservan', () {
      expect(
          UtttCampus.entrada.point.latitude, closeTo(20.008257672455077, 1e-9));
      expect(
        UtttCampus.entrada.point.longitude,
        closeTo(-99.34314005978031, 1e-9),
      );
      expect(
        UtttCampus.multimedios.point.latitude,
        closeTo(20.009878023233956, 1e-9),
      );
      expect(
        UtttCampus.multimedios.point.longitude,
        closeTo(-99.34579798532701, 1e-9),
      );
    });

    test('busca por texto y devuelve paradas ordenadas', () async {
      final byQuery = await repository.getRoutes(query: 'multimedios');
      expect(byQuery, hasLength(3));

      final stops = await repository.getStops('UTTT-PEATONAL-003');
      expect(stops, hasLength(5));
      expect(stops.map((stop) => stop.order), [1, 2, 3, 4, 5]);
      expect(stops.last.name, 'Edificio Multimedios UTTT');
    });

    test('encuentra alternativas por nombre y por proximidad', () async {
      final byName = await repository.findAlternatives(
        originName: 'Entrada UTTT',
        destinationName: 'Edificio Multimedios UTTT',
      );
      expect(byName, hasLength(3));

      final byPoint = await repository.findAlternatives(
        originPoint: UtttCampus.entrada.point,
        destinationPoint: UtttCampus.multimedios.point,
      );
      expect(byPoint, hasLength(3));
    });

    test('identifica el punto del campus más cercano con radio', () {
      final match = repository.matchPointByLocation(
        UtttCampus.entrada.point,
        radiusMeters: 50,
      );
      expect(match, isNotNull);
      expect(match!.point.id, 'uttt-entrada');
      expect(match.distanceMeters, closeTo(0, 0.01));

      final none = repository.matchPointByLocation(
        const GeoPoint(0, 0),
      );
      expect(none, isNull);
    });

    test('las rutas no exponen campos de API ni calificación', () async {
      final route = await repository.getRouteById('UTTT-PEATONAL-001');
      expect(route, isNotNull);
      expect(route!.frequencyMinutes, isNull);
      expect(route.nextArrivalMinutes, isNull);
      expect(route.status, isNull);
      expect(route.requiresRating, isFalse);
      expect(route.sourceLabel, contains('UTTT'));
    });
  });
}
