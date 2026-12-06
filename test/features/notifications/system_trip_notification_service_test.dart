import 'package:bustrack_mobile/features/notifications/data/system_trip_notification_service.dart';
import 'package:bustrack_mobile/features/trip/domain/trip_navigation.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeChannel implements TripSystemNotificationChannel {
  int initializeCalls = 0;
  int permissionCalls = 0;
  int cancelAllCalls = 0;
  bool permissionResult = true;
  final List<({int id, String title, String body})> shown = [];

  @override
  Future<void> initialize() async => initializeCalls++;

  @override
  Future<bool> requestPermission() async {
    permissionCalls++;
    return permissionResult;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    shown.add((id: id, title: title, body: body));
  }

  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}

void main() {
  group('SystemTripNotificationService', () {
    test('solicita permiso una sola vez y lo cachea', () async {
      final channel = _FakeChannel();
      final service = SystemTripNotificationService(channel: channel);

      expect(await service.requestPermission(), isTrue);
      expect(await service.requestPermission(), isTrue);
      expect(channel.permissionCalls, 1);
      expect(service.hasPermission, isTrue);

      channel.permissionResult = false;
      final denied = SystemTripNotificationService(
          channel: _FakeChannel()..permissionResult = false);
      expect(await denied.requestPermission(), isFalse);
      expect(denied.hasPermission, isFalse);
    });

    test('publica cada aviso una sola vez con título por tipo', () async {
      final channel = _FakeChannel();
      final service = SystemTripNotificationService(channel: channel);
      await service.startTrip();

      const announcements = [
        TripAnnouncement(
          key: 'next:a',
          message: 'Próxima parada: A',
          kind: TripAnnouncementKind.nextStop,
        ),
        TripAnnouncement(
          key: 'approaching:a',
          message: 'Acercándote a A',
          kind: TripAnnouncementKind.approaching,
        ),
        TripAnnouncement(
          key: 'atStop:a',
          message: 'Actualmente en A',
          kind: TripAnnouncementKind.atStop,
        ),
        TripAnnouncement(
          key: 'destination:b',
          message: 'Has llegado a tu destino: B',
          kind: TripAnnouncementKind.destination,
        ),
      ];

      for (final announcement in announcements) {
        expect(await service.publish(announcement), isTrue);
        // Repetir la misma clave no debe duplicar la notificación.
        expect(await service.publish(announcement), isFalse);
      }

      expect(channel.shown, hasLength(4));
      expect(channel.shown.map((n) => n.title), [
        'Próxima parada',
        'Acercándote',
        'En parada',
        'Destino alcanzado',
      ]);
      expect(channel.shown.last.body, 'Has llegado a tu destino: B');
      expect(channel.shown.map((n) => n.id).toSet(), hasLength(4));
    });

    test('cancela avisos de viajes anteriores al iniciar y al finalizar',
        () async {
      final channel = _FakeChannel();
      final service = SystemTripNotificationService(channel: channel);

      await service.startTrip();
      expect(channel.cancelAllCalls, 1);

      await service.publish(
        const TripAnnouncement(
          key: 'atStop:a',
          message: 'Actualmente en A',
          kind: TripAnnouncementKind.atStop,
        ),
      );
      await service.endTrip();
      expect(channel.cancelAllCalls, 2);

      // Un nuevo viaje vuelve a mostrar la misma clave.
      await service.startTrip();
      expect(
        await service.publish(
          const TripAnnouncement(
            key: 'atStop:a',
            message: 'Actualmente en A',
            kind: TripAnnouncementKind.atStop,
          ),
        ),
        isTrue,
      );
    });
  });
}
