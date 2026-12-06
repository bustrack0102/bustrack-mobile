import 'package:bustrack_mobile/core/map/location_service.dart';
import 'package:bustrack_mobile/core/map/map_view.dart';
import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/history/domain/journey_history_service.dart';
import 'package:bustrack_mobile/features/routes/data/azure_catalog_remote_data_source.dart';
import 'package:bustrack_mobile/features/routes/data/azure_route_repository.dart';
import 'package:bustrack_mobile/features/routes/data/models/api_models.dart';
import 'package:bustrack_mobile/features/routes/domain/models/custom_map_route.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:bustrack_mobile/features/routes/domain/repositories/route_repository.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/explore_routes_screen.dart';
import 'package:bustrack_mobile/features/trip/presentation/screens/trip_in_progress_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';

PolylineLayer<Object> _polylineLayer(WidgetTester tester) {
  return tester.widget<PolylineLayer<Object>>(
    find.byWidgetPredicate((widget) => widget is PolylineLayer<Object>),
  );
}

class _EmptyRouteRepository implements RouteRepository {
  @override
  Future<List<TransportRoute>> getRoutes({
    String query = '',
    TransportMode? mode,
  }) async =>
      const [];

  @override
  Future<TransportRoute?> getRouteById(String id) async => null;

  @override
  Future<List<RouteStop>> getStops(String routeId) async => const [];
}

class _FakeLocationService implements LocationService {
  final GeoPoint position;

  const _FakeLocationService(this.position);

  @override
  Future<UserLocationResult> requestCurrentPosition() async =>
      UserLocationResult.granted(position);
}

class _FakeCatalogSource extends AzureCatalogRemoteDataSource {
  @override
  Future<List<ParadaModel>> getParadasCercanas({
    required double lat,
    required double lng,
    double radioKm = 2.0,
  }) async {
    if ((lat - 19.4326).abs() < 0.01) {
      return [
        ParadaModel(
          id: 'p-origen',
          nombre: 'Parada Zócalo',
          latitud: 19.4330,
          longitud: -99.1330,
        ),
      ];
    }
    return [
      ParadaModel(
        id: 'p-destino',
        nombre: 'Parada Reforma',
        latitud: 19.4270,
        longitud: -99.1670,
      ),
    ];
  }
}

class _FakeAzureRouteRepository extends AzureRouteRepository {
  _FakeAzureRouteRepository() : super(remoteDataSource: _FakeCatalogSource());

  static const _matchedRoute = TransportRoute(
    id: 'ruta-match-1',
    code: 'R-42',
    name: 'Zócalo - Reforma',
    companyName: 'BusTrack Urbano',
    mode: TransportMode.urban,
    originName: 'Parada Zócalo',
    destinationName: 'Parada Reforma',
    fare: 10.0,
    distanceKm: 3.8,
    estimatedDurationMinutes: 15,
    isDemo: false,
    geometry: [
      GeoPoint(19.4330, -99.1330),
      GeoPoint(19.4300, -99.1500),
      GeoPoint(19.4270, -99.1670),
    ],
    stops: [
      RouteStop(
        id: 'p-origen',
        name: 'Parada Zócalo',
        location: GeoPoint(19.4330, -99.1330),
        order: 1,
      ),
      RouteStop(
        id: 'p-destino',
        name: 'Parada Reforma',
        location: GeoPoint(19.4270, -99.1670),
        order: 2,
      ),
    ],
  );

  @override
  Future<List<TransportRoute>> getRoutes({
    String query = '',
    TransportMode? mode,
  }) async =>
      const [_matchedRoute];

  @override
  Future<List<TransportRoute>> searchAlternatives({
    required String paradaOrigenId,
    required String paradaDestinoId,
  }) async =>
      const [_matchedRoute];

  @override
  Future<TransportRoute?> getRouteById(String id) async => _matchedRoute;
}

