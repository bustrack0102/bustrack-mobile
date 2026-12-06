import 'package:bustrack_mobile/features/notifications/data/local_trip_notification_service.dart';
import 'package:bustrack_mobile/features/trip/domain/trip_navigation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LocalTripNotificationService', () {
    test('publica un aviso una sola vez por clave', () {
      final service = LocalTripNotificationService();
      const announcement = TripAnnouncement(
        key: 'atStop:a',
        message: 'Actualmente en Parada A',
        kind: TripAnnouncementKind.atStop,
      );

      expect(service.publish(announcement), isTrue);
      expect(service.publish(announcement), isFalse);
      expect(service.history, hasLength(1));
      expect(service.wasShown('atStop:a'), isTrue);
    });

    test('reset cancela los avisos para un nuevo viaje', () {
      final service = LocalTripNotificationService();
      const announcement = TripAnnouncement(
        key: 'destination:c',
        message: 'Has llegado a tu destino: Parada C',
        kind: TripAnnouncementKind.destination,
      );

      service.publish(announcement);
      service.reset();

      expect(service.history, isEmpty);
      expect(service.wasShown(announcement.key), isFalse);
      expect(service.publish(announcement), isTrue);
    });
  });
}
