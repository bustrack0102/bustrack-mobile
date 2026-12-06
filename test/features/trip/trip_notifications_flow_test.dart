import 'dart:async';

import 'package:bustrack_mobile/core/map/location_service.dart';
import 'package:bustrack_mobile/features/history/domain/journey_history_service.dart';
import 'package:bustrack_mobile/features/history/domain/models/journey_record.dart';
import 'package:bustrack_mobile/features/notifications/data/system_trip_notification_service.dart';
import 'package:bustrack_mobile/features/routes/data/static_demo/uttt_campus_data.dart';
import 'package:bustrack_mobile/features/trip/presentation/screens/trip_in_progress_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeChannel implements TripSystemNotificationChannel {
  int permissionCalls = 0;
  int cancelAllCalls = 0;
  final List<String> bodies = [];

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> requestPermission() async {
    permissionCalls++;
    return true;
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    bodies.add(body);
  }

  @override
  Future<void> cancelAll() async => cancelAllCalls++;
}

class _FakeContinuousLocationService
    implements LocationService, ContinuousLocationService {
  int currentPositionCalls = 0;

  @override
  Future<UserLocationResult> requestCurrentPosition() async {
    currentPositionCalls++;
    return UserLocationResult.granted(
      UtttCampus.entrada.point,
      accuracyMeters: 5,
    );
  }

  @override
  Future<bool> canTrackContinuously() async => true;

  @override
  Stream<UserLocationResult> watchPosition() async* {
    yield UserLocationResult.granted(
      UtttCampus.entrada.point,
      accuracyMeters: 5,
    );
    // Mantiene el flujo abierto como el GPS real.
    await Completer<void>().future;
  }
}

class _FakeHistoryService extends JourneyHistoryService {
  @override
  JourneyRecord startJourney({
    required String routeId,
    required String routeCode,
    required String routeName,
    required String origin,
    required String destination,
    bool isDemo = false,
  }) {
    return JourneyRecord(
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
  }

  @override
  void completeJourney(String journeyId) {}
}

void main() {
  testWidgets(
      'el viaje UTTT pide permiso, publica avisos del sistema y los cancela '
      'al finalizar', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final channel = _FakeChannel();
    final notifications = SystemTripNotificationService(channel: channel);
    final location = _FakeContinuousLocationService();

    await tester.pumpWidget(
      MaterialApp(
        home: TripInProgressScreen(
          route: UtttCampus.routes.first,
          locationService: location,
          systemNotificationService: notifications,
          historyService: _FakeHistoryService(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Activar'), 200);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activar'));
    await tester.pumpAndSettle();

    // Consentimiento explícito antes de solicitar ubicación y notificaciones.
    expect(find.text('Activar seguimiento GPS'), findsOneWidget);
    await tester.tap(find.text('Permitir'));
    await tester.pumpAndSettle();

    expect(channel.permissionCalls, 1);
    expect(location.currentPositionCalls, 1);
    expect(
      channel.bodies,
      contains('Actualmente en Entrada UTTT'),
    );
    expect(
      channel.bodies.any((body) => body.startsWith('Acercándote a ')),
      isTrue,
    );
    // La segunda lectura del flujo no duplica los avisos.
    expect(
      channel.bodies.where((body) => body == 'Actualmente en Entrada UTTT'),
      hasLength(1),
    );

    // Deja expirar los SnackBar para que no cubran el botón inferior.
    for (var second = 0; second < 30; second++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Finalizar viaje'), 300);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Finalizar viaje'));
    await tester.pumpAndSettle();
    expect(find.text('Continuar'), findsOneWidget);
    await tester.tap(find.text('Finalizar'));
    await tester.pumpAndSettle();

    // Inicio del viaje (1) + finalización (1).
    expect(channel.cancelAllCalls, greaterThanOrEqualTo(2));
    expect(find.text('Viaje finalizado'), findsOneWidget);
    // Las rutas UTTT no ofrecen calificación.
    expect(find.text('Calificar ruta'), findsNothing);
    expect(
      find.textContaining('no admite calificación'),
      findsOneWidget,
    );
  });
}
