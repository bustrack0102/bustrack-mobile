import 'package:bustrack_mobile/core/map/map_config.dart';
import 'package:bustrack_mobile/core/map/map_controller_service.dart';
import 'package:bustrack_mobile/core/map/map_view.dart';
import 'package:bustrack_mobile/core/map/models/app_map_marker.dart';
import 'package:bustrack_mobile/core/map/models/app_route_polyline.dart';
import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/demo/data/demo_mock_data.dart';
import 'package:bustrack_mobile/features/demo/presentation/screens/demo_map_screen.dart';
import 'package:bustrack_mobile/features/demo/presentation/screens/demo_route_detail_screen.dart';
import 'package:bustrack_mobile/features/demo/presentation/screens/demo_shell_screen.dart';
import 'package:bustrack_mobile/features/discover/presentation/screens/discover_screen.dart';
import 'package:bustrack_mobile/features/routes/data/azure_catalog_remote_data_source.dart';
import 'package:bustrack_mobile/features/routes/data/models/api_models.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:bustrack_mobile/features/routes/domain/repositories/route_repository.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/admin_route_editor_screen.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/explore_routes_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class _EmptyRepo implements RouteRepository {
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

class _EmptyCatalog extends AzureCatalogRemoteDataSource {
  @override
  Future<List<EmpresaModel>> getEmpresas(
          {String? q, String? municipio}) async =>
      const [];
}

class _DestinationsCatalog extends AzureCatalogRemoteDataSource {
  @override
  Future<List<MedioTransporteModel>> getMediosTransporte() async => const [];

  @override
  Future<List<EmpresaModel>> getEmpresas(
          {String? q, String? municipio}) async =>
      const [];

  @override
  Future<List<DestinoTuristicoModel>> getDestinos({String? categoria}) async =>
      [
        DestinoTuristicoModel(
          id: 'dest-1',
          nombre: 'Basílica de Guadalupe',
          categoria: 'Cultural',
          municipio: 'Gustavo A. Madero',
          descripcion: 'Recinto histórico en CDMX',
          horarioVisita: '06:00 - 21:00',
          latitud: 19.4847,
          longitud: -99.1177,
          calificacionPromedio: 4.8,
        ),
        DestinoTuristicoModel(
          id: 'dest-sin-coords',
          nombre: 'Destino sin coordenadas',
          categoria: 'Otro',
          latitud: 0.0,
          longitud: 0.0,
          calificacionPromedio: 0.0,
        ),
      ];
}

