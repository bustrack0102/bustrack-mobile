import 'package:flutter_test/flutter_test.dart';
import 'package:bustrack_mobile/core/config/api_config.dart';
import 'package:bustrack_mobile/features/notifications/data/push_notification_service.dart';
import 'package:bustrack_mobile/features/profile/domain/account_service.dart';
import 'package:bustrack_mobile/features/routes/data/recomendaciones_remote_data_source.dart';

void main() {
  group('BusTrack Mobile - Pruebas Unitarias Adicionales', () {
    test('ApiConfig usa HTTPS en producción y Azure Container Apps', () {
      ApiConfig.currentEnvironment = ApiEnvironment.produccion;
      expect(ApiConfig.baseUrl.startsWith('https://'), isTrue);

      ApiConfig.currentEnvironment = ApiEnvironment.azureContainerApps;
      expect(ApiConfig.baseUrl.startsWith('https://'), isTrue);
    });

    test('ApiConfig define timeouts razonables de red', () {
      expect(ApiConfig.connectTimeoutSeconds, greaterThanOrEqualTo(10));
      expect(ApiConfig.receiveTimeoutSeconds, greaterThanOrEqualTo(10));
    });

    test('PushMessage conserva metadatos y fecha de recepción', () {
      final now = DateTime(2026, 12, 3, 19, 0);
      final msg = PushMessage(
        id: 'msg-1',
        title: 'Ruta actualizada',
        body: 'Tu unidad está cerca',
        data: const {'rutaId': 'R-10'},
        receivedAt: now,
      );

      expect(msg.id, 'msg-1');
      expect(msg.title, 'Ruta actualizada');
      expect(msg.data['rutaId'], 'R-10');
      expect(msg.receivedAt, now);
    });

    test('AccountDeletionResult refleja estado eliminado y mensaje', () {
      const ok = AccountDeletionResult(deleted: true, message: 'Eliminada');
      const fail = AccountDeletionResult(deleted: false, message: 'Error');

      expect(ok.deleted, isTrue);
      expect(fail.deleted, isFalse);
      expect(fail.message, 'Error');
    });

    test('RecomendacionRequest serializa solo campos no vacíos', () {
      const req = RecomendacionRequest(
        origen: 'UTTT',
        destino: 'Centro Tula',
        horario: ' 08:30 ',
        preferencias: ['Ruta más rápida', 'Menor costo'],
      );

      final json = req.toJson();
      expect(json['origen'], 'UTTT');
      expect(json['destino'], 'Centro Tula');
      expect(json['horaSalidaDeseada'], '08:30');
      expect(json['preferencia'], 'Ruta más rápida, Menor costo');
    });
  });
}