void main() {
  group('Ruta personalizada GPS -> punto en el mapa', () {
    test('CustomMapRoute.direct calcula distancia, tiempo y ruta de viaje', () {
      const origin = GeoPoint(19.4326, -99.1332);
      const dest = GeoPoint(19.4426, -99.1332);

      final custom = CustomMapRoute.direct(origin: origin, destination: dest);
      expect(custom.directDistanceKm, greaterThan(1.0));
      expect(custom.estimatedWalkingMinutes, greaterThan(10));
      expect(custom.usesBusTrackRoute, isFalse);

      final tripRoute = custom.toTripRoute();
      expect(tripRoute.code, 'RUTA GPS');
      expect(tripRoute.orderedStops.length, 2);
      expect(tripRoute.polylinePoints, [origin, dest]);
    });

    testWidgets(
      'tocar el mapa sin GPS previo solicita ubicación, genera la ruta personalizada y permite limpiarla',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        const gpsOrigin = GeoPoint(19.4326, -99.1332);
        const mapDest = GeoPoint(19.4426, -99.1432);

        await tester.pumpWidget(
          MaterialApp(
            home: ExploreRoutesScreen(
              repository: _EmptyRouteRepository(),
              historyService: JourneyHistoryService.instance,
              locationService: const _FakeLocationService(gpsOrigin),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final mapView = tester.widget<AppMapView>(find.byType(AppMapView));
        mapView.onMapTap!(mapDest);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('custom-route-card')), findsOneWidget);
        expect(find.text('Ruta personalizada'), findsOneWidget);

        final polylineLayer = _polylineLayer(tester);
        expect(
          polylineLayer.polylines.any(
            (polyline) => polyline.hitValue == 'custom-local-route',
          ),
          isTrue,
        );

        final markerLayer =
            tester.widget<MarkerLayer>(find.byType(MarkerLayer));
        expect(
          markerLayer.markers.any(
            (marker) => marker.key == const ValueKey('marker-user-location'),
          ),
          isTrue,
        );
        expect(
          markerLayer.markers.any(
            (marker) =>
                marker.key == const ValueKey('marker-custom-map-destination'),
          ),
          isTrue,
        );

        await tester.tap(find.byTooltip('Limpiar ruta personalizada'));
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('custom-route-card')), findsNothing);
      },
    );

    testWidgets(
      'tocar Iniciar viaje en la ruta personalizada abre TripInProgressScreen',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        const gpsOrigin = GeoPoint(19.4326, -99.1332);
        const mapDest = GeoPoint(19.4426, -99.1432);

        await tester.pumpWidget(
          MaterialApp(
            home: ExploreRoutesScreen(
              repository: _EmptyRouteRepository(),
              historyService: JourneyHistoryService.instance,
              locationService: const _FakeLocationService(gpsOrigin),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final mapView = tester.widget<AppMapView>(find.byType(AppMapView));
        mapView.onMapTap!(mapDest);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Iniciar viaje'));
        await tester.pumpAndSettle();

        expect(find.byType(TripInProgressScreen), findsOneWidget);
        expect(find.text('RUTA GPS · Ruta personalizada'), findsOneWidget);
      },
    );

    testWidgets(
      'enriquece la ruta personalizada con paradas cercanas y ruta BusTrack cuando existen en API',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        const gpsOrigin = GeoPoint(19.4326, -99.1332);
        const mapDest = GeoPoint(19.4800, -99.1672);

        await tester.pumpWidget(
          MaterialApp(
            home: ExploreRoutesScreen(
              repository: _FakeAzureRouteRepository(),
              catalogSource: _FakeCatalogSource(),
              historyService: JourneyHistoryService.instance,
              locationService: const _FakeLocationService(gpsOrigin),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final mapView = tester.widget<AppMapView>(find.byType(AppMapView));
        mapView.onMapTap!(mapDest);
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('custom-route-card')), findsOneWidget);
        expect(find.textContaining('R-42'), findsWidgets);

        final polylineLayer = _polylineLayer(tester);
        expect(
          polylineLayer.polylines.any(
            (polyline) => polyline.hitValue == 'ruta-match-1',
          ),
          isTrue,
        );
        expect(
          polylineLayer.polylines.any(
            (polyline) => polyline.hitValue == 'custom-walk-origin',
          ),
          isTrue,
        );
        expect(
          polylineLayer.polylines.any(
            (polyline) => polyline.hitValue == 'custom-walk-destination',
          ),
          isTrue,
        );
      },
    );
  });
}
