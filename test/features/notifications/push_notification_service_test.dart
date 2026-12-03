import 'package:bustrack_mobile/core/storage/secure_storage_service.dart';
import 'package:bustrack_mobile/features/notifications/data/push_notification_service.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('PushNotificationService — configuración y estado seguro', () {
    test('sin dart-define de Firebase el servicio no está configurado',
        () async {
      final service = PushNotificationService();
      expect(service.isConfigured, isFalse);
      expect(service.isAvailable, isFalse);
    });

    test('initialize sin configuración no lanza y explica el motivo', () async {
      final service = PushNotificationService();

      await expectLater(service.initialize(), completes);

      expect(service.isAvailable, isFalse);
      expect(service.lastError, contains('Firebase no está configurado'));
    });

    test('registerCurrentDevice devuelve false sin configuración', () async {
      final service = PushNotificationService();
      expect(await service.registerCurrentDevice(), isFalse);
    });

    test('takePendingOpenedMessage es nulo y consume el valor', () {
      final service = PushNotificationService();
      expect(service.takePendingOpenedMessage(), isNull);
    });

    test('unregisterCurrentDevice limpia el id de registro local', () async {
      final service = PushNotificationService();
      final storage = SecureStorageService();
      await storage.saveDeviceRegistrationId('device-123');

      await expectLater(service.unregisterCurrentDevice(), completes);

      expect(await storage.getDeviceRegistrationId(), isNull);
    });

    test('PushMessage.fromRemoteMessage conserva título, cuerpo y datos', () {
      const message = RemoteMessage(
        messageId: 'msg-1',
        data: {'tipo': 'viaje'},
        notification: RemoteNotification(
          title: 'BusTrack',
          body: 'Tu ruta está lista',
        ),
      );

      final push = PushMessage.fromRemoteMessage(message);

      expect(push.id, 'msg-1');
      expect(push.title, 'BusTrack');
      expect(push.body, 'Tu ruta está lista');
      expect(push.data['tipo'], 'viaje');
      expect(push.receivedAt, isA<DateTime>());
    });
  });
}
