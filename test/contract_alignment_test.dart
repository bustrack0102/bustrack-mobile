import 'package:bustrack_mobile/features/auth/data/models/user_model.dart';
import 'package:bustrack_mobile/features/routes/data/models/api_models.dart';
import 'package:bustrack_mobile/features/routes/data/recomendaciones_remote_data_source.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Contratos API <-> Flutter', () {
    test(
        'DestinoTuristicoModel interpreta respuesta real PascalCase de /api/v1/destinos',
        () {
      final json = <String, dynamic>{
        'Id': 'hidalgo_destino_001',
        'Nombre': 'Tasquillo Centro',
        'Categoria': 'Punto de Interés Urbano',
        'Municipio': 'Pachuca de Soto',
        'Descripcion': null,
        'ParadaCercanaId': 'hidalgo_osm_node_1868437089',
        'Latitud': 20.5516349,
        'Longitud': -99.311829,
        'CalificacionPromedio': 0,
      };

      final destino = DestinoTuristicoModel.fromJson(json);

      expect(destino.id, 'hidalgo_destino_001');
      expect(destino.nombre, 'Tasquillo Centro');
      expect(destino.categoria, 'Punto de Interés Urbano');
      expect(destino.latitud, closeTo(20.5516349, 0.0001));
      expect(destino.longitud, closeTo(-99.311829, 0.0001));
    });

    test(
        'RecomendacionRequest serializa horaSalidaDeseada y preferencia como string',
        () {
      const req = RecomendacionRequest(
        origen: 'Tula Centro',
        destino: 'UTTT',
        horario: '08:30',
        preferencias: ['Más rápida', 'Económica'],
      );

      final payload = req.toJson();

      expect(payload['origen'], 'Tula Centro');
      expect(payload['destino'], 'UTTT');
      expect(payload['horaSalidaDeseada'], '08:30');
      expect(payload['preferencia'], 'Más rápida, Económica');
      expect(payload.containsKey('horario'), isFalse);
      expect(payload.containsKey('preferencias'), isFalse);
    });

    test(
        'RecomendacionResponse interpreta respuesta real PascalCase con RutaSugeridaDto',
        () {
      final apiResponse = <String, dynamic>{
        'RecomendacionId': 'REC-001',
        'Explicacion': 'Toma la ruta AVM directo hacia El Carmen.',
        'FuenteDatos': 'BusTrackDB_Import',
        'GeneradoEn': '2026-12-01T18:00:00Z',
        'RutasSugeridas': [
          {
            'RutaId': '10000000-0000-0000-0000-000000000001',
            'Codigo': 'R-01',
            'Nombre': 'Tula - UTTT',
            'TarifaEstimadaMxn': 14.5,
            'TiempoEstimadoMinutos': 22,
            'ParadaAbordaje': 'Central Tula',
            'ParadaDescenso': 'UTTT',
          },
        ],
      };

      final parsed = RecomendacionResponse.fromJson(apiResponse);

      expect(parsed.id, 'REC-001');
      expect(parsed.recomendacion, 'Toma la ruta AVM directo hacia El Carmen.');
      expect(parsed.rutasSugeridas, ['R-01 · Tula - UTTT']);
      expect(parsed.tiempoEstimado, '22 min');
      expect(parsed.costoAproximadoMxn, 14.5);
      expect(parsed.fechaCreacion, '2026-12-01T18:00:00Z');
    });

    test('AuthResponseModel interpreta AuthResponseDto de registro y login',
        () {
      final apiResponse = <String, dynamic>{
        'usuario': {
          'id': '06fb146e-1571-5629-ab52-284b88d0eac6',
          'nombreCompleto': 'Pasajero Prueba',
          'correo': 'pasajero@uttt.edu.mx',
          'rol': 'Usuario',
        },
        'accessToken': 'jwt.token.value',
        'refreshToken': 'refresh.token.value',
        'expiraEnSegundos': 900,
      };

      final parsed = AuthResponseModel.fromJson(apiResponse);

      expect(parsed.accessToken, 'jwt.token.value');
      expect(parsed.refreshToken, 'refresh.token.value');
      expect(parsed.expiraEnSegundos, 900);
      expect(parsed.usuario, isNotNull);
      expect(parsed.usuario!.rol, 'Usuario');
    });
  });
}
