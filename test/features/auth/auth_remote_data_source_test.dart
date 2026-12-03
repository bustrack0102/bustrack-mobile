import 'package:bustrack_mobile/core/config/api_config.dart';
import 'package:bustrack_mobile/core/network/api_client.dart';
import 'package:bustrack_mobile/features/auth/data/auth_remote_data_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  late FakeHttpAdapter adapter;
  late AuthRemoteDataSource dataSource;

  AuthRemoteDataSource build(List<FakeReply> replies) {
    adapter = FakeHttpAdapter(replies);
    final dio = Dio()..httpClientAdapter = adapter;
    return AuthRemoteDataSource(apiClient: ApiClient.forTesting(dio));
  }

  const userJson = {
    'id': 'usr-1',
    'nombreCompleto': 'Ana Pérez',
    'correo': 'ana@example.com',
    'rol': 'Usuario',
  };

  group('AuthRemoteDataSource — contratos reales de autenticación', () {
    test('login recorta el correo y deserializa tokens y usuario', () async {
      dataSource = build([
        const FakeReply(200, {
          'accessToken': 'access-1',
          'refreshToken': 'refresh-1',
          'expiraEnSegundos': 3600,
          'usuario': userJson,
        }),
      ]);

      final response = await dataSource.login(
        correo: '  ana@example.com ',
        password: 'secreta',
      );

      expect(response.accessToken, 'access-1');
      expect(response.refreshToken, 'refresh-1');
      expect(response.expiraEnSegundos, 3600);
      expect(response.usuario?.nombreCompleto, 'Ana Pérez');
      expect(adapter.requests.single.path, ApiConfig.login);
      expect(adapter.requests.single.data['correo'], 'ana@example.com');
      expect(adapter.requests.single.data['dispositivoInfo'],
          'BusTrack Mobile App');
    });

    test('login sin bloque usuario deja usuario nulo', () async {
      dataSource = build([
        const FakeReply(200, {'accessToken': 'a', 'refreshToken': 'r'}),
      ]);

      final response = await dataSource.login(
        correo: 'x@y.com',
        password: 'p',
      );

      expect(response.usuario, isNull);
      expect(response.accessToken, 'a');
    });

    test('registro envía aceptación de aviso y confirmación', () async {
      dataSource = build([
        const FakeReply(201, {
          'accessToken': 'a',
          'refreshToken': 'r',
          'usuario': userJson,
        }),
      ]);

      final response = await dataSource.registro(
        nombreCompleto: ' Ana Pérez ',
        correo: ' ana@example.com ',
        password: 'Secreta1!',
        confirmacionPassword: 'Secreta1!',
        aceptaAvisoPrivacidad: true,
      );

      final body = adapter.requests.single.data as Map<String, dynamic>;
      expect(body['nombreCompleto'], 'Ana Pérez');
      expect(body['aceptaAvisoPrivacidad'], isTrue);
      expect(body['confirmacionPassword'], 'Secreta1!');
      expect(response.usuario?.correo, 'ana@example.com');
    });

    test('logout envía refresh token sin cerrar otros dispositivos', () async {
      dataSource = build([const FakeReply(204, null)]);

      await dataSource.logout('refresh-xyz');

      final body = adapter.requests.single.data as Map<String, dynamic>;
      expect(adapter.requests.single.path, ApiConfig.logout);
      expect(body['refreshToken'], 'refresh-xyz');
      expect(body['cerrarTodosLosDispositivos'], isFalse);
    });

    test('getPerfilMe deserializa el usuario autenticado', () async {
      dataSource = build([const FakeReply(200, userJson)]);

      final user = await dataSource.getPerfilMe();

      expect(user.id, 'usr-1');
      expect(adapter.requests.single.path, ApiConfig.usuarioMe);
    });

    test('solicitarRecuperacionPassword no propaga errores del servidor',
        () async {
      dataSource = build([
        const FakeReply(500, {'mensaje': 'fallo'})
      ]);

      await expectLater(
        dataSource.solicitarRecuperacionPassword('  ana@example.com '),
        completes,
      );
      expect(adapter.requests.single.data['correo'], 'ana@example.com');
    });

    test('restablecerPassword recorta correo y token', () async {
      dataSource = build([const FakeReply(200, {})]);

      await dataSource.restablecerPassword(
        correo: ' ana@example.com ',
        token: ' 123456 ',
        nuevaPassword: 'Nueva1!',
        confirmacionPassword: 'Nueva1!',
      );

      final body = adapter.requests.single.data as Map<String, dynamic>;
      expect(body['correo'], 'ana@example.com');
      expect(body['token'], '123456');
    });

    test('updatePerfilMe solo envía contraseñas cuando están presentes',
        () async {
      dataSource = build([
        const FakeReply(200, {
          'id': 'usr-1',
          'nombreCompleto': 'Ana Actualizada',
          'correo': 'ana@example.com',
          'rol': 'Usuario',
        }),
      ]);

      final updated = await dataSource.updatePerfilMe(
        nombreCompleto: 'Ana Actualizada',
        correo: 'ana@example.com',
        passwordActual: '',
        nuevaPassword: null,
      );

      final body = adapter.requests.single.data as Map<String, dynamic>;
      expect(body.containsKey('passwordActual'), isFalse);
      expect(body.containsKey('nuevaPassword'), isFalse);
      expect(updated.nombreCompleto, 'Ana Actualizada');
    });

    test('deleteCuentaMe envía la contraseña de confirmación', () async {
      dataSource = build([const FakeReply(204, null)]);

      await dataSource.deleteCuentaMe(passwordConfirmacion: 'Secreta1!');

      expect(adapter.requests.single.method, 'DELETE');
      expect(
        adapter.requests.single.data['passwordConfirmacion'],
        'Secreta1!',
      );
    });
  });
}
