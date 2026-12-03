import 'package:bustrack_mobile/core/network/api_client.dart';
import 'package:bustrack_mobile/features/routes/data/azure_catalog_remote_data_source.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  late FakeHttpAdapter adapter;
  late AzureCatalogRemoteDataSource dataSource;

  AzureCatalogRemoteDataSource build(List<FakeReply> replies) {
    adapter = FakeHttpAdapter(replies);
    final dio = Dio()..httpClientAdapter = adapter;
    return AzureCatalogRemoteDataSource(
      apiClient: ApiClient.forTesting(dio),
    );
  }

  Map<String, dynamic> ruta(int i) => {
        'id': 'ruta-$i',
        'codigo': 'C-$i',
        'nombre': 'Ruta $i',
        'totalParadas': 10,
        'tarifaBaseMxn': 12.5,
      };

  group('AzureCatalogRemoteDataSource — catálogos y paginación', () {
    test('getMediosTransporte deserializa items', () async {
      dataSource = build([
        const FakeReply(200, {
          'items': [
            {'id': 'm1', 'clave': 'BUS', 'nombre': 'Autobús'},
            {'id': 'm2', 'clave': 'COMBI', 'nombre': 'Combi'},
          ],
        }),
      ]);

      final medios = await dataSource.getMediosTransporte();

      expect(medios, hasLength(2));
      expect(medios.first.nombre, 'Autobús');
    });

    test('getEmpresas envía filtros activo/q y deserializa', () async {
      dataSource = build([
        const FakeReply(200, {
          'items': [
            {'id': 'e1', 'nombre': 'Empresa Uno', 'siglas': 'EU1'},
          ],
        }),
      ]);

      final empresas =
          await dataSource.getEmpresas(q: 'Uno', municipio: 'CDMX');

      expect(empresas.single.siglas, 'EU1');
      final query = adapter.requests.single.queryParameters;
      expect(query['q'], 'Uno');
      expect(query['municipio'], 'CDMX');
      expect(query['activo'], isTrue);
    });

    test('checkHealth true con 200 y false con error', () async {
      final ok = build([const FakeReply(200, {})]);
      expect(await ok.checkHealth(), isTrue);

      final fail = build([const FakeReply(503, {})]);
      expect(await fail.checkHealth(), isFalse);
    });

    test('autocompletarParadas no consulta con menos de 2 caracteres',
        () async {
      dataSource = build([const FakeReply(200, [])]);

      final result = await dataSource.autocompletarParadas('a');

      expect(result, isEmpty);
      expect(adapter.requests, isEmpty);
    });

    test('autocompletarParadas envía q y límite 10', () async {
      dataSource = build([
        const FakeReply(200, [
          {
            'id': 'p1',
            'nombre': 'Indios Verdes',
            'latitud': 19.5,
            'longitud': -99.1
          },
        ]),
      ]);

      final result = await dataSource.autocompletarParadas('Indios');

      expect(result.single.nombre, 'Indios Verdes');
      expect(adapter.requests.single.queryParameters['limite'], 10);
    });

    test('getRutas recorre todas las páginas cuando hay más de 100', () async {
      dataSource = build([
        FakeReply(200, {
          'items': List.generate(100, ruta),
          'totalRegistros': 130,
        }),
        FakeReply(200, {
          'items': List.generate(30, (i) => ruta(i + 100)),
          'totalRegistros': 130,
        }),
      ]);

      final rutas = await dataSource.getRutas();

      expect(rutas, hasLength(130));
      expect(adapter.requests, hasLength(2));
      expect(adapter.requests[0].queryParameters['pagina'], 1);
      expect(adapter.requests[1].queryParameters['pagina'], 2);
    });

    test('getRutas filtra por texto normalizando acentos', () async {
      dataSource = build([
        const FakeReply(200, [
          {'id': 'r1', 'codigo': 'A1', 'nombre': 'Álamo Centro'},
          {'id': 'r2', 'codigo': 'B2', 'nombre': 'Periférico Norte'},
        ]),
      ]);

      final rutas = await dataSource.getRutas(q: 'alamo');

      expect(rutas.single.id, 'r1');
    });

    test('getRutas acepta una lista directa sin paginación', () async {
      dataSource = build([
        const FakeReply(200, [
          {'id': 'r1', 'codigo': 'A1', 'nombre': 'Única'},
        ]),
      ]);

      final rutas = await dataSource.getRutas();

      expect(rutas.single.codigo, 'A1');
    });

    test('buscarRutas interpreta el bloque alternativas', () async {
      dataSource = build([
        const FakeReply(200, {
          'alternativas': [
            {'id': 'r9', 'codigo': 'ALT', 'nombre': 'Alternativa'},
          ],
        }),
      ]);

      final rutas = await dataSource.buscarRutas(
        paradaOrigenId: 'p1',
        paradaDestinoId: 'p2',
      );

      expect(rutas.single.id, 'r9');
      expect(
        adapter.requests.single.queryParameters['paradaOrigenId'],
        'p1',
      );
    });

    test('getRutaDetalle devuelve null si el id viene vacío', () async {
      dataSource = build([
        const FakeReply(200, {'nombre': 'Sin id'}),
      ]);

      expect(await dataSource.getRutaDetalle('x'), isNull);
    });

    test('getParadasDeRuta lee el envoltorio paradas', () async {
      dataSource = build([
        const FakeReply(200, {
          'rutaId': 'r1',
          'totalParadas': 2,
          'paradas': [
            {
              'id': 'p1',
              'nombre': 'Uno',
              'orden': 1,
              'latitud': 19.1,
              'longitud': -99.1
            },
            {
              'id': 'p2',
              'nombre': 'Dos',
              'orden': 2,
              'latitud': 19.2,
              'longitud': -99.2
            },
          ],
        }),
      ]);

      final paradas = await dataSource.getParadasDeRuta('r1');

      expect(paradas, hasLength(2));
      expect(paradas.last.orden, 2);
    });

    test('getGeometriaRuta convierte [lng,lat] a [lat,lng]', () async {
      dataSource = build([
        const FakeReply(200, {
          'rutaId': 'r1',
          'nombre': 'Ruta',
          'boundingBox': [-99.2, 19.1, -99.0, 19.4],
          'trazoGeoJson': {
            'type': 'LineString',
            'coordinates': [
              [-99.1, 19.2],
              [-99.2, 19.3],
            ],
          },
        }),
      ]);

      final geometry = await dataSource.getGeometriaRuta('r1');

      expect(geometry?.coordenadasLineString, [
        [19.2, -99.1],
        [19.3, -99.2],
      ]);
      expect(geometry?.boundingBox, hasLength(4));
    });

    test('calcularTarifa deserializa el monto aproximado', () async {
      dataSource = build([
        const FakeReply(200, {
          'rutaId': 'r1',
          'montoMxn': 15.5,
          'esCostoAproximado': true,
          'leyenda': 'Costo aproximado',
        }),
      ]);

      final tarifa = await dataSource.calcularTarifa(
        rutaId: 'r1',
        paradaSubidaId: 'p1',
        paradaBajadaId: 'p2',
      );

      expect(tarifa?.montoMxn, 15.5);
      expect(tarifa?.esCostoAproximado, isTrue);
    });

    test('getDestinos y categorías deserializan catálogos', () async {
      dataSource = build([
        const FakeReply(200, {
          'items': [
            {
              'id': 'd1',
              'nombre': 'Centro Histórico',
              'categoria': 'Cultural',
              'latitud': 19.43,
              'longitud': -99.13,
            },
          ],
        }),
        const FakeReply(200, [
          {'categoria': 'Cultural'},
          {'categoria': 'Gastronómico'},
        ]),
      ]);

      final destinos = await dataSource.getDestinos(categoria: 'Cultural');
      final categorias = await dataSource.getDestinosCategorias();

      expect(destinos.single.nombre, 'Centro Histórico');
      expect(categorias, ['Cultural', 'Gastronómico']);
    });

    test('getMapaElementos traduce bbox a min/max lng/lat', () async {
      dataSource = build([
        const FakeReply(200, {'paradas': <dynamic>[], 'destinos': <dynamic>[]}),
      ]);

      await dataSource.getMapaElementos(
        bbox: '-99.3,19.0,-98.9,19.6',
        tipo: 'parada',
      );

      final query = adapter.requests.single.queryParameters;
      expect(query['minLng'], -99.3);
      expect(query['minLat'], 19.0);
      expect(query['maxLng'], -98.9);
      expect(query['maxLat'], 19.6);
      expect(query['tipo'], 'parada');
    });

    test('getMapaElementos devuelve null si la API falla', () async {
      dataSource = build([const FakeReply(500, {})]);
      expect(await dataSource.getMapaElementos(), isNull);
    });

    test('getParadasCercanas envía lat/lon/radio y deserializa', () async {
      dataSource = build([
        const FakeReply(200, {
          'items': [
            {
              'id': 'p1',
              'nombre': 'Cercana',
              'latitud': 19.43,
              'longitud': -99.13,
              'distanciaAproximadaKm': 0.4,
            },
          ],
        }),
      ]);

      final paradas = await dataSource.getParadasCercanas(
        lat: 19.43,
        lng: -99.13,
        radioKm: 1.5,
      );

      expect(paradas.single.distanciaMetros, 400);
      final query = adapter.requests.single.queryParameters;
      expect(query['lat'], 19.43);
      expect(query['lon'], -99.13);
      expect(query['radioKm'], 1.5);
    });

    test('getParadasCercanas devuelve vacío ante error', () async {
      dataSource = build([const FakeReply(500, {})]);
      expect(
        await dataSource.getParadasCercanas(lat: 0, lng: 0),
        isEmpty,
      );
    });

    test('getProximaSalida devuelve el mapa de horario', () async {
      dataSource = build([
        const FakeReply(
            200, {'proximaSalida': '08:30', 'minutosRestantes': 12}),
      ]);

      final salida = await dataSource.getProximaSalida(
        rutaId: 'r1',
        paradaId: 'p1',
      );

      expect(salida?['minutosRestantes'], 12);
      expect(adapter.requests.single.queryParameters['paradaId'], 'p1');
    });

    test('getProximaSalida devuelve null ante error', () async {
      dataSource = build([const FakeReply(500, {})]);
      expect(await dataSource.getProximaSalida(rutaId: 'r1'), isNull);
    });
  });
}
