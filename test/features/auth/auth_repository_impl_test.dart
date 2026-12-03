import 'package:bustrack_mobile/core/storage/secure_storage_service.dart';
import 'package:bustrack_mobile/features/auth/data/auth_remote_data_source.dart';
import 'package:bustrack_mobile/features/auth/data/auth_repository_impl.dart';
import 'package:bustrack_mobile/features/auth/data/models/user_model.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

/// Doble de pruebas del data source remoto: nunca toca la red.
class _FakeAuthRemoteDataSource extends AuthRemoteDataSource {
  AuthResponseModel loginResult = _authResponse();
  AuthResponseModel registroResult = _authResponse();
  UserModel? perfilResult = _user();
  Object? loginError;
  Object? registroError;
  Object? perfilError;
  Object? logoutError;
  Object? deleteError;
  Object? updateError;

  String? logoutRefreshToken;
  String? deletedPassword;
  Map<String, dynamic>? updatedPayload;

  static AuthResponseModel _authResponse({UserModel? user}) {
    return AuthResponseModel(
      usuario: user ?? _user(),
      accessToken: 'access-token',
      refreshToken: 'refresh-token',
      expiraEnSegundos: 3600,
    );
  }

  static UserModel _user() => UserModel(
        id: 'usr-1',
        nombreCompleto: 'Ana Pérez',
        correo: 'ana@example.com',
        rol: 'Usuario',
      );

  @override
  Future<AuthResponseModel> login({
    required String correo,
    required String password,
  }) async {
    final error = loginError;
    if (error != null) throw error;
    return loginResult;
  }

  @override
  Future<AuthResponseModel> registro({
    required String nombreCompleto,
    required String correo,
    required String password,
    required String confirmacionPassword,
    required bool aceptaAvisoPrivacidad,
  }) async {
    final error = registroError;
    if (error != null) throw error;
    return registroResult;
  }

  @override
  Future<void> logout(String refreshToken) async {
    logoutRefreshToken = refreshToken;
    final error = logoutError;
    if (error != null) throw error;
  }

  @override
  Future<UserModel> getPerfilMe() async {
    final error = perfilError;
    if (error != null) throw error;
    final profile = perfilResult;
    if (profile == null) throw StateError('sin perfil');
    return profile;
  }

  @override
  Future<UserModel> updatePerfilMe({
    required String nombreCompleto,
    required String correo,
    String? passwordActual,
    String? nuevaPassword,
  }) async {
    final error = updateError;
    if (error != null) throw error;
    updatedPayload = {
      'nombreCompleto': nombreCompleto,
      'correo': correo,
    };
    return UserModel(
      id: 'usr-1',
      nombreCompleto: nombreCompleto,
      correo: correo,
      rol: 'Usuario',
    );
  }

