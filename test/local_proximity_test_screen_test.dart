import 'package:bustrack_mobile/core/map/location_service.dart';
import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/trip/presentation/screens/local_proximity_test_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLocationService implements LocationService {
  @override
  Future<UserLocationResult> requestCurrentPosition() async {
    return UserLocationResult.granted(const GeoPoint(20.0680, -99.3540));
  }
}

void main() {
  group('LocalProximityTestScreen', () {
    testWidgets(
      'Registra inicio con GPS, marca destino cercano y detecta llegada al simular pasos',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: LocalProximityTestScreen(
              locationService: _FakeLocationService(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('1. Registrar mi ubicación (Inicio)'));
        await tester.pumpAndSettle();
        expect(
          find.text('Punto de partida registrado con tu GPS actual.'),
          findsOneWidget,
        );

        await tester.tap(find.text('2. Marcar destino cercano (~35 m)'));
        await tester.pumpAndSettle();
        expect(
          find.text('Destino marcado a ~35 metros del punto de partida.'),
          findsOneWidget,
        );

        // Simular pasos hasta entrar en el radio de 25m
        await tester.ensureVisible(find.text('Simular paso'));
        await tester.pumpAndSettle();
        for (var i = 0; i < 3; i++) {
          await tester.tap(find.text('Simular paso'));
          await tester.pumpAndSettle();
        }

        expect(find.textContaining('¡Llegaste al destino!'), findsWidgets);
      },
    );
  });
}
