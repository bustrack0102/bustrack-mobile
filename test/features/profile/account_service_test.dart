import 'package:bustrack_mobile/core/storage/secure_storage_service.dart';
import 'package:bustrack_mobile/features/auth/data/auth_remote_data_source.dart';
import 'package:bustrack_mobile/features/auth/data/auth_repository_impl.dart';
import 'package:bustrack_mobile/features/profile/domain/account_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDeleteRemote extends AuthRemoteDataSource {
  _FakeDeleteRemote({this.error});

  final Object? error;

  @override
  Future<void> deleteCuentaMe({required String passwordConfirmacion}) async {
    final e = error;
    if (e != null) throw e;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  group('AccountService — baja de cuenta', () {
    test('requestDeletion informa éxito cuando la API confirma', () async {
      final service = AccountService(
        authRepository: AuthRepositoryImpl.forTesting(
          remoteDataSource: _FakeDeleteRemote(),
          storage: SecureStorageService(),
        ),
      );

      final result = await service.requestDeletion(
        passwordConfirmacion: 'Secreta1!',
      );

      expect(result.deleted, isTrue);
      expect(result.message, contains('eliminados'));
    });

    test('requestDeletion informa fallo sin ocultar el error', () async {
      final service = AccountService(
        authRepository: AuthRepositoryImpl.forTesting(
          remoteDataSource: _FakeDeleteRemote(error: Exception('403')),
          storage: SecureStorageService(),
        ),
      );

      final result = await service.requestDeletion(
        passwordConfirmacion: 'mala',
      );

      expect(result.deleted, isFalse);
      expect(result.message, contains('No se pudo eliminar'));
    });
  });
}
