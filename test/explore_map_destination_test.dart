import 'package:bustrack_mobile/core/map/location_service.dart';
import 'package:bustrack_mobile/core/map/map_view.dart';
import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/history/domain/journey_history_service.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:bustrack_mobile/features/routes/domain/repositories/route_repository.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/explore_routes_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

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

void main() {
  testWidgets(
    'tapping GPS origin and map sets destination behind the scenes and alerts on arrival',
    (tester) async {
      const targetPoint = GeoPoint(19.4326, -99.1332);

      await tester.pumpWidget(
        MaterialApp(
          home: ExploreRoutesScreen(
            repository: _EmptyRouteRepository(),
            historyService: JourneyHistoryService.instance,
            locationService: const _FakeLocationService(targetPoint),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Prueba local'), findsNothing);

      await tester.tap(find.byIcon(Icons.my_location_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Mi ubicación'), findsOneWidget);

      final mapView = tester.widget<AppMapView>(find.byType(AppMapView));
      expect(mapView.onMapTap, isNotNull);

      mapView.onMapTap!(targetPoint);
      await tester.pump();

      expect(
        find.text('Destino en mapa (19.4326, -99.1332)'),
        findsOneWidget,
      );
      expect(find.text('Llegaste a tu destino (0 m).'), findsOneWidget);

      final updatedMapView = tester.widget<AppMapView>(find.byType(AppMapView));
      expect(
        updatedMapView.markers.any((m) => m.id == 'custom-map-destination'),
        isTrue,
      );
      expect(
        updatedMapView.markers.any((m) => m.id == 'user-location'),
        isTrue,
      );
    },
  );
}
