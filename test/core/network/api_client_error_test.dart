import 'package:bustrack_mobile/core/network/api_client.dart';
import 'package:bustrack_mobile/core/network/api_exceptions.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';

/// Verifica el mapeo real de errores HTTP de Dio a excepciones de dominio.
void main() {
  ApiClient clientWith(FakeReply reply) {
    final adapter = FakeHttpAdapter([reply]);
    final dio = Dio()..httpClientAdapter = adapter;
    return ApiClient.forTesting(dio);
  }

  group('ApiClient — mapeo de errores HTTP', () {
    test('400 devuelve BadRequestException con mensaje del servidor', () async {
      final client =
          clientWith(const FakeReply(400, {'mensaje': 'Dato inválido'}));
      await expectLater(
        client.get('/api/v1/rutas'),
        throwsA(isA<BadRequestException>()
            .having((e) => e.message, 'message', 'Dato inválido')),
      );
    });

    test('401 sin mensaje usa texto de credenciales/sesión', () async {
      final client = clientWith(const FakeReply(401, {'otro': 'x'}));
      await expectLater(
        client.get('/api/v1/usuarios/me'),
        throwsA(isA<UnauthorizedException>().having(
          (e) => e.message,
          'message',
          contains('Credenciales incorrectas'),
        )),
      );
    });

    test('403 devuelve ForbiddenException', () async {
      final client = clientWith(const FakeReply(403, {}));
      await expectLater(
        client.get('/api/v1/admin'),
        throwsA(isA<ForbiddenException>()),
      );
    });

    test('404 devuelve NotFoundException', () async {
      final client = clientWith(const FakeReply(404, {}));
      await expectLater(
        client.get('/api/v1/rutas/x'),
        throwsA(isA<NotFoundException>()),
      );
    });

    test('409 devuelve ConflictException', () async {
      final client =
          clientWith(const FakeReply(409, {'message': 'Correo ya registrado'}));
      await expectLater(
        client.post('/api/v1/auth/registro'),
        throwsA(isA<ConflictException>()
            .having((e) => e.message, 'message', 'Correo ya registrado')),
      );
    });

    test('429 devuelve RateLimitException', () async {
      final client = clientWith(const FakeReply(429, {}));
      await expectLater(
        client.post('/api/v1/auth/login'),
        throwsA(isA<RateLimitException>()),
      );
    });

    test('500 devuelve ServerException', () async {
      final client = clientWith(const FakeReply(500, {}));
      await expectLater(
        client.get('/api/v1/rutas'),
        throwsA(isA<ServerException>()),
      );
    });

    test('502 y 503 también son ServerException', () async {
      await expectLater(
        clientWith(const FakeReply(502, {})).get('/health'),
        throwsA(isA<ServerException>()),
      );
      await expectLater(
        clientWith(const FakeReply(503, {})).get('/health'),
        throwsA(isA<ServerException>()),
      );
    });

    test('código no mapeado devuelve ApiException con statusCode', () async {
      final client =
          clientWith(const FakeReply(418, {'title': 'Soy una tetera'}));
      await expectLater(
        client.get('/api/v1/rutas'),
        throwsA(isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 418)
            .having((e) => e.message, 'message', 'Soy una tetera')),
      );
    });

    test('error de conexión devuelve NetworkException', () async {
      final client = clientWith(FakeReply(
        0,
        null,
        error: DioException(
          requestOptions: RequestOptions(path: '/health'),
          type: DioExceptionType.connectionError,
        ),
      ));
      await expectLater(
        client.get('/health'),
        throwsA(isA<NetworkException>()),
      );
    });

    test('DELETE propaga el error de transporte procesado', () async {
      final client = clientWith(const FakeReply(404, {}));
      await expectLater(
        client.delete('/api/v1/usuarios/me'),
        throwsA(isA<NotFoundException>()),
      );
    });

    test('PUT propaga el error de transporte procesado', () async {
      final client = clientWith(const FakeReply(400, {'mensaje': 'Inválido'}));
      await expectLater(
        client.put('/api/v1/usuarios/me'),
        throwsA(isA<BadRequestException>()),
      );
    });
  });
}
