import 'package:flutter_test/flutter_test.dart';

bool _isStrongPassword(String input) =>
    input.length >= 8 &&
    RegExp(r'[A-Z]').hasMatch(input) &&
    RegExp(r'[a-z]').hasMatch(input) &&
    RegExp(r'\d').hasMatch(input);

bool _isValidRouteCode(String code) =>
    RegExp(r'^[A-Za-z0-9_-]{1,24}$').hasMatch(code.trim());

String _classifyAcceleration(double accelZ) {
  if (accelZ < 8.5 || accelZ > 11.2) return 'MOVIMIENTO_BRUSCO';
  return 'ESTABLE';
}

void main() {
  group('Matriz de Validación de Contraseñas', () {
    final strong = [
      'AdminBusTrack#2026',
      'Pass1234',
      'Uttt2026!',
      'MovilidadHidalgo1',
      'BusTrack99',
      'Segura_2026',
      'ClaveFuerte8',
      'HidalgoTula2026',
      'Tester01!',
      'AlumnoUTTT22',
      'RouteCheck1',
      'Abcd1234',
      'Qwerty987',
      'Zxcvbn12',
      'Mnbvcx99',
    ];
    for (final pwd in strong) {
      test('Acepta contraseña fuerte ($pwd)', () {
        expect(_isStrongPassword(pwd), isTrue);
      });
    }

    final weak = [
      '',
      '123',
      '12345678',
      'abcdefgh',
      'ABCDEFGH',
      'Abcdefg',
      'Abcdef1',
      'solo_minusculas1',
      'SOLO_MAYUSCULAS1',
      'SoloLetrasSinNum',
      'abc123',
      'A1b2c3',
      'short1A',
      'password',
      'admin123',
    ];
    for (final pwd in weak) {
      test('Rechaza contraseña débil ("$pwd")', () {
        expect(_isStrongPassword(pwd), isFalse);
      });
    }
  });

  group('Matriz de Códigos de Ruta y Telemetría Inercial', () {
    final validCodes = [
      '1',
      'RA-07',
      'L01a02-1',
      'TULA_UTTT',
      'MB-L1',
      'TUZOBUS-01',
      'SUB-01',
      'CBB-02',
      'TREN-LIGERO',
      'AVM-04',
    ];
    for (final code in validCodes) {
      test('Código de ruta válido: $code', () {
        expect(_isValidRouteCode(code), isTrue);
      });
    }

    final invalidCodes = [
      '',
      '   ',
      'ruta con espacios',
      'CODIGO_DEMASIADO_LARGO_PARA_EL_CONTRATO_2026',
      'ruta/invalida',
      'ruta?xss=1',
    ];
    for (final code in invalidCodes) {
      test('Código de ruta inválido: "$code"', () {
        expect(_isValidRouteCode(code), isFalse);
      });
    }

    final stableZ = [9.5, 9.75, 9.81, 9.9, 10.1, 10.5, 8.6, 11.0];
    for (final z in stableZ) {
      test('Aceleración Z=$z clasifica como ESTABLE', () {
        expect(_classifyAcceleration(z), 'ESTABLE');
      });
    }

    final roughZ = [6.0, 7.5, 8.4, 11.3, 12.5, 14.0, 0.0];
    for (final z in roughZ) {
      test('Aceleración Z=$z clasifica como MOVIMIENTO_BRUSCO', () {
        expect(_classifyAcceleration(z), 'MOVIMIENTO_BRUSCO');
      });
    }
  });
}