void main() {
  group('Google Maps integration & Map-First UI', () {
    test('MapConfig usa Google Maps como proveedor único', () {
      expect(MapConfig.provider, MapProvider.googleMaps);
    });

    test('GeoPoint convierte correctamente hacia y desde Google Maps LatLng',
        () {
      const point = GeoPoint(19.4326, -99.1332);
      final gLatLng = point.toLatLng();
      expect(gLatLng, const LatLng(19.4326, -99.1332));

      final restored = GeoPoint.fromLatLng(gLatLng);
      expect(restored.latitude, closeTo(19.4326, 1e-6));
      expect(restored.longitude, closeTo(-99.1332, 1e-6));
      expect(const GeoPoint(0, 0).isUsable, isFalse);
      expect(const GeoPoint(double.nan, -99.1).isUsable, isFalse);
    });

    test(
        'MapControllerService actualiza cámara y maneja estado sin controlador',
        () async {
      final service = MapControllerService();
      expect(service.isReady, isFalse);

      service.updateCameraPosition(
        const CameraPosition(target: LatLng(20.1, -98.7), zoom: 12.5),
      );
      expect(service.currentCenter.latitude, closeTo(20.1, 1e-6));
      expect(service.currentZoom, 12.5);

      await service.fitPoints([
        const GeoPoint(19.4326, -99.1332),
        const GeoPoint(20.1011, -98.7591),
      ]);
      await service.moveTo(const GeoPoint(19.5, -99.0), zoom: 14.0);
      await service.zoomIn();
      await service.zoomOut();
      service.dispose();
      expect(service.isReady, isFalse);
    });

    testWidgets(
        'AppMapView renderiza GoogleMap y filtra marcadores y polilíneas válidos',
        (tester) async {
      GeoPoint? tappedPoint;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppMapView(
              fitPoints: MapConfig.coverageBoundsCorners,
              markers: const [
                AppMapMarker(
                  id: 'valid-origin',
                  point: GeoPoint(19.4326, -99.1332),
                  label: 'Origen',
                  kind: AppMapMarkerKind.origin,
                ),
                AppMapMarker(
                  id: 'sentinel-zero',
                  point: GeoPoint(0, 0),
                  label: 'Inválido',
                  kind: AppMapMarkerKind.stop,
                ),
              ],
              polylines: const [
                AppRoutePolyline(
                  id: 'valid-line',
                  points: [
                    GeoPoint(19.4326, -99.1332),
                    GeoPoint(19.5000, -99.1500),
                  ],
                  color: Colors.orange,
                ),
                AppRoutePolyline(
                  id: 'invalid-line',
                  points: [GeoPoint(0, 0), GeoPoint(19.4, -99.1)],
                  color: Colors.red,
                ),
              ],
              onMapTap: (p) => tappedPoint = p,
            ),
          ),
        ),
      );

      final googleMap = tester.widget<GoogleMap>(find.byType(GoogleMap));
      expect(googleMap.markers.length, 1);
      expect(googleMap.markers.first.markerId.value, 'valid-origin');
      expect(googleMap.polylines.length, 1);
      expect(googleMap.polylines.first.polylineId.value, 'valid-line');
      expect(googleMap.zoomControlsEnabled, isFalse);

      googleMap.onTap!(const LatLng(20.1011, -98.7591));
      expect(tappedPoint?.latitude, closeTo(20.1011, 1e-6));
      expect(tappedPoint?.longitude, closeTo(-98.7591, 1e-6));
    });

    testWidgets(
        'ExploreRoutesScreen inicia con buscador minimizado para priorizar GoogleMap y permite expandirlo',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ExploreRoutesScreen(repository: _EmptyRepo()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GoogleMap), findsOneWidget);
      expect(
          find.byKey(const ValueKey('collapsed-search-bar')), findsOneWidget);
      expect(find.byKey(const ValueKey('expanded-search-panel')), findsNothing);

      await tester.tap(find.byKey(const ValueKey('collapsed-search-bar')));
      await tester.pumpAndSettle();

      expect(
        find.byKey(const ValueKey('expanded-search-panel')),
        findsOneWidget,
      );
      expect(find.text('Buscar rutas'), findsOneWidget);

      await tester.tap(find.byTooltip('Minimizar buscador'));
      await tester.pumpAndSettle();

      expect(
          find.byKey(const ValueKey('collapsed-search-bar')), findsOneWidget);
      expect(find.byKey(const ValueKey('expanded-search-panel')), findsNothing);
    });

    testWidgets(
        'DemoShellScreen muestra DemoMapScreen primero y DemoRouteDetailScreen incluye GoogleMap',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DemoShellScreen(onExitDemo: () {}),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DemoMapScreen), findsOneWidget);
      expect(find.byType(GoogleMap), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: DemoRouteDetailScreen(route: DemoMockData.routes.first),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(GoogleMap), findsOneWidget);
    });

    testWidgets('AdminRouteEditorScreen agrega parada al tocar GoogleMap',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AdminRouteEditorScreen(catalogSource: _EmptyCatalog()),
        ),
      );
      await tester.pumpAndSettle();

      final mapView = tester.widget<AppMapView>(find.byType(AppMapView));
      expect(mapView.onMapTap, isNotNull);
      mapView.onMapTap!(const GeoPoint(19.4326, -99.1332));
      await tester.pump();

      expect(find.text('Secuencia de Paradas (1)'), findsOneWidget);
      expect(find.text('Nueva Parada #1'), findsOneWidget);
    });

    testWidgets('AppMapView deduplica marcadores y polilíneas repetidos por id',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppMapView(
              markers: [
                AppMapMarker(
                  id: 'dup-m',
                  point: GeoPoint(19.4326, -99.1332),
                  label: 'Primero',
                  kind: AppMapMarkerKind.stop,
                ),
                AppMapMarker(
                  id: 'dup-m',
                  point: GeoPoint(19.4350, -99.1350),
                  label: 'Actualizado',
                  kind: AppMapMarkerKind.touristDestination,
                ),
              ],
              polylines: [
                AppRoutePolyline(
                  id: 'dup-p',
                  points: [
                    GeoPoint(19.4326, -99.1332),
                    GeoPoint(19.4350, -99.1350),
                  ],
                  color: Colors.blue,
                ),
                AppRoutePolyline(
                  id: 'dup-p',
                  points: [
                    GeoPoint(19.4400, -99.1400),
                    GeoPoint(19.4450, -99.1450),
                  ],
                  color: Colors.orange,
                ),
              ],
            ),
          ),
        ),
      );

      final googleMap = tester.widget<GoogleMap>(find.byType(GoogleMap));
      expect(googleMap.markers.length, 1);
      expect(googleMap.markers.first.infoWindow.title, 'Actualizado');
      expect(googleMap.polylines.length, 1);
      expect(googleMap.polylines.first.color, Colors.orange);
    });

    testWidgets(
        'ExploreRoutesScreen muestra marcadores de destinos API válidos y abre su detalle al tocarlos',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ExploreRoutesScreen(
            repository: _EmptyRepo(),
            catalogSource: _DestinationsCatalog(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final googleMap = tester.widget<GoogleMap>(find.byType(GoogleMap));
      expect(
        googleMap.markers.any((m) => m.markerId.value == 'destino-dest-1'),
        isTrue,
      );
      expect(
        googleMap.markers
            .any((m) => m.markerId.value == 'destino-dest-sin-coords'),
        isFalse,
      );

      final destMarker = googleMap.markers
          .firstWhere((m) => m.markerId.value == 'destino-dest-1');
      destMarker.onTap?.call();
      await tester.pumpAndSettle();

      expect(find.text('Basílica de Guadalupe'), findsOneWidget);
      expect(find.text('Horario: 06:00 - 21:00'), findsOneWidget);
      expect(find.text('Trazar ruta a este destino'), findsOneWidget);
    });

    testWidgets(
        'DiscoverScreen abre detalle con vista de GoogleMap al tocar un destino turístico',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DiscoverScreen(dataSource: _DestinationsCatalog()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Basílica de Guadalupe'));
      await tester.pumpAndSettle();

      expect(find.byType(GoogleMap), findsOneWidget);
      expect(find.text('Horario: 06:00 - 21:00'), findsOneWidget);
    });
  });
}
