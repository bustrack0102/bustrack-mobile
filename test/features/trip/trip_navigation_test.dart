import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/trip/domain/trip_navigation.dart';
import 'package:flutter_test/flutter_test.dart';

const _origin = GeoPoint(20.0000, -99.3400);
const _middle = GeoPoint(20.0010, -99.3400);
const _destination = GeoPoint(20.0020, -99.3400);

List<RouteStop> _stops() => const [
      RouteStop(id: 'a', name: 'Parada A', location: _origin, order: 1),
      RouteStop(id: 'b', name: 'Parada B', location: _middle, order: 2),
      RouteStop(id: 'c', name: 'Parada C', location: _destination, order: 3),
    ];

TripNavigationService _service() => TripNavigationService(
      stops: _stops(),
      routePoints: const [_origin, _middle, _destination],
    );

List<String> _messages(TripNavigationUpdate update) =>
    update.announcements.map((announcement) => announcement.message).toList();

void main() {
  group('TripNavigationService', () {
    test('anuncia la próxima parada y los estados iniciales', () {
      final service = _service();
      final update = service.update(
        location: const GeoPoint(19.9900, -99.3400),
      );

      expect(_messages(update), contains('Próxima parada: Parada A'));
      expect(
        update.stops.map((stop) => stop.state),
        [
          StopNavigationState.next,
          StopNavigationState.pending,
          StopNavigationState.pending,
        ],
      );
      expect(update.currentStopIndex, 0);
      expect(update.hasArrived, isFalse);
    });

    test('avisa acercamiento y llegada sin duplicar notificaciones', () {
      final service = _service();

      final far = service.update(location: const GeoPoint(20.0150, -99.3400));
      expect(_messages(far), contains('Próxima parada: Parada A'));

      final atOrigin = service.update(location: _origin);
      expect(_messages(atOrigin), contains('Actualmente en Parada A'));
      expect(_messages(atOrigin), contains('Acercándote a Parada B'));

      // Repetir la misma lectura no duplica los avisos.
      final repeated = service.update(location: _origin);
      expect(repeated.announcements, isEmpty);

      // Una lectura algo más lejos conserva el estado de acercamiento sin
      // volver a notificar.
      final stillApproaching = service.update(
        location: const GeoPoint(20.0003, -99.3400),
      );
      expect(stillApproaching.announcements, isEmpty);
    });

    test('marca paradas completadas y avisa el destino final', () {
      final service = _service();

      service.update(location: _origin);
      final atMiddle = service.update(location: _middle);
      expect(
        atMiddle.stops.map((stop) => stop.state),
        [
          StopNavigationState.completed,
          StopNavigationState.atStop,
          StopNavigationState.approaching,
        ],
      );
      expect(_messages(atMiddle), contains('Actualmente en Parada B'));

      final atDestination = service.update(location: _destination);
      expect(
        atDestination.stops.map((stop) => stop.state),
        [
          StopNavigationState.completed,
          StopNavigationState.completed,
          StopNavigationState.atStop,
        ],
      );
      expect(
        _messages(atDestination),
        contains('Has llegado a tu destino: Parada C'),
      );
      expect(atDestination.hasArrived, isTrue);
    });

    test('el progreso no retrocede ante lecturas GPS imprecisas', () {
      final service = _service();

      final atMiddle = service.update(location: _middle);
      final atOrigin = service.update(location: _origin);

      expect(atMiddle.progress, greaterThan(0));
      expect(atOrigin.progress, greaterThanOrEqualTo(atMiddle.progress));
    });

    test('detecta desvío sostenido sin cambiar la ruta', () {
      final service = _service();
      const offRoute = GeoPoint(20.0005, -99.3370);

      final first = service.update(location: offRoute);
      final second = service.update(location: offRoute);
      final third = service.update(location: offRoute);

      expect(first.isOffRoute, isFalse);
      expect(second.isOffRoute, isFalse);
      expect(third.isOffRoute, isTrue);
      expect(service.stops, hasLength(3));
    });

    test('reset vuelve a permitir los avisos en un nuevo viaje', () {
      final service = _service();
      service.update(location: _origin);
      service.reset();

      final update = service.update(location: _origin);
      expect(_messages(update), contains('Actualmente en Parada A'));
    });

    test('tolerancia de precisión evita marcar llegada con GPS impreciso', () {
      final service = _service();
      service.update(location: const GeoPoint(19.9900, -99.3400));

      // A ~67 m de la parada con precisión ±60 m: el radio efectivo (30 m +
      // tolerancia limitada a 25 m) no alcanza para marcar llegada.
      final update = service.update(
        location: const GeoPoint(20.0006, -99.3400),
        accuracyMeters: 60,
      );
      expect(update.stops.first.state, isNot(StopNavigationState.atStop));
    });
  });
}
