// E2E de autenticación contra un entorno CONTROLADO.
//
// No crea cuentas ni borra datos. Usa una cuenta de prueba existente que el
// responsable del entorno debe provisionar fuera de producción.
//
// Uso:
//   set BUSTRACK_E2E_BASE_URL=https://mi-entorno-de-pruebas
//   set BUSTRACK_E2E_EMAIL=cuenta.prueba@example.test
//   set BUSTRACK_E2E_PASSWORD=...
//   dart run tool/auth_e2e_smoke.dart
//
// Variables opcionales:
//   BUSTRACK_E2E_ALLOW_PRODUCTION=true  (solo si la cuenta NO es ficticia)
//   BUSTRACK_E2E_RECOVERY=true          (dispara correo de recuperación)
//
// Falla con código distinto de cero si falta configuración o un contrato no
// se cumple.

import 'dart:convert';
import 'dart:io';

const _productionHost =
    'bustrack-api.wonderfulpebble-cdcb3396.northcentralus.azurecontainerapps.io';

Future<void> main() async {
  final env = Platform.environment;
  final base =
      (env['BUSTRACK_E2E_BASE_URL'] ?? '').replaceAll(RegExp(r'/$'), '');
  final email = env['BUSTRACK_E2E_EMAIL'] ?? '';
  final password = env['BUSTRACK_E2E_PASSWORD'] ?? '';

  if (base.isEmpty || email.isEmpty || password.isEmpty) {
    stderr.writeln(
      'Faltan BUSTRACK_E2E_BASE_URL, BUSTRACK_E2E_EMAIL o '
      'BUSTRACK_E2E_PASSWORD. Ver docs/auth-e2e-test-environment.md.',
    );
    exit(2);
  }

  final allowProduction = env['BUSTRACK_E2E_ALLOW_PRODUCTION'] == 'true';
  if (base.contains(_productionHost) && !allowProduction) {
    stderr.writeln(
      'Bloqueado: el host es producción. Usa un entorno de pruebas o define '
      'BUSTRACK_E2E_ALLOW_PRODUCTION=true con una cuenta real autorizada.',
    );
    exit(2);
  }

  final client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 20)
    ..idleTimeout = const Duration(seconds: 5);

  var failures = 0;
  void check(String name, bool ok, [String detail = '']) {
    if (ok) {
      stdout.writeln('  OK   $name${detail.isEmpty ? '' : ' — $detail'}');
    } else {
      failures++;
      stdout.writeln('  FAIL $name${detail.isEmpty ? '' : ' — $detail'}');
    }
  }

  Future<(int, String)> request(
    String method,
    String path, {
    Object? body,
    String? token,
  }) async {
    final req = await client.openUrl(method, Uri.parse('$base$path'));
    req.headers.set(HttpHeaders.acceptHeader, 'application/json');
    if (token != null) {
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    }
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    final res = await req.close().timeout(const Duration(seconds: 60));
    return (res.statusCode, await utf8.decoder.bind(res).join());
  }

  stdout.writeln('Auth E2E contra $base');

  final (loginStatus, loginBody) = await request(
    'POST',
    '/api/v1/auth/login',
    body: {
      'correo': email,
      'password': password,
      'dispositivoInfo': 'BusTrack E2E',
    },
  );
  check('login', loginStatus == 200, 'HTTP $loginStatus');
  if (loginStatus != 200) {
    stdout.writeln(loginBody);
    exit(1);
  }

  final loginJson = jsonDecode(loginBody) as Map<String, dynamic>;
  var accessToken = loginJson['accessToken']?.toString() ?? '';
  var refreshToken = loginJson['refreshToken']?.toString() ?? '';
  check('login devuelve accessToken', accessToken.isNotEmpty);
  check('login devuelve refreshToken', refreshToken.isNotEmpty);

  final (meStatus, meBody) =
      await request('GET', '/api/v1/usuarios/me', token: accessToken);
  check('perfil autenticado', meStatus == 200, 'HTTP $meStatus');
  if (meStatus == 200) {
    final me = jsonDecode(meBody) as Map<String, dynamic>;
    check('perfil devuelve correo de la cuenta',
        (me['correo']?.toString() ?? '').toLowerCase() == email.toLowerCase());
  }

  final (refreshStatus, refreshBody) = await request(
    'POST',
    '/api/v1/auth/refresh',
    body: {'refreshToken': refreshToken},
  );
  check('refresh de sesión', refreshStatus == 200, 'HTTP $refreshStatus');
  if (refreshStatus == 200) {
    final refreshed = jsonDecode(refreshBody) as Map<String, dynamic>;
    accessToken = refreshed['accessToken']?.toString() ?? accessToken;
    refreshToken = refreshed['refreshToken']?.toString() ?? refreshToken;
  }

  final (logoutStatus, _) = await request(
    'POST',
    '/api/v1/auth/logout',
    body: {
      'refreshToken': refreshToken,
      'cerrarTodosLosDispositivos': false,
    },
  );
  check('logout', logoutStatus == 200 || logoutStatus == 204,
      'HTTP $logoutStatus');

  final (afterLogoutStatus, _) = await request(
    'GET',
    '/api/v1/usuarios/me',
    token: accessToken,
  );
  check('token rechazado tras logout', afterLogoutStatus == 401,
      'HTTP $afterLogoutStatus');

  if (env['BUSTRACK_E2E_RECOVERY'] == 'true') {
    final (recoveryStatus, _) = await request(
      'POST',
      '/api/v1/auth/recuperar-password',
      body: {'correo': email},
    );
    check('solicitud de recuperación aceptada',
        recoveryStatus == 200 || recoveryStatus == 202, 'HTTP $recoveryStatus');
    stdout.writeln(
      '  INFO Revisa el buzón controlado del entorno para validar el token de '
      'recuperación; no se automatiza el cambio de contraseña.',
    );
  }

  stdout.writeln(
      failures == 0 ? 'AUTH E2E OK' : 'AUTH E2E CON $failures FALLO(S)');
  exit(failures == 0 ? 0 : 1);
}
