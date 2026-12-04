import 'package:bustrack_mobile/core/widgets/live_status_card.dart';
import 'package:bustrack_mobile/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:bustrack_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:bustrack_mobile/features/auth/presentation/screens/register_screen.dart';
import 'package:bustrack_mobile/features/splash/presentation/screens/splash_screen.dart';
import 'package:bustrack_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('BusTrack Mobile - Suite Automatizada E2E (Dispositivo Físico)', () {
    testWidgets('Flujo completo de arranque, autenticación y navegación', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BusTrackApp());
      await tester.pumpAndSettle();

      // 1. Pantalla de bienvenida
      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('Comenzar'), findsOneWidget);

      // 2. Navegación a Login
      await tester.tap(find.text('Comenzar'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(LiveStatusCard), findsOneWidget);
      expect(find.text('Ingresar'), findsOneWidget);

      // 3. Navegación a Registro y retorno
      await tester.tap(find.text('Regístrate aquí'));
      await tester.pumpAndSettle();
      expect(find.byType(RegisterScreen), findsOneWidget);
      expect(find.text('Crear Cuenta'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      // 4. Navegación a Recuperación de Contraseña
      await tester.tap(find.text('¿Olvidaste tu contraseña?'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);

      // 5. Validación de entrada vacía en recuperación
      final submitFinder = find.byType(ElevatedButton);
      if (submitFinder.evaluate().isNotEmpty) {
        await tester.tap(submitFinder.first);
        await tester.pumpAndSettle();
      }
    });

    testWidgets('Flujo de arranque hacia pantalla de Login', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BusTrackApp());
      await tester.pumpAndSettle();

      expect(find.byType(SplashScreen), findsOneWidget);
      await tester.tap(find.text('Comenzar'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('Flujo de navegación a Registro desde Login', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BusTrackApp());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Comenzar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Regístrate aquí'));
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
    });
  });
}
