import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/core/widgets/app_states.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:bustrack_mobile/features/routes/domain/repositories/route_repository.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/explore_routes_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class ThrowingRouteRepository implements RouteRepository {
  @override
  Future<List<TransportRoute>> getRoutes(
      {String query = '', TransportMode? mode}) {
    throw Exception('Error simulado de conexión con API');
  }

  @override
  Future<TransportRoute?> getRouteById(String id) {
    throw Exception('Error simulado');
  }

  @override
  Future<List<RouteStop>> getStops(String routeId) {
    throw Exception('Error simulado');
  }
}

class SuccessfulRouteRepository implements RouteRepository {
  @override
  Future<List<TransportRoute>> getRoutes(
      {String query = '', TransportMode? mode}) async {
    return [
      const TransportRoute(
        id: 'real-route-01',
        code: 'R-01',
        name: 'Ruta Central Real',
        companyName: 'Transportes Reales SA',
        originName: 'Terminal Norte',
        destinationName: 'Terminal Sur',
        fare: 12.50,
        mode: TransportMode.urban,
        isDemo: false,
        geometry: [GeoPoint(19.4326, -99.1332), GeoPoint(19.4350, -99.1350)],
        stops: [
          RouteStop(
              id: 's1',
              name: 'Parada 1',
              location: GeoPoint(19.4326, -99.1332),
              order: 1),
          RouteStop(
              id: 's2',
              name: 'Parada 2',
              location: GeoPoint(19.4350, -99.1350),
              order: 2),
        ],
      )
    ];
  }

  @override
  Future<TransportRoute?> getRouteById(String id) async => null;

  @override
  Future<List<RouteStop>> getStops(String routeId) async => [];
}

void main() {
  group('Validación Funcional: Separación de Modo Demo y Manejo de Conexión',
      () {
    testWidgets(
        '1. Ante fallo de red o API en la app principal, muestra OfflineStateWidget y NO activa Modo Demo ni texto de demostración',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));

      await tester.pumpWidget(
        MaterialApp(
          home: ExploreRoutesScreen(
            repository: ThrowingRouteRepository(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verificar que NO hay rastro de Modo Demo ni de textos demo
      expect(find.text('DATOS DEMO'), findsNothing);
      expect(find.text('MODO DEMO'), findsNothing);
      expect(
        find.textContaining(
            'Datos de demostración. Las rutas, paradas y coordenadas reales deben'),
        findsNothing,
      );

      // Verificar que se presenta el OfflineStateWidget
      expect(find.byType(OfflineStateWidget), findsOneWidget);
      expect(
          find.textContaining('No pudimos cargar las rutas'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets(
        '2. Con datos reales de la API (isDemo = false), muestra la ruta real, no muestra banners demo ni badges demo',
        (WidgetTester tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));

      await tester.pumpWidget(
        MaterialApp(
          home: ExploreRoutesScreen(
            repository: SuccessfulRouteRepository(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verificar la presencia de los datos reales
      expect(find.text('Ruta Central Real'), findsOneWidget);
      expect(find.text('Transportes Reales SA'), findsOneWidget);

      // Verificar que NUNCA aparece ningún badge demo ni mensaje demo
      expect(find.text('DATOS DEMO'), findsNothing);
      expect(find.text('MODO DEMO'), findsNothing);
      expect(
        find.textContaining(
            'Datos de demostración. Las rutas, paradas y coordenadas reales deben'),
        findsNothing,
      );
    });
  });
}
