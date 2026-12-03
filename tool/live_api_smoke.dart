// Prueba E2E de solo lectura (y dos POST anónimos) contra la API desplegada.
//
// Uso:
//   dart run tool/live_api_smoke.dart
//   dart run tool/live_api_smoke.dart https://otro-host
//
// No crea usuarios, no modifica datos y no requiere credenciales. Falla con
// código distinto de cero si algún contrato deja de cumplirse.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

const _defaultBase =
    'https://bustrack-api.wonderfulpebble-cdcb3396.northcentralus.azurecontainerapps.io';
const _rutaId = '0121f5be-69c1-5b5c-b113-4207db7409eb';

Future<void> main(List<String> args) async {
  final base = (args.isNotEmpty ? args.first : _defaultBase).replaceAll(
    RegExp(r'/$'),
    '',
  );
  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20)
    ..idleTimeout = const Duration(seconds: 5);

  var failures = 0;

  Future<(int, String)> request(
    String method,
    String path, {
    Object? body,
    Map<String, String>? headers,
  }) async {
    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        final req = await client.openUrl(method, Uri.parse('$base$path'));
        req.headers.set(HttpHeaders.acceptHeader, 'application/json');
        if (body != null) {
          req.headers.contentType = ContentType.json;
          req.write(jsonEncode(body));
        }
        headers?.forEach(req.headers.set);
        final res = await req.close().timeout(const Duration(seconds: 90));
        final text = await utf8.decoder.bind(res).join();
        // La API en Azure Container Apps devuelve 500 transitorios bajo
        // arranque en frío: reintentar sin ocultar el fallo final.
        if (res.statusCode >= 500 && attempt < 3) {
          await Future<void>.delayed(const Duration(seconds: 3));
          continue;
        }
        return (res.statusCode, text);
      } on Exception {
        if (attempt == 3) rethrow;
        await Future<void>.delayed(const Duration(seconds: 3));
      }
    }
    throw StateError('sin respuesta para $path');
  }

  void check(String name, bool ok, [String detail = '']) {
    if (ok) {
      stdout.writeln('  OK   $name${detail.isEmpty ? '' : ' — $detail'}');
    } else {
      failures++;
      stdout.writeln('  FAIL $name${detail.isEmpty ? '' : ' — $detail'}');
    }
  }

  Future<Map<String, dynamic>> getJson(String path,
      {int expected = 200}) async {
    final (status, text) = await request('GET', path);
    check('GET $path', status == expected, 'HTTP $status');
    if (status != expected) return const {};
    final decoded = jsonDecode(text);
    return decoded is Map<String, dynamic> ? decoded : const {};
  }

  Future<List<dynamic>> getList(String path, {int expected = 200}) async {
    final (status, text) = await request('GET', path);
    check('GET $path', status == expected, 'HTTP $status');
    if (status != expected) return const [];
    final decoded = jsonDecode(text);
    return decoded is List ? decoded : const [];
  }

  stdout.writeln('BusTrack E2E — API: $base');

  final (healthStatus, _) = await request('GET', '/health');
  check('GET /health', healthStatus == 200, 'HTTP $healthStatus');

  final ready = await getJson('/health/ready');
  if (ready.isNotEmpty) {
    final results = ready['results'];
    check(
      'GET /health/ready (mongo/redis/assembly)',
      results is Map &&
          results['mongodb'] == 'Healthy' &&
          results['redis'] == 'Healthy' &&
          results['assembly'] == 'Healthy',
      '$results',
    );
  }

  final empresas = await getJson('/api/v1/empresas');
  final empresaItems = empresas['Items'] ?? empresas['items'];
  check(
    'GET /api/v1/empresas devuelve catálogo',
    empresaItems is List && empresaItems.isNotEmpty,
    '${empresaItems is List ? empresaItems.length : 0} empresas',
  );

  final rutasPage = await getJson('/api/v1/rutas?pagina=1&tamanoPagina=100');
  final rutasItems = rutasPage['items'];
  check(
    'GET /api/v1/rutas pagina y total',
    rutasItems is List &&
        rutasItems.length == 100 &&
        (rutasPage['totalRegistros'] as num?)?.toInt() == 439,
    'total=${rutasPage['totalRegistros']} pagina=${rutasItems is List ? rutasItems.length : 0}',
  );

  final detalle = await getJson('/api/v1/rutas/$_rutaId');
  check(
    'GET /api/v1/rutas/{id} detalle',
    detalle['TiempoTotalEstimadoMin'] == 89 &&
        detalle['DistanciaTotalKm'] == 27.8,
    'tiempo=${detalle['TiempoTotalEstimadoMin']} km=${detalle['DistanciaTotalKm']}',
  );

  final paradas = await getJson('/api/v1/rutas/$_rutaId/paradas');
  final paradasList = paradas['paradas'];
  check(
    'GET /api/v1/rutas/{id}/paradas (objeto con paradas)',
    paradasList is List &&
        paradasList.length == 46 &&
        paradasList.first['Orden'] == 1,
    '${paradasList is List ? paradasList.length : 0} paradas',
  );

  final geometria = await getJson('/api/v1/rutas/$_rutaId/geometria');
  final trazo = geometria['TrazoGeoJson'];
  final coords =
      trazo is Map ? trazo['Coordinates'] ?? trazo['coordinates'] : null;
  check(
    'GET /api/v1/rutas/{id}/geometria (LineString)',
    coords is List && coords.isNotEmpty,
    '${coords is List ? coords.length : 0} puntos',
  );

  final autocompletar =
      await getList('/api/v1/paradas/autocompletar?q=Indios&limite=3');
  check(
    'GET /api/v1/paradas/autocompletar',
    autocompletar.isNotEmpty &&
        autocompletar.first['Id'] != null &&
        autocompletar.first['Latitud'] != null,
    '${autocompletar.length} sugerencias',
  );

  final cercanas = await getList(
      '/api/v1/paradas/cercanas?lat=19.4326&lon=-99.1332&radioKm=1');
  check(
    'GET /api/v1/paradas/cercanas',
    cercanas.isNotEmpty && cercanas.first['Id'] != null,
    '${cercanas.length} paradas',
  );

  final buscar = await getJson(
    '/api/v1/rutas/buscar'
    '?paradaOrigenId=PAR_cdmx_gtfs_principal_B_0300L1-INDIOSVERDES'
    '&paradaDestinoId=PAR_cdmx_gtfs_principal_B_0300L1-CAMINERO',
  );
  final alternativas = buscar['Alternativas'] ?? buscar['alternativas'];
  check(
    'GET /api/v1/rutas/buscar por paradas',
    alternativas is List && alternativas.isNotEmpty,
    '${alternativas is List ? alternativas.length : 0} alternativas',
  );

  final tarifa = await getJson(
    '/api/v1/tarifas/calcular?rutaId=$_rutaId'
    '&paradaSubidaId=PAR_cdmx_gtfs_principal_B_0300L1-INDIOSVERDES'
    '&paradaBajadaId=PAR_cdmx_gtfs_principal_B_0300L1-CAMINERO',
  );
  check(
    'GET /api/v1/tarifas/calcular',
    tarifa['RutaId'] == _rutaId && tarifa['Moneda'] == 'MXN',
    'monto=${tarifa['TarifaFinalMxn']}',
  );

  final categorias = await getList('/api/v1/destinos/categorias');
  check(
    'GET /api/v1/destinos/categorias',
    categorias.isNotEmpty && categorias.first['Categoria'] != null,
    '${categorias.length} categorías',
  );

  final siguiente = await getJson('/api/v1/horarios/siguiente?rutaId=$_rutaId');
  check(
    'GET /api/v1/horarios/siguiente',
    siguiente['RutaId'] == _rutaId,
    'hora=${siguiente['HoraConsulta']}',
  );

  final catalogos = await getJson('/api/v1/catalogos/estado-actualizacion');
  check(
    'GET /api/v1/catalogos/estado-actualizacion',
    catalogos['TotalRutas'] == 439 && catalogos['TotalParadas'] == 12813,
    'rutas=${catalogos['TotalRutas']} paradas=${catalogos['TotalParadas']}',
  );

  final (recStatus, recText) = await request(
    'POST',
    '/api/v1/recomendaciones',
    body: {
      'origen': 'Indios Verdes',
      'destino': 'El Caminero',
      'preferencia': 'menor tiempo',
    },
  );
  var recOk = false;
  var recDetail = 'HTTP $recStatus';
  if (recStatus == 200) {
    final rec = jsonDecode(recText);
    if (rec is Map) {
      recOk = rec['RecomendacionId'] != null &&
          rec['RutasSugeridas'] is List &&
          (rec['Explicacion'] as String?)?.isNotEmpty == true;
      recDetail =
          'fuente=${rec['FuenteDatos']} rutas=${(rec['RutasSugeridas'] as List).length}';
    }
  }
  check('POST /api/v1/recomendaciones (GenAI grounded)', recOk, recDetail);

  final (telStatus, telText) = await request(
    'POST',
    '/api/v1/telemetria/inferencia',
    body: {
      'ViajeId': 'audit-smoke',
      'RutaId': _rutaId,
      'IntervaloMuestreoMs': 200,
      'Muestras': [
        for (var i = 0; i < 8; i++)
          {
            'TimestampRelativoMs': i * 200,
            'AccelX': 0.1 * i,
            'AccelY': 0.05 * i,
            'AccelZ': 9.8,
          },
      ],
    },
  );
  var telOk = false;
  var telDetail = 'HTTP $telStatus';
  if (telStatus == 200) {
    final tel = jsonDecode(telText);
    if (tel is Map) {
      telOk = tel['Clasificacion'] != null &&
          (tel['Confianza'] as num?) != null &&
          (tel['TotalMuestrasProcesadas'] as num?)?.toInt() == 8;
      telDetail = 'clase=${tel['Clasificacion']} conf=${tel['Confianza']}';
    }
  }
  check('POST /api/v1/telemetria/inferencia (ML)', telOk, telDetail);

  final (protectedStatus, _) = await request('GET', '/api/v1/viajes');
  check(
    'GET /api/v1/viajes sin JWT responde 401',
    protectedStatus == 401,
    'HTTP $protectedStatus',
  );

  final (loginStatus, _) = await request(
    'POST',
    '/api/v1/auth/login',
    body: {'correo': 'audit-nonexistent@example.invalid', 'password': 'x'},
  );
  check(
    'POST /api/v1/auth/login inválido responde 401',
    loginStatus == 401,
    'HTTP $loginStatus',
  );

  client.close(force: true);
  stdout.writeln(
    failures == 0
        ? '\nE2E OK: 0 fallos'
        : '\nE2E FALLIDO: $failures comprobaciones',
  );
  exit(failures == 0 ? 0 : 1);
}
