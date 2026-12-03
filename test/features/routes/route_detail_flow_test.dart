import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/history/domain/journey_history_service.dart';
import 'package:bustrack_mobile/features/history/domain/models/journey_record.dart';
import 'package:bustrack_mobile/features/routes/data/azure_catalog_remote_data_source.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:bustrack_mobile/features/routes/domain/repositories/route_repository.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/route_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _summary = TransportRoute(
  id: 'ruta-real-1',
  code: 'R-01',
  name: 'Ruta Centro',
  companyName: 'Transportes Reales',
  mode: TransportMode.urban,
  originName: 'Terminal Norte',
  destinationName: 'Terminal Sur',
  fare: 15,
  stops: [],
  isDemo: false,
);

const _detail = TransportRoute(
  id: 'ruta-real-1',
  code: 'R-01',
  name: 'Ruta Centro',
  companyName: 'Transportes Reales',
  mode: TransportMode.urban,
  originName: 'Terminal Norte',
  destinationName: 'Terminal Sur',
  fare: 15,
  geometry: [
    GeoPoint(19.4, -99.1),
    GeoPoint(19.45, -99.15),
    GeoPoint(19.5, -99.2),
  ],
  stops: [
    RouteStop(
      id: 's1',
      name: 'Parada Norte',
      location: GeoPoint(19.4, -99.1),
      order: 1,
    ),
    RouteStop(
      id: 's2',
      name: 'Parada Centro',
      location: GeoPoint(19.45, -99.15),
      order: 2,
    ),
    RouteStop(
      id: 's3',
      name: 'Parada Sur',
      location: GeoPoint(19.5, -99.2),
      order: 3,
    ),
  ],
  isDemo: false,
);

class _DetailRouteRepository implements RouteRepository {
  _DetailRouteRepository({this.detail = _detail});

  final TransportRoute? detail;
  String? requestedId;

  @override
  Future<List<TransportRoute>> getRoutes({
    String query = '',
    TransportMode? mode,
  }) async {
    return [_summary];
  }

  @override
  Future<TransportRoute?> getRouteById(String id) async {
    requestedId = id;
    return detail?.id == id ? detail : null;
  }

  @override
  Future<List<RouteStop>> getStops(String routeId) async {
    return detail?.orderedStops ?? const [];
  }
}

/// Evita llamadas de red reales desde la pantalla de detalle.
class _FakeCatalogDataSource extends AzureCatalogRemoteDataSource {
  @override
  Future<Map<String, dynamic>?> getProximaSalida({
    required String rutaId,
    String? paradaId,
  }) async {
    return null;
  }
}

class _FakeHistoryService extends JourneyHistoryService {
  JourneyRecord? startedJourney;
  String? completedJourneyId;

  @override
  JourneyRecord startJourney({
    required String routeId,
    required String routeCode,
    required String routeName,
    required String origin,
    required String destination,
    bool isDemo = false,
  }) {
    final journey = JourneyRecord(
      id: 'journey-test',
      routeId: routeId,
      routeCode: routeCode,
      routeName: routeName,
      origin: origin,
      destination: destination,
      startedAt: DateTime.now(),
      status: JourneyStatus.inProgress,
      isDemo: isDemo,
    );
    startedJourney = journey;
    return journey;
  }

  @override
  void completeJourney(String journeyId) {
    completedJourneyId = journeyId;
  }
}

void main() {
  testWidgets(
      'la pantalla de detalle hidrata paradas y geometría y permite '
      'iniciar y finalizar el recorrido', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final repository = _DetailRouteRepository();
    final history = _FakeHistoryService();

    await tester.pumpWidget(
      MaterialApp(
        home: RouteDetailScreen(
          route: _summary,
          repository: repository,
          catalog: _FakeCatalogDataSource(),
          historyService: history,
        ),
      ),
    );

    await tester.pumpAndSettle();

    // El detalle reemplazó el resumen vacío.
    expect(repository.requestedId, 'ruta-real-1');
    expect(find.text('3 paradas'), findsOneWidget);
    expect(find.text('Parada Norte'), findsWidgets);
    expect(find.text('Parada Centro'), findsWidgets);
    expect(find.text('Parada Sur'), findsWidgets);
    expect(find.text('Comenzar recorrido'), findsOneWidget);

    // El botón está habilitado aunque el resumen no tuviera paradas.
    final button = tester.widget<ElevatedButton>(
      find.ancestor(
        of: find.text('Comenzar recorrido'),
        matching: find.byType(ElevatedButton),
      ),
    );
    expect(button.onPressed, isNotNull);

    await tester.tap(find.text('Comenzar recorrido'));
    await tester.pumpAndSettle();

    // Navegó al viaje en curso con la ruta hidratada.
    expect(find.text('Viaje en curso'), findsOneWidget);
    expect(history.startedJourney?.routeId, 'ruta-real-1');
    // La ruta hidratada llega al viaje: la segunda parada es la siguiente.
    expect(find.textContaining('Parada Centro'), findsWidgets);

    // Finalizar: desplazar hasta el botón del viaje y confirmar.
    await tester.ensureVisible(find.text('Finalizar recorrido'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finalizar recorrido'));
    await tester.pumpAndSettle();

    // El primer toque abre la confirmación; el segundo confirma.
    expect(find.text('Continuar'), findsOneWidget);
    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();

    expect(find.text('Recorrido finalizado'), findsOneWidget);
    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();

    expect(history.completedJourneyId, 'journey-test');
    expect(find.text('Comenzar recorrido'), findsOneWidget);
  });

  testWidgets('muestra el error y no inventa datos si el detalle falla',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: RouteDetailScreen(
          route: _summary,
          repository: _DetailRouteRepository(detail: null),
          catalog: _FakeCatalogDataSource(),
          historyService: _FakeHistoryService(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(
      find.text('No se pudieron cargar las paradas y la geometría de esta '
          'ruta.'),
      findsOneWidget,
    );
    // La ruta sigue siendo seleccionable: no se bloquea el inicio por falta de
    // paradas, solo se informa que no se pudieron cargar.
    expect(find.text('Comenzar recorrido'), findsOneWidget);
  });
}
