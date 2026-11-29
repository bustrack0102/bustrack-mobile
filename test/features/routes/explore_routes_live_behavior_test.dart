import 'package:bustrack_mobile/core/widgets/app_states.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:bustrack_mobile/features/routes/domain/repositories/route_repository.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/explore_routes_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FailingRouteRepository implements RouteRepository {
  @override
  Future<List<TransportRoute>> getRoutes(
      {String query = '', TransportMode? mode}) {
    throw Exception('Error simulado de conexion / servidor 500');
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
        name: 'Ruta Real CDMX',
        companyName: 'Empresa Real',
        mode: TransportMode.urban,
        originName: 'Origen Real',
        destinationName: 'Destino Real',
        fare: 10.0,
        stops: [],
        geometry: [],
        isDemo: false,
      ),
    ];
  }

  @override
  Future<TransportRoute?> getRouteById(String id) async => null;

  @override
  Future<List<RouteStop>> getStops(String routeId) async => const [];
}

void main() {
  testWidgets(
      'ExploreRoutesScreen muestra OfflineStateWidget al fallar la API y no activa modo Demo',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ExploreRoutesScreen(
          repository: FailingRouteRepository(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Debe mostrar el OfflineStateWidget y el botón de reintento
    expect(find.byType(OfflineStateWidget), findsOneWidget);
    expect(
        find.text(
            'No pudimos cargar las rutas. Verifica tu conexión e inténtalo de nuevo.'),
        findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);

    // NO debe existir ningún badge de demo ni mensaje de demo
    expect(find.text('DATOS DEMO'), findsNothing);
    expect(find.textContaining('Datos de demostración'), findsNothing);
    expect(
        find.textContaining('deben provenir de la API central'), findsNothing);
  });

  testWidgets(
      'ExploreRoutesScreen carga ruta real con isDemo false sin avisos demo',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ExploreRoutesScreen(
          repository: SuccessfulRouteRepository(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Debe encontrar la ruta real
    expect(find.text('Ruta Real CDMX'), findsOneWidget);
    expect(find.text('DATOS DEMO'), findsNothing);
    expect(find.textContaining('Datos de demostración'), findsNothing);
  });
}
