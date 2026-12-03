import 'package:bustrack_mobile/core/network/api_client.dart';
import 'package:bustrack_mobile/features/routes/data/recomendaciones_remote_data_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  late FakeHttpAdapter adapter;
  late RecomendacionesRemoteDataSource dataSource;

  RecomendacionesRemoteDataSource build(List<FakeReply> replies) {
    adapter = FakeHttpAdapter(replies);
    final dio = Dio()..httpClientAdapter = adapter;
    return RecomendacionesRemoteDataSource(
      apiClient: ApiClient.forTesting(dio),
    );
  }

  group('RecomendacionesRemoteDataSource — IA generativa', () {
    test('RecomendacionRequest.toJson omite campos vacíos', () {
      const request = RecomendacionRequest(
        origen: 'Central',
        destino: 'Sierra',
        horario: '  ',
        preferencias: [],
      );

      final json = request.toJson();

      expect(json['origen'], 'Central');
      expect(json.containsKey('horaSalidaDeseada'), isFalse);
      expect(json.containsKey('preferencia'), isFalse);
    });

    test('RecomendacionRequest.toJson incluye horario y preferencias', () {
      const request = RecomendacionRequest(
        origen: 'Central',
        destino: 'Sierra',
        horario: '08:00',
        preferencias: ['Menor costo', 'Menos transbordos'],
      );

      final json = request.toJson();

      expect(json['horaSalidaDeseada'], '08:00');
      expect(json['preferencia'], 'Menor costo, Menos transbordos');
    });

    test('RecomendacionResponse.fromJson interpreta rutas estructuradas', () {
      final response = RecomendacionResponse.fromJson({
        'recomendacionId': 'rec-1',
        'explicacion': 'Toma la ruta M-05',
        'generadoEn': '2026-11-01T10:00:00Z',
        'rutasSugeridas': [
          {
            'codigo': 'M-05',
            'nombre': 'Panorámica',
            'tiempoEstimadoMinutos': 45,
            'tarifaEstimadaMxn': 18.5,
          },
        ],
      });

      expect(response.id, 'rec-1');
      expect(response.recomendacion, 'Toma la ruta M-05');
      expect(response.rutasSugeridas.single, 'M-05 · Panorámica');
      expect(response.tiempoEstimado, '45 min');
      expect(response.costoAproximadoMxn, 18.5);
    });

    test('RecomendacionResponse.fromJson acepta rutas como texto simple', () {
      final response = RecomendacionResponse.fromJson({
        'mensaje': 'Usa la ruta 1',
        'rutasSugeridas': ['Ruta 1'],
        'fechaCreacion': '2026-01-01',
      });

      expect(response.recomendacion, 'Usa la ruta 1');
      expect(response.rutasSugeridas, ['Ruta 1']);
    });

    test('solicitarRecomendacion envía payload y deserializa respuesta',
        () async {
      dataSource = build([
        const FakeReply(200, {
          'recomendacionId': 'rec-9',
          'recomendacion': 'Ruta recomendada',
          'rutasSugeridas': <dynamic>[],
          'fechaCreacion': '2026-01-01',
        }),
      ]);

      final response = await dataSource.solicitarRecomendacion(
        const RecomendacionRequest(origen: 'A', destino: 'B'),
      );

      expect(response?.id, 'rec-9');
      expect(adapter.requests.single.data['origen'], 'A');
    });

    test('solicitarRecomendacion devuelve null ante error HTTP', () async {
      dataSource = build([const FakeReply(500, {})]);
      expect(
        await dataSource.solicitarRecomendacion(
          const RecomendacionRequest(origen: 'A', destino: 'B'),
        ),
        isNull,
      );
    });

    test('getHistorial deserializa lista y tolera error', () async {
      dataSource = build([
        const FakeReply(200, [
          {
            'recomendacionId': 'rec-1',
            'recomendacion': 'Primera',
            'fechaCreacion': '2026-01-01',
          },
        ]),
      ]);
      expect((await dataSource.getHistorial()).single.id, 'rec-1');

      dataSource = build([const FakeReply(500, {})]);
      expect(await dataSource.getHistorial(), isEmpty);
    });

    test('enviarRetroalimentacion refleja el código de respuesta', () async {
      final ok = build([const FakeReply(204, null)]);
      expect(
        await ok.enviarRetroalimentacion(recomendacionId: 'rec-1', util: true),
        isTrue,
      );

      final fail = build([const FakeReply(500, {})]);
      expect(
        await fail.enviarRetroalimentacion(
            recomendacionId: 'rec-1', util: false),
        isFalse,
      );
    });
  });
}
