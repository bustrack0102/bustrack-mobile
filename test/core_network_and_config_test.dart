import 'package:bustrack_mobile/core/config/api_config.dart';
import 'package:bustrack_mobile/core/map/map_utils.dart';
import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/core/network/api_exceptions.dart';
import 'package:bustrack_mobile/core/network/json_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiConfig - Entornos y Endpoints', () {
    tearDown(() {
      ApiConfig.currentEnvironment = ApiEnvironment.azureContainerApps;
    });

    test('Entorno azureContainerApps usa HTTPS oficial', () {
      ApiConfig.currentEnvironment = ApiEnvironment.azureContainerApps;
      expect(ApiConfig.baseUrl, startsWith('https://'));
      expect(ApiConfig.baseUrl, contains('azurecontainerapps.io'));
    });

    test('Entorno produccion usa HTTPS api.bustrack.lat', () {
      ApiConfig.currentEnvironment = ApiEnvironment.produccion;
      expect(ApiConfig.baseUrl, 'https://api.bustrack.lat');
    });

    test('Entorno desarrollo usa https://localhost:5001', () {
      ApiConfig.currentEnvironment = ApiEnvironment.desarrollo;
      expect(ApiConfig.baseUrl, 'https://localhost:5001');
    });

    test('Entorno dockerLocal usa http://localhost:8080', () {
      ApiConfig.currentEnvironment = ApiEnvironment.dockerLocal;
      expect(ApiConfig.baseUrl, 'http://localhost:8080');
    });

    test('apiVersion y timeouts están en rangos válidos', () {
      expect(ApiConfig.apiVersion, '1.0');
      expect(ApiConfig.connectTimeoutSeconds, greaterThanOrEqualTo(5));
      expect(ApiConfig.receiveTimeoutSeconds, greaterThanOrEqualTo(5));
    });

    final endpoints = <String, String>{
      'login': ApiConfig.login,
      'registro': ApiConfig.registro,
      'refresh': ApiConfig.refresh,
      'logout': ApiConfig.logout,
      'recuperarPassword': ApiConfig.recuperarPassword,
      'restablecerPassword': ApiConfig.restablecerPassword,
      'usuarioMe': ApiConfig.usuarioMe,
      'empresas': ApiConfig.empresas,
      'empresasAutocompletar': ApiConfig.empresasAutocompletar,
      'empresasComparar': ApiConfig.empresasComparar,
      'mediosTransporte': ApiConfig.mediosTransporte,
      'paradas': ApiConfig.paradas,
      'paradasAutocompletar': ApiConfig.paradasAutocompletar,
      'paradasCercanas': ApiConfig.paradasCercanas,
      'rutas': ApiConfig.rutas,
      'rutasBuscar': ApiConfig.rutasBuscar,
      'rutasAutocompletar': ApiConfig.rutasAutocompletar,
      'mapaElementos': ApiConfig.mapaElementos,
      'horarios': ApiConfig.horarios,
      'horariosSiguiente': ApiConfig.horariosSiguiente,
      'tarifas': ApiConfig.tarifas,
      'tarifasCalcular': ApiConfig.tarifasCalcular,
      'sensoresLotes': ApiConfig.sensoresLotes,
      'telemetriaInferencia': ApiConfig.telemetriaInferencia,
      'recomendaciones': ApiConfig.recomendaciones,
      'recomendacionesHistorial': ApiConfig.recomendacionesHistorial,
      'dispositivos': ApiConfig.dispositivos,
      'dispositivosMios': ApiConfig.dispositivosMios,
      'moderacion': ApiConfig.moderacion,
      'moderacionArchivo': ApiConfig.moderacionArchivo,
    };

    for (final entry in endpoints.entries) {
      test('Endpoint ${entry.key} inicia con /api/v1/', () {
        expect(entry.value, startsWith('/api/v1/'));
        expect(entry.value, isNot(contains(' ')));
      });
    }
  });

  group('JsonUtils - Lectura tolerante PascalCase y camelCase', () {
    test('jsonValue encuentra clave exacta', () {
      expect(jsonValue({'Nombre': 'Tula'}, 'Nombre'), 'Tula');
    });

    test('jsonValue ignora mayúsculas y minúsculas', () {
      expect(jsonValue({'nombreCompleto': 'Ana'}, 'NombreCompleto'), 'Ana');
      expect(jsonValue({'NombreCompleto': 'Ana'}, 'nombrecompleto'), 'Ana');
    });

    test('jsonValue retorna null si no existe clave', () {
      expect(jsonValue({'a': 1}, 'b'), isNull);
    });

    test('jsonValueAny retorna primera clave coincidente', () {
      expect(jsonValueAny({'Codigo': 'R1'}, ['codigo', 'code']), 'R1');
      expect(jsonValueAny({'code': 'R2'}, ['codigo', 'code']), 'R2');
      expect(jsonValueAny({'x': 1}, ['a', 'b']), isNull);
    });

    test('asJsonMap normaliza Map<dynamic, dynamic>', () {
      final raw = <dynamic, dynamic>{1: 'uno', 'dos': 2};
      final map = asJsonMap(raw);
      expect(map, isNotNull);
      expect(map!['1'], 'uno');
      expect(map['dos'], 2);
    });

    test('asJsonMap retorna null para no-mapas', () {
      expect(asJsonMap('texto'), isNull);
      expect(asJsonMap(42), isNull);
      expect(asJsonMap(null), isNull);
    });

    test('asJsonList normaliza listas y rechaza otros tipos', () {
      expect(asJsonList([1, 2, 3]), hasLength(3));
      expect(asJsonList({'a': 1}), isNull);
      expect(asJsonList(null), isNull);
    });

    test('jsonString convierte valores no vacíos y retorna null en vacíos', () {
      expect(jsonString({'id': 123}, 'id'), '123');
      expect(jsonString({'id': ''}, 'id'), isNull);
      expect(jsonString({}, 'id'), isNull);
    });

    test('jsonStringAny busca entre alias', () {
      expect(jsonStringAny({'Nombre': 'UTTT'}, ['name', 'Nombre']), 'UTTT');
      expect(jsonStringAny({'Nombre': ''}, ['name', 'Nombre']), isNull);
    });

    test('jsonDouble parsea num y String numérico', () {
      expect(jsonDouble({'lat': 20.05}, 'lat'), closeTo(20.05, 0.0001));
      expect(jsonDouble({'lat': '20.05'}, 'lat'), closeTo(20.05, 0.0001));
      expect(jsonDouble({'lat': 'abc'}, 'lat'), isNull);
      expect(jsonDouble({'lat': null}, 'lat'), isNull);
    });
  });

  group('ApiExceptions - Códigos HTTP y mensajes', () {
    test('BadRequestException tiene statusCode 400', () {
      final ex = BadRequestException(message: 'Inválido');
      expect(ex.statusCode, 400);
      expect(ex.toString(), 'Inválido');
    });

    test('UnauthorizedException tiene statusCode 401', () {
      final ex = UnauthorizedException(message: 'No autorizado');
      expect(ex.statusCode, 401);
    });

    test('ForbiddenException tiene statusCode 403', () {
      final ex = ForbiddenException(message: 'Prohibido');
      expect(ex.statusCode, 403);
    });

    test('NotFoundException tiene statusCode 404', () {
      final ex = NotFoundException(message: 'No encontrado');
      expect(ex.statusCode, 404);
    });

    test('ConflictException tiene statusCode 409', () {
      final ex = ConflictException(message: 'Conflicto');
      expect(ex.statusCode, 409);
    });

    test('RateLimitException tiene statusCode 429', () {
      final ex = RateLimitException(message: 'Límite excedido');
      expect(ex.statusCode, 429);
    });

    test('ServerException tiene statusCode 500', () {
      final ex = ServerException(message: 'Error servidor');
      expect(ex.statusCode, 500);
    });

    test('NetworkException tiene statusCode 0', () {
      final ex = NetworkException(message: 'Sin red');
      expect(ex.statusCode, 0);
    });
  });

  group('GeoPoint y MapUtils - Coordenadas de Hidalgo y CDMX', () {
    test('GeoPoint válido dentro de rangos geográficos', () {
      const p = GeoPoint(20.0525, -99.3422);
      expect(p.isValid, isTrue);
      expect(p.isUsable, isTrue);
    });

    test('GeoPoint en (0, 0) es válido pero no usable como parada', () {
      const p = GeoPoint(0, 0);
      expect(p.isValid, isTrue);
      expect(p.isUsable, isFalse);
    });

    test('GeoPoint fuera de rango latitud > 90 es inválido', () {
      const p = GeoPoint(95.0, -99.34);
      expect(p.isValid, isFalse);
    });

    test('GeoPoint fuera de rango longitud < -180 es inválido', () {
      const p = GeoPoint(20.05, -185.0);
      expect(p.isValid, isFalse);
    });

    test('Distancia entre Tula Centro y UTTT es positiva y acotada', () {
      const tula = GeoPoint(20.0525, -99.3422);
      const uttt = GeoPoint(20.0680, -99.3540);
      final km = MapUtils.distanceKm(tula, uttt);
      expect(km, greaterThan(1.0));
      expect(km, lessThan(5.0));
    });

    test('Distancia entre un punto y sí mismo es 0', () {
      const p = GeoPoint(19.4326, -99.1332);
      expect(MapUtils.distanceKm(p, p), closeTo(0.0, 0.0001));
    });

    test('formatDistance formatea metros debajo de 1 km y km arriba de 1 km',
        () {
      expect(MapUtils.formatDistance(0.25), contains('m'));
      expect(MapUtils.formatDistance(2.5), contains('km'));
    });
  });
}
