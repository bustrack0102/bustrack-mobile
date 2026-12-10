import 'package:bustrack_mobile/core/config/api_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('OWASP Mobile M5 - Comunicación segura', () {
    test('acepta HTTPS remoto y HTTP únicamente en localhost/emulador', () {
      expect(
        ApiConfig.isSecureBaseUrl('https://api.bustrack.lat'),
        isTrue,
      );
      expect(
        ApiConfig.isSecureBaseUrl('http://localhost:8080'),
        isTrue,
      );
      expect(
        ApiConfig.isSecureBaseUrl('http://10.0.2.2:8080'),
        isTrue,
      );
      expect(
        ApiConfig.isSecureBaseUrl('http://api.bustrack.lat'),
        isFalse,
      );
      expect(
        ApiConfig.isSecureBaseUrl('ftp://api.bustrack.lat'),
        isFalse,
      );
    });

    test('la URL por defecto en Azure Container Apps usa HTTPS', () {
      expect(ApiConfig.baseUrl.startsWith('https://'), isTrue);
      expect(ApiConfig.isSecureBaseUrl(ApiConfig.baseUrl), isTrue);
    });
  });
}
