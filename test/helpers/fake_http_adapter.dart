import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Respuesta programada para [FakeHttpAdapter].
class FakeReply {
  const FakeReply(this.statusCode, this.body, {this.error});

  final int statusCode;
  final Object? body;

  /// Error de transporte a lanzar (por ejemplo un `DioException` de conexión).
  final Object? error;
}

/// Adaptador HTTP simulado para pruebas automatizadas.
///
/// No sustituye servicios en runtime: únicamente permite verificar que los
/// data sources construyen peticiones y parsean respuestas reales de contrato.
class FakeHttpAdapter implements HttpClientAdapter {
  FakeHttpAdapter(List<FakeReply> replies) : _replies = List.of(replies);

  final List<FakeReply> _replies;

  /// Peticiones recibidas, en orden.
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    if (_replies.isEmpty) {
      return _json('{}', 200);
    }
    final reply = _replies.length == 1 ? _replies.first : _replies.removeAt(0);
    final error = reply.error;
    if (error != null) {
      throw error;
    }
    final body = reply.body;
    final text = body == null
        ? ''
        : body is String
            ? body
            : jsonEncode(body);
    return _json(text, reply.statusCode);
  }

  ResponseBody _json(String text, int statusCode) {
    return ResponseBody.fromString(
      text,
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
