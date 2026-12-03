import 'package:bustrack_mobile/core/storage/secure_storage_service.dart';
import 'package:bustrack_mobile/features/auth/data/auth_remote_data_source.dart';
import 'package:bustrack_mobile/features/auth/data/auth_repository_impl.dart';
import 'package:bustrack_mobile/features/auth/data/models/user_model.dart';
import 'package:bustrack_mobile/features/discover/presentation/screens/discover_screen.dart';
import 'package:bustrack_mobile/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:bustrack_mobile/features/profile/presentation/screens/privacy_policy_screen.dart';
import 'package:bustrack_mobile/features/routes/data/azure_catalog_remote_data_source.dart';
import 'package:bustrack_mobile/features/routes/data/models/api_models.dart';
import 'package:bustrack_mobile/features/routes/data/recomendaciones_remote_data_source.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/routes/domain/models/transport_route.dart';
import 'package:bustrack_mobile/features/routes/domain/repositories/route_repository.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/admin_route_management_screen.dart';
import 'package:bustrack_mobile/features/routes/presentation/screens/ai_trip_assistant_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCatalog extends AzureCatalogRemoteDataSource {
  _FakeCatalog({this.fail = false});

  final bool fail;

  @override
  Future<List<MedioTransporteModel>> getMediosTransporte() async {
    if (fail) throw Exception('sin red');
    return [
      MedioTransporteModel(
        id: 'm1',
        clave: 'BUS',
        nombre: 'Autobús',
      ),
    ];
  }

  @override
  Future<List<EmpresaModel>> getEmpresas({String? q, String? municipio}) async {
    if (fail) throw Exception('sin red');
    return [
      EmpresaModel(
        id: 'e1',
        nombre: 'Empresa Metropolitana',
        siglas: 'EM',
        calificacionPromedio: 4.5,
        totalEvaluaciones: 10,
      ),
    ];
  }

  @override
  Future<List<DestinoTuristicoModel>> getDestinos({String? categoria}) async {
    if (fail) throw Exception('sin red');
    return [
      DestinoTuristicoModel(
        id: 'd1',
        nombre: 'Centro Histórico',
        categoria: 'Cultural',
        latitud: 19.43,
        longitud: -99.13,
        calificacionPromedio: 4.7,
      ),
    ];
  }
}

class _FakeRecomendaciones extends RecomendacionesRemoteDataSource {
  @override
  Future<List<RecomendacionResponse>> getHistorial() async => const [];

  @override
  Future<RecomendacionResponse?> solicitarRecomendacion(
    RecomendacionRequest request,
  ) async {
    return const RecomendacionResponse(
      id: 'rec-1',
      recomendacion: 'Usa la ruta M-05 desde Central Poniente.',
      rutasSugeridas: ['M-05 · Panorámica'],
      tiempoEstimado: '45 min',
      fechaCreacion: '2026-12-03T10:00:00Z',
    );
  }
}

class _FakeRouteRepository implements RouteRepository {
  @override
  Future<List<TransportRoute>> getRoutes({
    String query = '',
    TransportMode? mode,
  }) async {
    return [
      const TransportRoute(
        id: 'r1',
        code: 'M-05',
        name: 'Ruta Panorámica',
        companyName: 'Empresa Metropolitana',
        mode: TransportMode.urban,
        originName: 'Central',
        destinationName: 'Sierra',
        fare: 18.5,
        stops: [],
      ),
    ];
  }

  @override
  Future<TransportRoute?> getRouteById(String id) async => null;

  @override
  Future<List<RouteStop>> getStops(String routeId) async => [];
}

class _FakeProfileRemote extends AuthRemoteDataSource {
  Object? updateError;

  @override
  Future<UserModel> updatePerfilMe({
    required String nombreCompleto,
    required String correo,
    String? passwordActual,
    String? nuevaPassword,
  }) async {
    final error = updateError;
    if (error != null) throw error;
    return UserModel(
      id: 'usr-1',
      nombreCompleto: nombreCompleto,
      correo: correo,
      rol: 'Usuario',
    );
  }
}

