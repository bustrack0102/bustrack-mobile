import 'package:bustrack_mobile/core/network/api_client.dart';
import 'package:bustrack_mobile/features/profile/data/consentimientos_remote_data_source.dart';
import 'package:bustrack_mobile/features/profile/data/dispositivos_remote_data_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  ApiClient clientWith(List<FakeReply> replies) {
    final adapter = FakeHttpAdapter(replies);
    final dio = Dio()..httpClientAdapter = adapter;
    return ApiClient.forTesting(dio);
  }

  group('ConsentimientosRemoteDataSource', () {
    test('getMiConsentimiento deserializa camelCase', () async {
      final ds = ConsentimientosRemoteDataSource(
        apiClient: clientWith([
          const FakeReply(200, {
            'usuarioId': 'usr-1',
            'activo': true,
            'versionAviso': '2.1',
            'fechaActualizacion': '2026-11-01T10:00:00Z',
          }),
        ]),
      );

      final consent = await ds.getMiConsentimiento();

      expect(consent?.usuarioId, 'usr-1');
      expect(consent?.activo, isTrue);
      expect(consent?.versionAviso, '2.1');
      expect(consent?.fechaActualizacion, isNotNull);
    });

    test('getMiConsentimiento tolera PascalCase', () async {
      final ds = ConsentimientosRemoteDataSource(
        apiClient: clientWith([
          const FakeReply(200, {'UsuarioId': 'usr-2', 'Activo': true}),
        ]),
      );

      final consent = await ds.getMiConsentimiento();

      expect(consent?.usuarioId, 'usr-2');
      expect(consent?.activo, isTrue);
      expect(consent?.versionAviso, '1.0');
    });

    test('getMiConsentimiento devuelve null ante respuesta no válida',
        () async {
      final ds = ConsentimientosRemoteDataSource(
        apiClient: clientWith([
          const FakeReply(200, [1, 2, 3])
        ]),
      );

      expect(await ds.getMiConsentimiento(), isNull);
    });

    test('getMiConsentimiento devuelve null si la API falla', () async {
      final ds = ConsentimientosRemoteDataSource(
        apiClient: clientWith([const FakeReply(500, {})]),
      );

      expect(await ds.getMiConsentimiento(), isNull);
    });

    test('otorgarConsentimiento envía aceptación y versión', () async {
      final adapter = FakeHttpAdapter([
        const FakeReply(200, {
          'usuarioId': 'usr-1',
          'activo': true,
          'versionAviso': '2.1',
        }),
      ]);
      final dio = Dio()..httpClientAdapter = adapter;
      final ds = ConsentimientosRemoteDataSource(
        apiClient: ApiClient.forTesting(dio),
      );

      final consent = await ds.otorgarConsentimiento(
        aceptaAviso: true,
        versionAviso: '2.1',
      );

      expect(consent.activo, isTrue);
      final body = adapter.requests.single.data as Map<String, dynamic>;
      expect(body['AceptaAviso'], isTrue);
      expect(body['VersionAviso'], '2.1');
    });

    test('revocarConsentimiento usa DELETE del endpoint', () async {
      final adapter = FakeHttpAdapter([const FakeReply(204, null)]);
      final dio = Dio()..httpClientAdapter = adapter;
      final ds = ConsentimientosRemoteDataSource(
        apiClient: ApiClient.forTesting(dio),
      );

      await ds.revocarConsentimiento();

      expect(adapter.requests.single.method, 'DELETE');
    });
  });

  group('DispositivosRemoteDataSource', () {
    test('registrarDispositivo envía token y plataforma', () async {
      final adapter = FakeHttpAdapter([
        const FakeReply(200, {
          'id': 'dev-1',
          'tokenFcm': 'fcm-token',
          'plataforma': 'Android',
        }),
      ]);
      final dio = Dio()..httpClientAdapter = adapter;
      final ds = DispositivosRemoteDataSource(
        apiClient: ApiClient.forTesting(dio),
      );

      final device = await ds.registrarDispositivo(
        tokenFcm: 'fcm-token',
        plataforma: 'Android',
      );

      expect(device?.id, 'dev-1');
      final body = adapter.requests.single.data as Map<String, dynamic>;
      expect(body['tokenFcm'], 'fcm-token');
      expect(body['plataforma'], 'Android');
    });

    test('registrarDispositivo devuelve null si la API falla', () async {
      final ds = DispositivosRemoteDataSource(
        apiClient: clientWith([const FakeReply(500, {})]),
      );

      expect(
        await ds.registrarDispositivo(tokenFcm: 't'),
        isNull,
      );
    });

    test('getMisDispositivos deserializa la lista', () async {
      final ds = DispositivosRemoteDataSource(
        apiClient: clientWith([
          const FakeReply(200, [
            {'id': 'dev-1', 'tokenFcm': 'a', 'plataforma': 'Android'},
            {'id': 'dev-2', 'tokenFcm': 'b', 'plataforma': 'iOS'},
          ]),
        ]),
      );

      final devices = await ds.getMisDispositivos();

      expect(devices, hasLength(2));
      expect(devices.last.plataforma, 'iOS');
    });

    test('getMisDispositivos devuelve lista vacía ante error', () async {
      final ds = DispositivosRemoteDataSource(
        apiClient: clientWith([const FakeReply(500, {})]),
      );

      expect(await ds.getMisDispositivos(), isEmpty);
    });

    test('getMisDispositivos devuelve vacío si el cuerpo no es lista',
        () async {
      final ds = DispositivosRemoteDataSource(
        apiClient: clientWith([
          const FakeReply(200, {'items': []})
        ]),
      );

      expect(await ds.getMisDispositivos(), isEmpty);
    });

    test('eliminarDispositivo true en 204 y false en error', () async {
      final ok = DispositivosRemoteDataSource(
        apiClient: clientWith([const FakeReply(204, null)]),
      );
      final fail = DispositivosRemoteDataSource(
        apiClient: clientWith([const FakeReply(500, {})]),
      );

      expect(await ok.eliminarDispositivo('dev-1'), isTrue);
      expect(await fail.eliminarDispositivo('dev-1'), isFalse);
    });
  });
}
