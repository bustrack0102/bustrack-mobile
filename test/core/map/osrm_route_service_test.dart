import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/core/map/osrm_route_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_http_adapter.dart';

void main() {
  const origin = GeoPoint(19.4326, -99.1332);
  const destination = GeoPoint(19.4400, -99.1400);

  group('OsrmRouteService', () {
    test('deshabilitado no realiza solicitudes de red', () async {
      final adapter = FakeHttpAdapter(const [FakeReply(200, {})]);
      final dio = Dio()..httpClientAdapter = adapter;
      final service = OsrmRouteService(dio: dio, enabled: false);

      final result =
          await service.fetchRoadGeometry(const [origin, destination]);

      expect(result, isEmpty);
      expect(adapter.requests, isEmpty);
    });

    test('parsea la geometría GeoJSON devuelta por OSRM', () async {
      final adapter = FakeHttpAdapter([
        const FakeReply(200, {
          'routes': [
            {
              'geometry': {
                'type': 'LineString',
                'coordinates': [
                  [-99.1332, 19.4326],
                  [-99.1360, 19.4360],
                  [-99.1400, 19.4400],
                ],
              },
            },
          ],
        }),
      ]);
      final dio = Dio()..httpClientAdapter = adapter;
      final service = OsrmRouteService(
        dio: dio,
        enabled: true,
        baseUrl: 'https://osrm.test',
      );

      final result =
          await service.fetchRoadGeometry(const [origin, destination]);

      expect(result.length, 3);
      expect(result.first.latitude, closeTo(19.4326, 1e-6));
      expect(result.first.longitude, closeTo(-99.1332, 1e-6));
      expect(result.last.latitude, closeTo(19.4400, 1e-6));

      final request = adapter.requests.single;
      expect(request.uri.path, contains('/route/v1/driving/'));
      expect(request.uri.path, contains('-99.133200,19.432600'));
      expect(request.uri.path, contains('-99.140000,19.440000'));
      expect(request.uri.queryParameters['overview'], 'full');
      expect(request.uri.queryParameters['geometries'], 'geojson');
    });

    test('un error de red devuelve lista vacía sin inventar coordenadas',
        () async {
      final adapter = FakeHttpAdapter([
        FakeReply(
          500,
          null,
          error: DioException(
            requestOptions: RequestOptions(path: '/route'),
            type: DioExceptionType.connectionError,
          ),
        ),
      ]);
      final dio = Dio()..httpClientAdapter = adapter;
      final service = OsrmRouteService(dio: dio, enabled: true);

      final result =
          await service.fetchRoadGeometry(const [origin, destination]);

      expect(result, isEmpty);
    });

    test('menos de dos puntos no solicita geometría', () async {
      final adapter = FakeHttpAdapter(const [FakeReply(200, {})]);
      final dio = Dio()..httpClientAdapter = adapter;
      final service = OsrmRouteService(dio: dio, enabled: true);

      final result = await service.fetchRoadGeometry(const [origin]);

      expect(result, isEmpty);
      expect(adapter.requests, isEmpty);
    });
  });
}
