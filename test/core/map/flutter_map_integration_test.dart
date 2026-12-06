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
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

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

PolylineLayer<Object> _polylineLayer(WidgetTester tester) {
  return tester.widget<PolylineLayer<Object>>(
    find.byWidgetPredicate((widget) => widget is PolylineLayer<Object>),
  );
}

void main() {
  group('OpenStreetMap (flutter_map) integration & Map-First UI', () {
    test('MapConfig usa OpenStreetMap como proveedor único', () {
      expect(MapConfig.provider, MapProvider.openStreetMap);
      expect(MapConfig.osmTileUrlTemplate, contains('openstreetmap.org'));
    });

    test('GeoPoint convierte correctamente hacia y desde latlong2 LatLng', () {
      const point = GeoPoint(19.4326, -99.1332);
      final latLng = point.toLatLng();
      expect(latLng, const LatLng(19.4326, -99.1332));

      final restored = GeoPoint.fromLatLng(latLng);
      expect(restored.latitude, closeTo(19.4326, 1e-6));
      expect(restored.longitude, closeTo(-99.1332, 1e-6));
      expect(const GeoPoint(0, 0).isUsable, isFalse);
      expect(const GeoPoint(double.nan, -99.1).isUsable, isFalse);
    });

    test(
        'MapControllerService maneja estado y solicitudes sin controlador listo',
        () async {
      final service = MapControllerService();
      expect(service.isReady, isFalse);

      await service.moveTo(const GeoPoint(20.1, -98.7), zoom: 12.5);
      expect(service.currentCenter.latitude, closeTo(20.1, 1e-6));
      expect(service.currentZoom, 12.5);

      await service.fitPoints([
        const GeoPoint(19.4326, -99.1332),
        const GeoPoint(20.1011, -98.7591),
      ]);
      await service.zoomIn();
      await service.zoomOut();
      service.dispose();
      expect(service.isReady, isFalse);
    });

    testWidgets(
        'AppMapView renderiza FlutterMap y filtra marcadores y polilíneas válidos',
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
      await tester.pump();

      expect(find.byType(FlutterMap), findsOneWidget);

      final tileLayer = tester.widget<TileLayer>(find.byType(TileLayer));
      expect(tileLayer.urlTemplate, MapConfig.tileUrlTemplate);

      final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
      expect(markerLayer.markers.length, 1);
      expect(
        markerLayer.markers.first.key,
        const ValueKey('marker-valid-origin'),
      );

      final polylineLayer = _polylineLayer(tester);
      expect(polylineLayer.polylines.length, 1);
      expect(polylineLayer.polylines.first.hitValue, 'valid-line');

      final flutterMap = tester.widget<FlutterMap>(find.byType(FlutterMap));
      flutterMap.options.onTap!(
        const TapPosition(Offset.zero, null),
        const LatLng(20.1011, -98.7591),
      );
      expect(tappedPoint?.latitude, closeTo(20.1011, 1e-6));
      expect(tappedPoint?.longitude, closeTo(-98.7591, 1e-6));
    });

    testWidgets(
        'ExploreRoutesScreen inicia con buscador minimizado para priorizar FlutterMap y permite expandirlo',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ExploreRoutesScreen(repository: _EmptyRepo()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FlutterMap), findsOneWidget);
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
        'DemoShellScreen muestra DemoMapScreen primero y DemoRouteDetailScreen incluye FlutterMap',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DemoShellScreen(onExitDemo: () {}),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DemoMapScreen), findsOneWidget);
      expect(find.byType(FlutterMap), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: DemoRouteDetailScreen(route: DemoMockData.routes.first),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FlutterMap), findsOneWidget);
    });

    testWidgets('AdminRouteEditorScreen agrega parada al tocar FlutterMap',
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
      await tester.pump();

      final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
      expect(markerLayer.markers.length, 1);
      expect(markerLayer.markers.first.key, const ValueKey('marker-dup-m'));

      final polylineLayer = _polylineLayer(tester);
      expect(polylineLayer.polylines.length, 1);
      expect(polylineLayer.polylines.first.hitValue, 'dup-p');
      expect(polylineLayer.polylines.first.color, Colors.orange);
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

      final markerLayer = tester.widget<MarkerLayer>(find.byType(MarkerLayer));
      expect(
        markerLayer.markers.any(
          (marker) => marker.key == const ValueKey('marker-destino-dest-1'),
        ),
        isTrue,
      );
      expect(
        markerLayer.markers.any(
          (marker) =>
              marker.key == const ValueKey('marker-destino-dest-sin-coords'),
        ),
        isFalse,
      );

      final mapView = tester.widget<AppMapView>(find.byType(AppMapView));
      mapView.onMarkerTap!(
        const AppMapMarker(
          id: 'destino-dest-1',
          point: GeoPoint(19.4847, -99.1177),
          label: 'Basílica de Guadalupe',
          kind: AppMapMarkerKind.touristDestination,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Basílica de Guadalupe'), findsOneWidget);
      expect(find.text('Horario: 06:00 - 21:00'), findsOneWidget);
      expect(find.text('Trazar ruta a este destino'), findsOneWidget);
    });

    testWidgets(
        'DiscoverScreen abre detalle con vista de FlutterMap al tocar un destino turístico',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: DiscoverScreen(dataSource: _DestinationsCatalog()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Basílica de Guadalupe'));
      await tester.pumpAndSettle();

      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.text('Horario: 06:00 - 21:00'), findsOneWidget);
    });
  });
}