/// Empuja el widget sobre una ruta real para que `Navigator.pop` funcione.
Future<void> _pumpPushed(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => child),
            ),
            child: const Text('ABRIR'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('ABRIR'));
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('PrivacyPolicyScreen', () {
    testWidgets('renderiza aviso, secciones y declaración sin rastreo',
        (tester) async {
      await _pumpPushed(tester, const PrivacyPolicyScreen());

      expect(find.text('Privacidad y Protección'), findsOneWidget);
      expect(find.text('Aviso de Privacidad Integral'), findsOneWidget);
      expect(find.text('1. Información que recopilamos'), findsOneWidget);
      expect(find.text('D. Información de Ubicación'), findsOneWidget);
      expect(find.textContaining('Nombre completo', findRichText: true),
          findsWidgets);
      expect(find.text('Cumplimiento ARCO'), findsOneWidget);
    });

    testWidgets('modo modal exige aceptación antes de continuar',
        (tester) async {
      var accepted = false;
      await _pumpPushed(
        tester,
        PrivacyPolicyScreen(
          isModalMode: true,
          onAccept: () => accepted = true,
        ),
      );

      await tester.ensureVisible(find.text('Aceptar y Continuar'));
      await tester.tap(find.text('Aceptar y Continuar'));
      await tester.pump();
      expect(accepted, isFalse);

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.ensureVisible(find.text('Aceptar y Continuar'));
      await tester.tap(find.text('Aceptar y Continuar'));
      await tester.pumpAndSettle();

      expect(accepted, isTrue);
    });
  });

  group('EditProfileScreen', () {
    testWidgets('valida nombre vacío antes de guardar', (tester) async {
      final repository = AuthRepositoryImpl.forTesting(
        remoteDataSource: _FakeProfileRemote(),
        storage: SecureStorageService(),
      );
      await _pumpPushed(
        tester,
        EditProfileScreen(
          user: UserModel(
            id: 'usr-1',
            nombreCompleto: '',
            correo: 'ana@example.com',
            rol: 'Usuario',
          ),
          onSaved: () {},
          authRepository: repository,
        ),
      );

      await tester.tap(find.text('Guardar Cambios'));
      await tester.pump();

      expect(find.text('Ingresa tu nombre'), findsWidgets);
    });

    testWidgets('guarda cambios y notifica al caller', (tester) async {
      var saved = false;
      final repository = AuthRepositoryImpl.forTesting(
        remoteDataSource: _FakeProfileRemote(),
        storage: SecureStorageService(),
      );
      await _pumpPushed(
        tester,
        EditProfileScreen(
          user: UserModel(
            id: 'usr-1',
            nombreCompleto: 'Ana Pérez',
            correo: 'ana@example.com',
            rol: 'Usuario',
          ),
          onSaved: () => saved = true,
          authRepository: repository,
        ),
      );

      await tester.enterText(
        find.widgetWithText(TextField, 'Ana Pérez'),
        'Ana Actualizada',
      );
      await tester.tap(find.text('Guardar Cambios'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Perfil actualizado correctamente en Azure.'),
          findsOneWidget);
      expect(saved, isTrue);
    });
  });

  group('DiscoverScreen', () {
    testWidgets('muestra catálogos y navega al asistente IA', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: DiscoverScreen(dataSource: _FakeCatalog())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Descubrir'), findsOneWidget);
      expect(find.text('Medios de transporte'), findsOneWidget);
      expect(find.text('Autobús'), findsOneWidget);
      expect(find.text('Empresa Metropolitana'), findsOneWidget);

      await tester.tap(find.byTooltip('Asistente de Viaje IA'));
      await tester.pumpAndSettle();
      expect(find.text('Asistente de Viaje IA'), findsOneWidget);
    });

    testWidgets('muestra estado offline ante error de red', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: DiscoverScreen(dataSource: _FakeCatalog(fail: true))),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('No pudimos cargar los catálogos'),
          findsOneWidget);
    });
  });

  group('AiTripAssistantScreen', () {
    testWidgets('valida origen y destino vacíos', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home: AiTripAssistantScreen(dataSource: _FakeRecomendaciones())),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Consultar Itinerario IA'));
      await tester.tap(find.text('Consultar Itinerario IA'));
      await tester.pump();

      expect(
        find.text('Por favor ingresa tanto el origen como el destino.'),
        findsOneWidget,
      );
    });

    testWidgets('muestra recomendación generada por el servicio',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
            home: AiTripAssistantScreen(dataSource: _FakeRecomendaciones())),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Central Poniente');
      await tester.enterText(find.byType(TextField).at(1), 'Sierra');
      await tester.ensureVisible(find.text('Consultar Itinerario IA'));
      await tester.tap(find.text('Consultar Itinerario IA'));
      await tester.pumpAndSettle();

      expect(find.text('Recomendación generada'), findsOneWidget);
      expect(
        find.textContaining('Usa la ruta M-05'),
        findsOneWidget,
      );
    });
  });

  group('AdminRouteManagementScreen', () {
    testWidgets('lista rutas desde el repositorio inyectado', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AdminRouteManagementScreen(
            repository: _FakeRouteRepository(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gestión de Rutas y Mapa'), findsOneWidget);
      expect(find.textContaining('Ruta Panorámica'), findsOneWidget);
    });
  });
}
