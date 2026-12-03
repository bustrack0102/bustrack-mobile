import 'package:flutter_test/flutter_test.dart';
import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/trip/domain/stop_proximity_service.dart';

void main() {
  const user = GeoPoint(19.4326, -99.1332);
  const origin = RouteStop(
    id: 'P1',
    name: 'Parada cercana',
    location: GeoPoint(19.4336, -99.1332),
    order: 1,
  );
  const far = RouteStop(
    id: 'P2',
    name: 'Parada lejana',
    location: GeoPoint(19.4826, -99.1332),
    order: 2,
  );

  group('StopProximityService', () {
    test('emite alerta para la parada más cercana dentro del radio', () {
      final service = StopProximityService(triggerRadiusMeters: 250);

      final alert = service.evaluate(user, [origin, far]);

      expect(alert, isNotNull);
      expect(alert!.stop.name, 'Parada cercana');
      expect(alert.walkingMinutes, greaterThanOrEqualTo(1));
      expect(service.alertedStopIds, contains('P1'));
    });

    test('no repite la alerta de la misma parada', () {
      final service = StopProximityService(triggerRadiusMeters: 250);

      expect(service.evaluate(user, [origin]), isNotNull);
      expect(service.evaluate(user, [origin]), isNull);
    });

    test('no emite alerta fuera del radio', () {
      final service = StopProximityService(triggerRadiusMeters: 50);

      expect(service.evaluate(user, [origin]), isNull);
      expect(service.alertedStopIds, isEmpty);
    });

    test('reset permite volver a alertar en un nuevo recorrido', () {
      final service = StopProximityService(triggerRadiusMeters: 250);

      expect(service.evaluate(user, [origin]), isNotNull);
      service.reset();
      expect(service.evaluate(user, [origin]), isNotNull);
    });
  });
}
