import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:bustrack_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:bustrack_mobile/features/auth/presentation/screens/register_screen.dart';
import 'package:bustrack_mobile/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:bustrack_mobile/features/profile/presentation/screens/permissions_manager_screen.dart';
import 'package:bustrack_mobile/features/profile/presentation/screens/profile_screen.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:bustrack_mobile/features/routes/domain/repositories/route_repository.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/admin_route_editor_screen.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/explore_routes_screen.dart';
import 'package:bustrack_mobile/features/trip/presentation/screens/trip_in_progress_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeRouteRepository implements RouteRepository {
  @override
  Future<List<TransportRoute>> getRoutes({
    String query = '',
    TransportMode? mode,
  }) async {
    return const [
      TransportRoute(
        id: 'r-1',
        code: 'R-01',
        name: 'Centro - Norte',
        companyName: 'Empresa Demo',
        mode: TransportMode.urban,
        originName: 'Centro',
        destinationName: 'Norte',
        fare: 12.0,
        frequencyMinutes: 10,
        stops: [
          RouteStop(
            id: 's-1',
            name: 'Parada Central',
            location: GeoPoint(19.4326, -99.1332),
            order: 1,
          ),
        ],
      ),
    ];
  }

  @override
  Future<TransportRoute?> getRouteById(String id) async {
    final routes = await getRoutes();
    return routes.firstWhere((r) => r.id == id);
  }

  @override
  Future<List<RouteStop>> getStops(String routeId) async {
    final route = await getRouteById(routeId);
    return route?.stops ?? const [];
  }
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'bustrack_access_token': 'token-test',
      'bustrack_refresh_token': 'refresh-test',
    });
  });

  testWidgets('LoginScreen renderiza formulario de acceso', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onLoginSuccess: () {},
          onRegisterTap: () {},
          onForgotPasswordTap: () {},
          onDemoTap: () {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byType(TextFormField), findsWidgets);
  });

  testWidgets('RegisterScreen renderiza formulario de registro',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RegisterScreen(
          onRegisterSuccess: (_) {},
          onLoginTap: () {},
          onDemoTap: () {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(RegisterScreen), findsOneWidget);
    expect(find.byType(TextFormField), findsWidgets);
  });

  testWidgets('ForgotPasswordScreen renderiza recuperación', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ForgotPasswordScreen(
          onCodeSent: (_) {},
          onBackToLogin: () {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
  });

  testWidgets('ResetPasswordScreen renderiza restablecimiento', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ResetPasswordScreen(
          email: 'usuario@bustrack.lat',
          onResetSuccess: () {},
          onBack: () {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(ResetPasswordScreen), findsOneWidget);
  });

  testWidgets('ProfileScreen renderiza perfil de usuario', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: ProfileScreen(
          isDemoMode: false,
          onLogout: () {},
          onExplore: () {},
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(ProfileScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('PermissionsManagerScreen renderiza gestor de permisos', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: PermissionsManagerScreen()),
    );
    await tester.pump();
    expect(find.byType(PermissionsManagerScreen), findsOneWidget);
  });

  testWidgets('ExploreRoutesScreen muestra rutas del repositorio', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
          home: ExploreRoutesScreen(repository: _FakeRouteRepository())),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Centro - Norte'), findsOneWidget);
  });

  testWidgets('AdminRouteEditorScreen renderiza editor de ruta', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: AdminRouteEditorScreen()),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AdminRouteEditorScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('TripInProgressScreen renderiza viaje activo', (tester) async {
    const route = TransportRoute(
      id: 'r-1',
      code: 'R-01',
      name: 'Centro - Norte',
      companyName: 'Empresa Demo',
      mode: TransportMode.urban,
      originName: 'Centro',
      destinationName: 'Norte',
      fare: 12.0,
      frequencyMinutes: 10,
      stops: [
        RouteStop(
          id: 's-1',
          name: 'Parada Central',
          location: GeoPoint(19.4326, -99.1332),
          order: 1,
        ),
      ],
    );
    await tester.pumpWidget(
      const MaterialApp(home: TripInProgressScreen(route: route)),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TripInProgressScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