  @override
  Future<void> deleteCuentaMe({required String passwordConfirmacion}) async {
    deletedPassword = passwordConfirmacion;
    final error = deleteError;
    if (error != null) throw error;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeAuthRemoteDataSource remote;
  late SecureStorageService storage;
  late AuthRepositoryImpl repository;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    remote = _FakeAuthRemoteDataSource();
    storage = SecureStorageService();
    repository = AuthRepositoryImpl.forTesting(
      remoteDataSource: remote,
      storage: storage,
    );
  });

  group('AuthRepositoryImpl — sesión, tokens y recuperación local', () {
    test('login guarda tokens y datos del usuario', () async {
      final user = await repository.login(
        correo: 'ana@example.com',
        password: 'secreta',
      );

      expect(user.id, 'usr-1');
      expect(await storage.getAccessToken(), 'access-token');
      expect(await storage.getRefreshToken(), 'refresh-token');
      expect(await storage.getUserName(), 'Ana Pérez');
      expect(await storage.hasActiveSession(), isTrue);
    });

    test('login pide el perfil cuando la respuesta no trae usuario', () async {
      remote.loginResult = AuthResponseModel(
        accessToken: 'a',
        refreshToken: 'r',
      );

      final user = await repository.login(
        correo: 'ana@example.com',
        password: 'secreta',
      );

      expect(user.correo, 'ana@example.com');
      expect(await storage.getUserEmail(), 'ana@example.com');
    });

    test('login fallido no persiste tokens', () async {
      remote.loginError = Exception('credenciales');

      await expectLater(
        repository.login(correo: 'x@y.com', password: 'mala'),
        throwsException,
      );
      expect(await storage.getAccessToken(), isNull);
      expect(await storage.hasActiveSession(), isFalse);
    });

    test('registro guarda tokens y datos del usuario', () async {
      await repository.registro(
        nombreCompleto: 'Ana Pérez',
        correo: 'ana@example.com',
        password: 'Secreta1!',
        confirmacionPassword: 'Secreta1!',
        aceptaAvisoPrivacidad: true,
      );

      expect(await storage.getAccessToken(), 'access-token');
      expect(await storage.getUserId(), 'usr-1');
    });

    test('logout revoca en API y limpia la sesión local', () async {
      await storage.saveTokens(
        accessToken: 'a',
        refreshToken: 'refresh-1',
      );
      await storage.saveUserData(
        id: 'usr-1',
        name: 'Ana',
        email: 'ana@example.com',
        role: 'Usuario',
      );

      await repository.logout();

      expect(remote.logoutRefreshToken, 'refresh-1');
      expect(await storage.getAccessToken(), isNull);
      expect(await storage.getRefreshToken(), isNull);
      expect(await storage.getUserId(), isNull);
    });

    test('logout limpia la sesión aunque la API falle', () async {
      await storage.saveTokens(accessToken: 'a', refreshToken: 'r');
      remote.logoutError = Exception('sin red');

      await expectLater(repository.logout(), completes);

      expect(await storage.getAccessToken(), isNull);
    });

    test('getPerfilMe usa la API cuando está disponible', () async {
      final user = await repository.getPerfilMe();
      expect(user?.id, 'usr-1');
    });

    test('getPerfilMe cae al almacenamiento local si la API falla', () async {
      remote.perfilError = Exception('sin red');
      await storage.saveUserData(
        id: 'usr-local',
        name: 'Local',
        email: 'local@example.com',
        role: 'Usuario',
      );

      final user = await repository.getPerfilMe();

      expect(user?.id, 'usr-local');
      expect(user?.nombreCompleto, 'Local');
    });

    test('getPerfilMe devuelve null sin caché local', () async {
      remote.perfilError = Exception('sin red');
      expect(await repository.getPerfilMe(), isNull);
    });

    test('hasActiveSession refleja el token almacenado', () async {
      expect(await repository.hasActiveSession(), isFalse);
      await storage.saveTokens(accessToken: 'a', refreshToken: 'r');
      expect(await repository.hasActiveSession(), isTrue);
    });

    test('updatePerfilMe actualiza la caché local', () async {
      final user = await repository.updatePerfilMe(
        nombreCompleto: 'Ana Nueva',
        correo: 'nueva@example.com',
      );

      expect(user.nombreCompleto, 'Ana Nueva');
      expect(await storage.getUserName(), 'Ana Nueva');
      expect(await storage.getUserEmail(), 'nueva@example.com');
      expect(remote.updatedPayload?['nombreCompleto'], 'Ana Nueva');
    });

    test('deleteCuentaMe limpia la sesión tras eliminación exitosa', () async {
      await storage.saveTokens(accessToken: 'a', refreshToken: 'r');

      await repository.deleteCuentaMe(passwordConfirmacion: 'Secreta1!');

      expect(remote.deletedPassword, 'Secreta1!');
      expect(await storage.getAccessToken(), isNull);
    });

    test('deleteCuentaMe limpia la sesión incluso si la API falla', () async {
      await storage.saveTokens(accessToken: 'a', refreshToken: 'r');
      remote.deleteError = Exception('404');

      await expectLater(
        repository.deleteCuentaMe(passwordConfirmacion: 'Secreta1!'),
        throwsException,
      );
      expect(await storage.getAccessToken(), isNull);
    });
  });
}
