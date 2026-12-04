import 'package:flutter_test/flutter_test.dart';

bool _isValidEmail(String v) =>
    RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$')
        .hasMatch(v.trim());

bool _isSafeText(String v) {
  final lower = v.toLowerCase();
  return !lower.contains('<script') &&
      !lower.contains('javascript:') &&
      !lower.contains('onerror=') &&
      !lower.contains('drop table');
}

bool _isValidLat(double lat) => lat >= -90.0 && lat <= 90.0;
bool _isValidLon(double lon) => lon >= -180.0 && lon <= 180.0;

void main() {
  group('Validación Masiva de Correos Institucionales y Personales', () {
    final validEmails = [
      '22300243@uttt.edu.mx',
      'admin@bustrack.uttt.edu.mx',
      'docente.qa@uttt.edu.mx',
      'usuario_1@gmail.com',
      'movilidad+hidalgo@outlook.com',
      'soporte@bustrack.lat',
      'a.b-c@sub.dominio.mx',
      'test99@yahoo.com.mx',
      'pasajero1@hotmail.com',
      'operador@sitmah.hidalgo.gob.mx',
    ];

    for (final email in validEmails) {
      test('Acepta correo válido: $email', () {
        expect(_isValidEmail(email), isTrue);
      });
    }

    final invalidEmails = [
      '',
      '   ',
      'sin-arroba.com',
      '@uttt.edu.mx',
      'usuario@',
      'usuario@dominio',
      'usuario@.com',
      'usuario nombre@uttt.edu.mx',
      '<script>alert(1)</script>@a.com',
      'a@b.c',
    ];

    for (final email in invalidEmails) {
      test('Rechaza correo inválido: "$email"', () {
        expect(_isValidEmail(email), isFalse);
      });
    }
  });

  group('Seguridad Anti-XSS / Anti-SQLi en Entradas de Usuario', () {
    final safeInputs = [
      'Tula de Allende',
      'Parada Universidad Tecnológica UTTT',
      'Ruta RA-07 Ida',
      'Excelente servicio, puntual y limpio.',
      'Tepeji del Río -> Tula Centro',
      'Autobús regional \$12.00 MXN',
      'Pachuca de Soto, Hgo.',
      'Horario 06:00 a 22:00',
      'Atitalaquia Parque Industrial',
      'Mixquiahuala Centro',
    ];

    for (final text in safeInputs) {
      test('Permite texto legítimo: $text', () {
        expect(_isSafeText(text), isTrue);
      });
    }

    final maliciousInputs = [
      '<script>alert(1)</script>',
      '<SCRIPT>fetch("x")</SCRIPT>',
      'javascript:alert(document.cookie)',
      '<img src=x onerror=alert(1)>',
      "'; DROP TABLE usuarios; --",
      'test <script src="evil.js">',
      'onclick onerror=steal()',
      'DROP TABLE rutas',
    ];

    for (final payload in maliciousInputs) {
      test('Bloquea payload malicioso: $payload', () {
        expect(_isSafeText(payload), isFalse);
      });
    }
  });

  group('Validación de Límites Geográficos (Hidalgo / CDMX / Fronteras)', () {
    final validCoords = [
      (20.0525, -99.3422),
      (20.0680, -99.3540),
      (19.4326, -99.1332),
      (20.1011, -98.7591),
      (19.9082, -99.3418),
      (0.0, 0.0),
      (90.0, 180.0),
      (-90.0, -180.0),
    ];

    for (final c in validCoords) {
      test('Coordenada válida (${c.$1}, ${c.$2})', () {
        expect(_isValidLat(c.$1), isTrue);
        expect(_isValidLon(c.$2), isTrue);
      });
    }

    final invalidCoords = [
      (90.0001, -99.34),
      (-90.0001, -99.34),
      (20.05, 180.0001),
      (20.05, -180.0001),
      (999.0, 999.0),
      (-999.0, -999.0),
    ];

    for (final c in invalidCoords) {
      test('Coordenada fuera de rango (${c.$1}, ${c.$2})', () {
        expect(_isValidLat(c.$1) && _isValidLon(c.$2), isFalse);
      });
    }
  });
}
