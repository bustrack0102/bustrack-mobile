import 'package:bustrack_mobile/core/config/api_config.dart';
import 'package:bustrack_mobile/core/storage/secure_storage_service.dart';
import 'package:bustrack_mobile/core/widgets/live_status_card.dart';
import 'package:bustrack_mobile/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:bustrack_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:bustrack_mobile/features/auth/presentation/screens/register_screen.dart';
import 'package:bustrack_mobile/features/splash/presentation/screens/splash_screen.dart';
import 'package:bustrack_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Pulsa «Comenzar» y espera a que la navegación asíncrona (lectura de sesión
/// en almacenamiento seguro) termine, sin depender de tiempos fijos.
Future<void> _tapStartAndWaitLogin(WidgetTester tester) async {
  await tester.tap(find.text('Comenzar'));
  for (var i = 0; i < 100; i++) {
    await tester.pump(const Duration(milliseconds: 100));
    if (find.byType(LoginScreen).evaluate().isNotEmpty) break;
  }
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // La app persiste la sesión en almacenamiento seguro. Sin este aislamiento
  // un token de una corrida anterior hace que «Comenzar» abra MainShellScreen
  // y los escenarios que esperan LoginScreen fallan de forma no determinista.
  setUp(() async {
    await SecureStorageService().clearSession();
  });

  tearDown(() async {
    await SecureStorageService().clearSession();
  });

  group('BusTrack Mobile - Suite E2E Dispositivo Físico Android', () {
    testWidgets('1. Arranque muestra SplashScreen con botón Comenzar', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BusTrackApp());
      await tester.pumpAndSettle();

      expect(find.byType(SplashScreen), findsOneWidget);
      expect(find.text('Comenzar'), findsOneWidget);
    });

    testWidgets('2. Navegación Splash -> Login muestra LiveStatusCard', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BusTrackApp());
      await tester.pumpAndSettle();

      await _tapStartAndWaitLogin(tester);

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(LiveStatusCard), findsOneWidget);
      expect(find.text('Ingresar'), findsOneWidget);
    });

    testWidgets('3. Login -> Register muestra formulario de registro completo',
        (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BusTrackApp());
      await tester.pumpAndSettle();

      await _tapStartAndWaitLogin(tester);

      await tester.tap(find.text('Regístrate aquí'));
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
      expect(find.text('Crear Cuenta'), findsOneWidget);
    });

    testWidgets('4. Login -> ForgotPassword y retorno seguro', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BusTrackApp());
      await tester.pumpAndSettle();

      await _tapStartAndWaitLogin(tester);

      await tester.tap(find.text('¿Olvidaste tu contraseña?'));
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('5. Login rechaza envío vacío sin cerrar la app', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BusTrackApp());
      await tester.pumpAndSettle();

      await _tapStartAndWaitLogin(tester);

      await tester.tap(find.text('Ingresar'));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('6. ApiConfig apunta a Azure Container Apps en producción', (
      WidgetTester tester,
    ) async {
      expect(ApiConfig.currentEnvironment, ApiEnvironment.azureContainerApps);
      expect(ApiConfig.baseUrl, startsWith('https://'));
    });

    testWidgets(
        '7. SecureStorageService persiste y limpia tokens en dispositivo', (
      WidgetTester tester,
    ) async {
      final storage = SecureStorageService();
      await storage.saveTokens(
        accessToken: 'e2e-access-token',
        refreshToken: 'e2e-refresh-token',
      );
      expect(await storage.getAccessToken(), 'e2e-access-token');
      await storage.clearSession();
      expect(await storage.getAccessToken(), isNull);
    });

    testWidgets('Flujo de arranque hacia pantalla de Login', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BusTrackApp());
      await tester.pumpAndSettle();

      expect(find.byType(SplashScreen), findsOneWidget);
      await _tapStartAndWaitLogin(tester);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('Flujo de navegación a Registro desde Login', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(const BusTrackApp());
      await tester.pumpAndSettle();

      await _tapStartAndWaitLogin(tester);
      await tester.tap(find.text('Regístrate aquí'));
      await tester.pumpAndSettle();

      expect(find.byType(RegisterScreen), findsOneWidget);
    });
  });
}
