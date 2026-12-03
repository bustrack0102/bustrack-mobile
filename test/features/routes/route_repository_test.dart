import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/routes/data/azure_catalog_remote_data_source.dart';
import 'package:bustrack_mobile/features/routes/data/azure_route_repository.dart';
import 'package:bustrack_mobile/features/routes/data/models/api_models.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fuente remota controlada: evita red y permite simular fallos parciales.
class _FakeCatalogDataSource extends AzureCatalogRemoteDataSource {
  _FakeCatalogDataSource({
    this.rutas = const [],
    this.paradas = const [],
    this.geometria,
    this.detalle,
    this.paradasThrows = false,
  });

  final List<RutaApiModel> rutas;
  final List<ParadaModel> paradas;
  final GeometriaRutaModel? geometria;
  final RutaApiModel? detalle;
  final bool paradasThrows;

  @override
  Future<List<RutaApiModel>> getRutas({String? empresaId, String? q}) async {
    return rutas;
  }

  @override
  Future<List<ParadaModel>> getParadasDeRuta(String rutaId) async {
    if (paradasThrows) throw Exception('paradas no disponibles');
    return paradas;
  }

  @override
  Future<GeometriaRutaModel?> getGeometriaRuta(String rutaId) async {
    return geometria;
  }

  @override
  Future<RutaApiModel?> getRutaDetalle(String rutaId) async => detalle;
}

RutaApiModel _ruta({
  String id = 'ruta-1',
  String codigo = 'R-01',
  String nombre = 'Ruta de prueba',
  double tarifa = 12.5,
}) {
  return RutaApiModel(
    id: id,
    codigo: codigo,
    nombre: nombre,
    empresaNombre: 'Empresa de prueba',
    tarifaBaseMxn: tarifa,
  );
}

ParadaModel _parada({
  required String id,
  required String nombre,
  required int orden,
  required double lat,
  required double lng,
}) {
  return ParadaModel(
    id: id,
    nombre: nombre,
    orden: orden,
    latitud: lat,
    longitud: lng,
  );
}

GeometriaRutaModel _geometria(List<List<double>> coordenadas) {
  return GeometriaRutaModel(
    rutaId: 'ruta-1',
    nombre: 'Ruta de prueba',
    coordenadasLineString: coordenadas,
  );
}

void main() {
  group('AzureRouteRepository.getRouteById', () {
    test('hidrata paradas ordenadas y geometría real del catálogo', () async {
      final repository = AzureRouteRepository(
        remoteDataSource: _FakeCatalogDataSource(
          rutas: [_ruta()],
          paradas: [
            _parada(
                id: 'p2', nombre: 'Parada 2', orden: 2, lat: 19.5, lng: -99.2),
            _parada(
                id: 'p1', nombre: 'Parada 1', orden: 1, lat: 19.4, lng: -99.1),
            _parada(id: 'p3', nombre: 'Parada 3', orden: 3, lat: 0, lng: 0),
          ],
          geometria: _geometria([
            [19.4, -99.1],
            [0, 0],
            [19.5, -99.2],
          ]),
        ),
      );

      final route = await repository.getRouteById('ruta-1');

      expect(route, isNotNull);
      expect(route!.id, 'ruta-1');
      expect(route.orderedStops.map((s) => s.name), [
        'Parada 1',
        'Parada 2',
        'Parada 3',
      ]);
      expect(route.stops.firstWhere((s) => s.id == 'p1').hasValidCoordinates,
          isTrue);
      expect(route.stops.firstWhere((s) => s.id == 'p3').hasValidCoordinates,
          isFalse);
      // La geometría conserva solo puntos utilizables.
      expect(route.hasRegisteredGeometry, isTrue);
      expect(
        route.polylinePoints.map((p) => [p.latitude, p.longitude]).toList(),
        [
          [19.4, -99.1],
          [19.5, -99.2],
        ],
      );
    });

    test('usa GET /rutas/{id} cuando la ruta no está en el catálogo cacheado',
        () async {
      final repository = AzureRouteRepository(
        remoteDataSource: _FakeCatalogDataSource(
          rutas: const [],
          detalle: _ruta(id: 'alternativa-1', codigo: 'ALT-1'),
        ),
      );

      final route = await repository.getRouteById('alternativa-1');

      expect(route, isNotNull);
      expect(route!.id, 'alternativa-1');
      expect(route.code, 'ALT-1');
      expect(route.isDemo, isFalse);
    });

    test('propaga la ruta aunque fallen las paradas (geometría disponible)',
        () async {
      final repository = AzureRouteRepository(
        remoteDataSource: _FakeCatalogDataSource(
          rutas: [_ruta()],
          paradasThrows: true,
          geometria: _geometria([
            [19.4, -99.1],
            [19.5, -99.2],
          ]),
        ),
      );

      final route = await repository.getRouteById('ruta-1');

      expect(route, isNotNull);
      expect(route!.stops, isEmpty);
      expect(route.polylinePoints, hasLength(2));
    });

    test('no inventa una ruta cuando el id no existe en la API', () async {
      final repository = AzureRouteRepository(
        remoteDataSource:
            _FakeCatalogDataSource(rutas: const [], detalle: null),
      );

      final route = await repository.getRouteById('inexistente');

      expect(route, isNull);
    });
  });

  group('TransportRoute.polylinePoints', () {
    test(
        'descarta paradas con coordenada centinela (0, 0) al no haber '
        'geometría oficial', () {
      const route = TransportRoute(
        id: 'r1',
        code: 'R1',
        name: 'Ruta',
        companyName: 'Empresa',
        mode: TransportMode.urban,
        originName: 'Origen',
        destinationName: 'Destino',
        fare: 10,
        stops: [
          RouteStop(
            id: 's1',
            name: 'Parada 1',
            location: GeoPoint(19.4, -99.1),
            order: 1,
          ),
          RouteStop(
            id: 's2',
            name: 'Parada sin coordenadas',
            location: GeoPoint(0, 0),
            order: 2,
          ),
          RouteStop(
            id: 's3',
            name: 'Parada 3',
            location: GeoPoint(19.5, -99.2),
            order: 3,
          ),
        ],
      );

      expect(
        route.polylinePoints.map((p) => [p.latitude, p.longitude]).toList(),
        [
          [19.4, -99.1],
          [19.5, -99.2],
        ],
      );
    });
  });
}
