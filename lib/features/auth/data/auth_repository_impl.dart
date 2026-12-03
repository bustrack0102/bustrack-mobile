import 'package:flutter/foundation.dart';

import '../../../core/storage/secure_storage_service.dart';
import '../../notifications/data/push_notification_service.dart';
import '../../sensors/domain/services/accelerometer_service.dart';
import '../domain/auth_repository.dart';
import 'auth_remote_data_source.dart';
import 'models/user_model.dart';

/// Implementación del repositorio de Autenticación conectando la API de Azure con el almacenamiento seguro.
class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remoteDataSource;
  final SecureStorageService _storage;

  static final AuthRepositoryImpl _instance = AuthRepositoryImpl._internal();
  factory AuthRepositoryImpl() => _instance;

  AuthRepositoryImpl._internal()
      : _remoteDataSource = AuthRemoteDataSource(),
        _storage = SecureStorageService();

  /// Constructor para pruebas automatizadas con dependencias sustituibles.
  /// No se usa en runtime de producción.
  @visibleForTesting
  AuthRepositoryImpl.forTesting({
    required AuthRemoteDataSource remoteDataSource,
    required SecureStorageService storage,
  })  : _remoteDataSource = remoteDataSource,
        _storage = storage;

  @override
  Future<UserModel> login({
    required String correo,
    required String password,
  }) async {
    final authResponse = await _remoteDataSource.login(
      correo: correo,
      password: password,
    );

    // Guardar tokens de acceso y renovacion de forma encriptada
    await _storage.saveTokens(
      accessToken: authResponse.accessToken,
      refreshToken: authResponse.refreshToken,
    );

    UserModel user;
    if (authResponse.usuario != null) {
      user = authResponse.usuario!;
    } else {
      user = await _remoteDataSource.getPerfilMe();
    }

    await _storage.saveUserData(
      id: user.id,
      name: user.nombreCompleto,
      email: user.correo,
      role: user.rol,
    );

    await _registerPushDevice();
    return user;
  }

  @override
  Future<UserModel> registro({
    required String nombreCompleto,
    required String correo,
    required String password,
    required String confirmacionPassword,
    required bool aceptaAvisoPrivacidad,
  }) async {
    final authResponse = await _remoteDataSource.registro(
      nombreCompleto: nombreCompleto,
      correo: correo,
      password: password,
      confirmacionPassword: confirmacionPassword,
      aceptaAvisoPrivacidad: aceptaAvisoPrivacidad,
    );

    await _storage.saveTokens(
      accessToken: authResponse.accessToken,
      refreshToken: authResponse.refreshToken,
    );

    UserModel user;
    if (authResponse.usuario != null) {
      user = authResponse.usuario!;
    } else {
      user = await _remoteDataSource.getPerfilMe();
    }

    await _storage.saveUserData(
      id: user.id,
      name: user.nombreCompleto,
      email: user.correo,
      role: user.rol,
    );

    await _registerPushDevice();
    return user;
  }

  @override
  Future<void> logout() async {
    AccelerometerService().revokeConsent();
    try {
      await PushNotificationService().unregisterCurrentDevice();
    } catch (_) {
      // La desvinculación Push nunca debe impedir el cierre de sesión local.
    }
    try {
      final refreshToken = await _storage.getRefreshToken();
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _remoteDataSource.logout(refreshToken);
      }
    } catch (_) {
      // Si falla la peticion de logout en backend por red, igual se limpia la sesion local
    } finally {
      await _storage.clearSession();
    }
  }

  @override
  Future<UserModel?> getPerfilMe() async {
    try {
      return await _remoteDataSource.getPerfilMe();
    } catch (_) {
      // Si no hay conexion o fallo, intentar recuperar los datos guardados en local
      final id = await _storage.getUserId();
      final name = await _storage.getUserName();
      final email = await _storage.getUserEmail();
      final role = await _storage.getUserRole();

      if (id != null && name != null && email != null) {
        return UserModel(
          id: id,
          nombreCompleto: name,
          correo: email,
          rol: role ?? 'Usuario',
        );
      }
      return null;
    }
  }

  @override
  Future<bool> hasActiveSession() async {
    final token = await _storage.getAccessToken();
    return token != null && token.isNotEmpty;
  }

  @override
  Future<UserModel> updatePerfilMe({
    required String nombreCompleto,
    required String correo,
    String? passwordActual,
    String? nuevaPassword,
  }) async {
    final updated = await _remoteDataSource.updatePerfilMe(
      nombreCompleto: nombreCompleto,
      correo: correo,
      passwordActual: passwordActual,
      nuevaPassword: nuevaPassword,
    );

    await _storage.saveUserData(
      id: updated.id,
      name: updated.nombreCompleto,
      email: updated.correo,
      role: updated.rol,
    );

    return updated;
  }

  @override
  Future<void> deleteCuentaMe({required String passwordConfirmacion}) async {
    AccelerometerService().revokeConsent();
    try {
      await PushNotificationService().unregisterCurrentDevice();
    } catch (_) {
      // La desvinculación Push nunca debe impedir la eliminación de cuenta.
    }
    try {
      await _remoteDataSource.deleteCuentaMe(
          passwordConfirmacion: passwordConfirmacion);
    } finally {
      await _storage.clearSession();
    }
  }

  Future<void> _registerPushDevice() async {
    try {
      await PushNotificationService().registerCurrentDevice();
    } catch (_) {
      // El Push es opcional: un fallo de Firebase/red no bloquea el login.
    }
  }

  @override
  Future<void> solicitarRecuperacionPassword(String correo) async {
    await _remoteDataSource.solicitarRecuperacionPassword(correo);
  }

  @override
  Future<void> restablecerPassword({
    required String correo,
    required String token,
    required String nuevaPassword,
    required String confirmacionPassword,
  }) async {
    await _remoteDataSource.restablecerPassword(
      correo: correo,
      token: token,
      nuevaPassword: nuevaPassword,
      confirmacionPassword: confirmacionPassword,
    );
  }
}
