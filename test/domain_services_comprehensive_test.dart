import 'package:bustrack_mobile/core/map/models/geo_point.dart';
import 'package:bustrack_mobile/core/storage/secure_storage_service.dart';
import 'package:bustrack_mobile/features/auth/data/models/user_model.dart';
import 'package:bustrack_mobile/features/routes/domain/models/route_stop.dart';
import 'package:bustrack_mobile/features/trip/domain/stop_proximity_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  FlutterSecureStorage.setMockInitialValues({});

  group('StopProximityService - Alertas de proximidad', () {
    const stop1 = RouteStop(
      id: 'PAR-1',
      name: 'Centro Tula',
      location: GeoPoint(20.0525, -99.3422),
      order: 1,
    );
    const stop2 = RouteStop(
      id: 'PAR-2',
      name: 'UTTT',
      location: GeoPoint(20.0680, -99.3540),
      order: 2,
    );
    const invalidStop = RouteStop(
      id: 'PAR-INV',
      name: 'Sin Coords',
      location: GeoPoint(0, 0),
      order: 3,
    );

    test('Emite alerta cuando el usuario está dentro del radio (250m)', () {
      final service = StopProximityService(triggerRadiusMeters: 250);
      final alert =
          service.evaluate(const GeoPoint(20.0526, -99.3423), [stop1, stop2]);
      expect(alert, isNotNull);
      expect(alert!.stop.id, 'PAR-1');
    });

    test('No vuelve a alertar la misma parada dos veces', () {
      final service = StopProximityService(triggerRadiusMeters: 250);
      final first =
          service.evaluate(const GeoPoint(20.0526, -99.3423), [stop1, stop2]);
      final second =
          service.evaluate(const GeoPoint(20.0526, -99.3423), [stop1, stop2]);
      expect(first, isNotNull);
      expect(second, isNull);
      expect(service.alertedStopIds, contains('PAR-1'));
    });

    test('No emite alerta si usuario está fuera del radio', () {
      final service = StopProximityService(triggerRadiusMeters: 100);
      final alert =
          service.evaluate(const GeoPoint(20.0600, -99.3480), [stop1, stop2]);
      expect(alert, isNull);
    });

    test('Ignora paradas con coordenadas (0,0)', () {
      final service = StopProximityService(triggerRadiusMeters: 500);
      final alert =
          service.evaluate(const GeoPoint(0.0001, 0.0001), [invalidStop]);
      expect(alert, isNull);
    });

    test('Retorna null si ubicación de usuario es inválida', () {
      final service = StopProximityService();
      final alert = service.evaluate(const GeoPoint(120, -99), [stop1]);
      expect(alert, isNull);
    });

    test('alertedStopIds es inmutable externamente', () {
      final service = StopProximityService();
      expect(() => service.alertedStopIds.add('X'), throwsUnsupportedError);
    });
  });

  group('UserModel - Serialización y compatibilidad', () {
    test('fromJson parsea usuario estándar en camelCase', () {
      final user = UserModel.fromJson({
        'id': 'u-1',
        'nombreCompleto': 'Jose Lopez',
        'correo': 'jose@uttt.edu.mx',
        'rol': 'Usuario',
        'consentimientoSensoresActivo': true,
      });
      expect(user.id, 'u-1');
      expect(user.nombreCompleto, 'Jose Lopez');
      expect(user.correo, 'jose@uttt.edu.mx');
      expect(user.rol, 'Usuario');
      expect(user.consentimientoSensoresActivo, isTrue);
    });

    test('fromJson aplica valores por defecto cuando faltan campos', () {
      final user = UserModel.fromJson({});
      expect(user.id, '');
      expect(user.rol, isNotEmpty);
      expect(user.consentimientoSensoresActivo, isFalse);
    });

    test('toJson conserva todos los campos requeridos', () {
      final user = UserModel(
        id: 'u-2',
        nombreCompleto: 'Admin',
        correo: 'admin@uttt.edu.mx',
        rol: 'Admin',
        consentimientoSensoresActivo: false,
      );
      final map = user.toJson();
      expect(map['id'], 'u-2');
      expect(map['correo'], 'admin@uttt.edu.mx');
      expect(map['rol'], 'Admin');
    });
  });

  group('RouteStop - Propiedades y copyWith', () {
    test('hasValidCoordinates es true con coordenadas reales', () {
      const s = RouteStop(
        id: '1',
        name: 'Parada A',
        location: GeoPoint(20.05, -99.34),
        order: 1,
      );
      expect(s.hasValidCoordinates, isTrue);
      expect(s.latitude, 20.05);
      expect(s.longitude, -99.34);
    });

    test('copyWith actualiza nombre manteniendo id y orden', () {
      const s = RouteStop(
        id: '1',
        name: 'Original',
        location: GeoPoint(20.05, -99.34),
        order: 1,
      );
      final updated = s.copyWith(name: 'Actualizada');
      expect(updated.id, '1');
      expect(updated.order, 1);
      expect(updated.name, 'Actualizada');
    });
  });

  group('SecureStorageService - Persistencia cifrada de sesión', () {
    setUp(() async {
      FlutterSecureStorage.setMockInitialValues({});
      await SecureStorageService().clearSession();
    });

    test('Guarda y recupera accessToken y refreshToken', () async {
      final storage = SecureStorageService();
      await storage.saveTokens(accessToken: 'jwt-123', refreshToken: 'ref-456');
      expect(await storage.getAccessToken(), 'jwt-123');
      expect(await storage.getRefreshToken(), 'ref-456');
    });

    test('Guarda y recupera datos de perfil de usuario', () async {
      final storage = SecureStorageService();
      await storage.saveUserData(
        id: 'usr-1',
        name: 'Estudiante UTTT',
        email: 'estudiante@uttt.edu.mx',
        role: 'Usuario',
      );
      final data = await storage.getUserData();
      expect(data['id'], 'usr-1');
      expect(data['name'], 'Estudiante UTTT');
      expect(data['email'], 'estudiante@uttt.edu.mx');
      expect(data['role'], 'Usuario');
    });

    test('clearAll elimina tokens y datos de usuario al cerrar sesión',
        () async {
      final storage = SecureStorageService();
      await storage.saveTokens(accessToken: 'jwt-123', refreshToken: 'ref-456');
      await storage.saveUserData(
        id: 'usr-1',
        name: 'Estudiante',
        email: 'a@uttt.edu.mx',
        role: 'Usuario',
      );
      await storage.clearSession();
      expect(await storage.getAccessToken(), isNull);
      expect(await storage.getRefreshToken(), isNull);
    });
  });
}
