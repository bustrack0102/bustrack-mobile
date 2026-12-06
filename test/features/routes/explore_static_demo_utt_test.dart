import 'package:bustrack_mobile/core/map/location_service.dart';
import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/routes/data/static_demo/uttt_campus_data.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:bustrack_mobile/features/routes/domain/repositories/route_repository.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/explore_routes_screen.dart';
import 'package:bustrack_mobile/features/routes/presentation/widgets/route_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _EmptyRouteRepository implements RouteRepository {
  const _EmptyRouteRepository();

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

class _EntranceLocationService implements LocationService {
  const _EntranceLocationService();

  @override
  Future<UserLocationResult> requestCurrentPosition() async {
    return UserLocationResult.granted(
      UtttCampus.entrada.point,
      accuracyMeters: 5,
    );
  }
}

void main() {
  testWidgets(
      'detecta la Entrada UTTT por GPS y muestra las tres rutas estáticas',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const MaterialApp(
        home: ExploreRoutesScreen(
          repository: _EmptyRouteRepository(),
          locationService: _EntranceLocationService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Usar mi ubicación como origen').first);
    await tester.pumpAndSettle();

    expect(
      find.text('Entrada - Vinculación - Biblioteca - Multimedios'),
      findsOneWidget,
    );
    expect(find.text('UTTT'), findsWidgets);
    expect(
      find.textContaining('3 rutas de demostración estática'),
      findsOneWidget,
    );

    // Las tres alternativas se pueden recorrer y seleccionar individualmente.
    final scrollable = find.byType(Scrollable).last;
    for (final name in [
      'Entrada - Vinculación - Biblioteca - Multimedios',
      'Entrada - Servicio Médico - Idiomas - Multimedios',
      'Entrada - Servicio Médico - Química - Idiomas - Multimedios',
    ]) {
      await tester.scrollUntilVisible(
        find.text(name),
        250,
        scrollable: scrollable,
      );
      await tester.pumpAndSettle();
      expect(find.text(name), findsOneWidget);

      await tester.tap(find.text(name));
      await tester.pumpAndSettle();

      final card = tester.widget<RouteCard>(
        find.ancestor(
          of: find.text(name),
          matching: find.byType(RouteCard),
        ),
      );
      expect(card.isSelected, isTrue, reason: 'Debe seleccionarse $name');
    }
  });

  test('las rutas UTTT estáticas no requieren calificación', () {
    for (final route in UtttCampus.routes) {
      expect(route.requiresRating, isFalse);
      expect(route.isStaticDemo, isTrue);
      expect(
        route.sourceLabel,
        'Demostración estática UTTT',
      );
    }
    // El catálogo estático no depende de la red ni de GeoPoint externo.
    expect(
      UtttCampus.routes.first.originPoint,
      isA<GeoPoint>(),
    );
  });
}
