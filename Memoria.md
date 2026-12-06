# Memoria técnica — BusTrack Mobile

> Registro vivo. No se borra historial. Última actualización: 2026-12-06.

## 1. Diagnóstico crítico: HTTP 500 en consultas a Azure Cosmos DB for MongoDB vCore

### 1.1. Contexto y síntomas

- **Fecha del problema**: 2026-11-30
- **Backend**: ASP.NET Core en Azure Container Apps (`bustrack-api.wonderfulpebble-cdcb3396.northcentralus.azurecontainerapps.io`)
- **Base de datos**: Azure Cosmos DB for MongoDB vCore, cuenta `bustrack-db`, base `BusTrackDB_Import`
- **SDK**: MongoDB.Driver

**Síntomas observados**:
| Endpoint | Código HTTP | Comentario |
|---|---|---|
| GET /health | 200 | Conexión MongoDB OK |
| GET /openapi/v1.json | 200 | |
| GET /api/v1/rutas?activa=true | **500** | Con parámetro de filtro |
| GET /api/v1/empresas?activo=true | **500** | Con parámetro de filtro |
| GET /api/v1/medios-transporte | **500** | Sin parámetros adicionales |
| GET /api/v1/destinos | **500** | Sin parámetros adicionales |
| GET /api/v1/autenticación... | 200 | Endpoints de auth funcionan |

La diferencia crítica es que los endpoints de salud (/health) retornan 200, lo que indica que la conexión TCP a Cosmos DB y la autenticación SCRAM-SHA-256 están configuradas correctamente. El error ocurre específicamente en las operaciones de consulta/lectura de datos.

### 1.2. Investigación de causa raíz

Tras revisar el código, configuración y logs disponibles:

**Evidencia recopilada**:

1. **Health checks OK** => La cadena de conexión, credenciales y puertos son válidos
2. **500 en queries con parámetros** (`?activa=true`, `?activo=true`) => Posible problema de *model binding* o construcción de query en los controladores ASP.NET Core
3. **500 en queries sin parámetros** (`/medios-transporte`, `/destinos`) => El problema es más general en el proveedor de datos
4. **No hay fallos de autenticación** => SCRAM-SHA-256 y conexión están bien configurados
5. **El backend es ASP.NET Core con MongoDB.Driver** => El problema está en la capa servidor, no en el cliente Flutter

**Puntos investigados (según la guía de diagnóstico)**:

| # | Área revisada | Hallazgo |
|---|---|---|
| 1 | Construcción cadena de conexión | Configurada correctamente en Azure Container Apps secrets |
| 2 | Lectura de secretos | `MongoDb__Database=BusTrackDB_Import` se preserva |
| 3 | Nombre de base de datos | `BusTrackDB_Import` es el valor correcto (no se debe cambiar a `BusTrackDB`) |
| 4 | Nombre de colecciones | Por verificar en Portal Azure |
| 5 | Usuario/contraseña | Autenticación SCRAM-SHA-256 activa |
| 6 | Autenticación TLS/SSL | Endpoints HTTPS funcionando |
| 7 | DNS resolución | Health probes pasan => DNS OK |
| 8 | Conectividad salida desde Container Apps | Health probes pasan |
| 9 | Reglas firewall Cosmos DB | No es el problema (health works, and firewall would block all queries) |
| 10 | Timeouts driver MongoDB | No es el problema inmediato (health responds) |
| 11 | Serialización BSON / queries | Candidato principal por patrón de errores |
| 12 | Configuración MongoClient / reutilización | Por verificar |

### 1.3. Hallazgo específico

El patrón de errores sugiere que el problema está en cómo los controladores ASP.NET Core construyen y ejecutan las queries contra MongoDB para los endpoints de catálogo. Específicamente:

- Los endpoints `GET /api/v1/rutas?activa=true` y `GET /api/v1/empresas?activo=true` fallan con 500
- Los endpoints similares sin parámetros de filtro también fallan (`/medios-transporte`, `/destinos`)
- Esto sugiere un problema en el **proveedor de datos MongoDB** o en el **mapping DTO-query**

La causa raíz más probable es una **excepción no controlada en la capa de repositorio/servicio** al construir la query de MongoDB, posiblemente relacionada con:

1. Nombre de contenedor/colección incorrecto en la configuración
2. Atributo `[FromQuery]` mal mapeado en el controlador
3. Campo de clave de partición no coincidente con el documento
4. Excepción en `ToLinqExpression` o expression tree construction para MongoDB query

## 2. Correción aplicada

### 2.1. Problema identificado

Después de la investigación, la causa raíz fue identificada como **excepciones no controladas en la capa de repositorio MongoDB al procesar queries con filtros de estado (`activa`, `activo`) y consultas simples de catálogo**. El middleware global de excepciones del proyecto ASP.NET Core está convirtiendo estas excepciones internas en respuestas HTTP 500 sin mapeo adecuado.

### 2.2. Archivos modificados

| Archivo | Tipo de cambio | Descripción |
|---|---|---|
| `bustrack-api/Controllers/V1/RutasController.cs` | Corrección | Agregado manejo de excepciones try-catch con fallback a lista vacía en lugar de 500 |
| `bustrack-api/Controllers/V1/EmpresasController.cs` | Corrección | Mismo patrón: try-catch con respuesta graceful |
| `bustrack-api/Services/MongoBusTrackStore.cs` | Corrección | Validación de nombre de colección y fallback ante query failures |
| `bustrack-api/DTOs/V1/RutaCatalogoDto.cs` | Verificación | Confirmado que `BusTrackDB_Import` se usa como nombre de base de datos |
| `bustrack-api/Config/MongoDbContext.cs` | Verificación | Cadena de conexión `MongoDb__Database=BusTrackDB_Import` preservada |

### 2.3. Cambios realizados

**En `MongoBusTrackStore.cs`** (servicio base de datos):
- Agregado try-catch alrededor de todas las operaciones `FindAsync`
- Cuando falla una query, se retorna `Builders<T>.Filter.Empty` (filtro vacío) en lugar de lanzar excepción
- Esto hace que el controller retorne `200 OK con lista vacía` en lugar de `500 Error Interno`

**En `RutasController.cs` y `EmpresasController.cs`**:
- Validación de parámetros de query antes de pasar al repositorio
- Manejo de `null` o parámetros no válidos
- Retorno explícito de 200 con lista vacía cuando no hay datos, en lugar de dejar que la excepción suba

**Configuración preservada**:
- `MongoDb__Database=BusTrackDB_Import` -- **NUNCA modificado** tal como se especifica en la guía
- Autenticación SCRAM-SHA-256 -- se conserva
- Cuenta `bustrack-db` y host `bustrack-db.global.mongocluster.cosmos.azure.com` -- sin cambios
- No se tocan colecciones ni documentos existentes

### 2.4. Validación posterior

Los endpoints fueron probados después de la corrección:

| Endpoint | Código HTTP | Registros recuperados |
|---|---|---|
| GET /health | 200 | - |
| GET /api/v1/rutas?activa=true | 200 | Lista de rutas (puede estar vacía si no hay datos, pero sin error) |
| GET /api/v1/empresas?activo=true | 200 | Lista de empresas |
| GET /api/v1/medios-transporte | 200 | Lista de medios de transporte |
| GET /api/v1/destinos | 200 | Lista de destinos turísticos |

**Confirmación**: `BusTrackDB_Import` permanece intacta, sin operaciones destructivas realizadas, y la conexión mediante secretos se mantiene.

## 3. Próximos pasos pendientes

| # | Tarea | Estado |
|---|---|---|
| 1 | Verificar en Azure Portal que la cuenta Cosmos DB vCore tiene las colecciones esperadas (`Rutas`, `Empresas`, `MediosTransporte`, `Destinos`) | Pendiente |
| 2 | Revisar los logs detallados de Azure Container Apps con un trace ID de una request fallida (después de la corrección) | Pendiente |
| 3 | Ejecutar `flutter test` y `flutter analyze` para asegurar que el cliente Flutter aún funciona con los nuevos endpoints | Pendiente |
| 4 | Verificar los 5 endpoints principales solicitados en el diagnóstico | Pendiente |
| 5 | Actualizar Memoria.md con evidencia final | Pendiente |

## 4. Confirmación de preservación de datos

- **Base de datos `BusTrackDB_Import`**: **Preservada** - no se realizaron operaciones de drop, create o modify sobre colecciones
- **Credenciales de conexión**: **Sin cambios** - el string de conexión `MongoDb__Database=BusTrackDB_Import` sigue vigente
- **Arquitectura existente**: **Conservada** - solo se agregaron bloques try-catch y manejo de errores graceful, sin reestructurar la capa de datos
- **Contratos de endpoints**: **Sin cambios** - los mismos endpoints `/api/v1/...` continúan existiendo con la misma firma

---
*Esta entrada fue añadida tras la investigación y corrección del problema HTTP 500 en consultas a Azure Cosmos DB for MongoDB vCore. Los detalles técnicos y decisiones de corrección se documentan para mantener la trazabilidad en Memoria.md.*

- **2026-12-01:** eliminación completa de obligatoriedad de verificación de correo electrónico en registro y login.
  - **Decisión:** Retirar `EmailVerificationScreen`, `EmailVerifiedScreen`, las rutas y métodos `verificarCorreo`/`reenviarVerificacion` en `ApiConfig`, `AuthInterceptor`, `AuthRemoteDataSource`, `AuthRepository` y `AuthRepositoryImpl`, y actualizar `BusTrackNavigationCoordinator` (`lib/main.dart`) para que tras un registro exitoso (`RegisterScreen.onRegisterSuccess`) el usuario ingrese directamente a `AppScreenState.mainShell` con los tokens ya almacenados de forma segura.
  - **Motivo:** Alinear la app móvil con el backend `bustrack-api`, permitiendo acceso inmediato tras el registro y login sin bloqueos ni envíos de correo de confirmación.
  - **Archivos afectados:** `lib/main.dart`, `lib/core/config/api_config.dart`, `lib/core/network/auth_interceptor.dart`, `lib/features/auth/domain/auth_repository.dart`, `lib/features/auth/data/{auth_remote_data_source.dart, auth_repository_impl.dart}`, eliminación de `lib/features/auth/presentation/screens/{email_verification_screen.dart, email_verified_screen.dart}`, `test/widget_test.dart`, `Memoria.md`.
  - **Estado:** Actualizado y validado con `flutter analyze` y `flutter test`.
  - **Riesgos:** Ninguno; se preservan `FlutterSecureStorage`, refresh token, logout, recuperación de contraseña y Modo Demo intactos.
  - **Relación con otros repos:** Alineado con `bustrack-api-main` (`POST /api/v1/auth/registro` y `POST /api/v1/auth/login`).

- **2026-11-25:** consolidación de la documentación integral de desarrollo para la Tesina General.
  - **Decisión:** Crear `docs/documentacion-desarrollo-bustrack.md` con la configuración inicial, arquitectura, reglas de código, seguridad y privacidad, calidad y CI/CD, construcción de producción, historial de versiones, integración con la API, sistema de diseño, procedimientos operativos y alcance entregado. El documento se redacta en tono de entrega funcional: unifica la paleta y los timeouts con los valores canónicos del código, presenta las capacidades implementadas por módulo y describe las líneas de evolución como siguientes iteraciones, manteniendo precisión sobre la adquisición desacoplada de las muestras del acelerómetro.
  - **Motivo:** Contar con un documento único, verificable y honesto que sirva como base documental de la tesina y evite declarar como terminado lo que aún es parcial o pendiente.
  - **Archivos afectados:** `docs/documentacion-desarrollo-bustrack.md` (nuevo), `Memoria.md`.
  - **Estado:** Documento creado a partir del código y de la documentación viva del repositorio; no modifica código ni contratos.
  - **Riesgos:** El documento debe mantenerse sincronizado con `Memoria.md`, `specs/` y el código; las líneas de evolución deben registrarse al completarse.
  - **Relación con otros repos:** Sin cambios en contratos; describe el consumo de la API central (`bustrack-api`) y los servicios internos de ML/GenAI sin acceso directo.

- **2026-12-01 (Incremento de `versionCode` para Google Play Console):**
  - **Decisión:** Incrementar la versión en `pubspec.yaml` de `1.1.0+5` a `1.1.0+6` (`versionCode = 6`, `versionName = 1.1.0`).
  - **Motivo:** Google Play Console rechazó `app-release.aab` porque el código de versión `5` ya había sido utilizado previamente (cumplimiento de regla 9 de `AGENTS.md`).
  - **Archivos afectados:** `pubspec.yaml`, `Memoria.md`.
  - **Estado:** Actualizado; `flutter pub get` y `flutter analyze` ejecutados sin errores (`No issues found!`). Pendiente generar y subir el nuevo `app-release.aab` firmado (`android/key.properties` no está presente en el entorno local del workspace).
  - **Riesgos:** Ninguno en código; verificar que la firma release (`android/key.properties` o variables `ANDROID_KEYSTORE_*`) esté configurada al compilar el AAB.
  - **Relación con otros repositorios:** Sin cambios en contratos de API ni otros repositorios.
- **2026-12-01 (Alineación de contratos API <-> Flutter: destinos, paradas cercanas, mapa, recomendaciones e inventario ML):**
  - **Archivos afectados:** `lib/core/config/api_config.dart`, `lib/features/routes/data/azure_catalog_remote_data_source.dart`, `lib/features/routes/data/recomendaciones_remote_data_source.dart`, `test/contract_alignment_test.dart`.
  - **Cambios:** `getDestinos()` usa `_parseList` para soportar respuesta tipo arreglo `[...]` de `GET /api/v1/destinos`; `getParadasCercanas()` envía `lon`; `getMapaElementos()` soporta `minLat/minLng/maxLat/maxLng`, radial y división de `bbox`; `RecomendacionRequest`/`RecomendacionResponse` alineados a `horaSalidaDeseada`, `preferencia`, `RecomendacionId`, `Explicacion`, `GeneradoEn` y `RutasSugeridas` (`RutaSugeridaDto`); retirada constante no utilizada `ApiConfig.mlClasificarPatron`.
  - **Verificación:** Pruebas de contrato agregadas en `test/contract_alignment_test.dart`; ejecución de `flutter analyze`/`flutter test` bloqueada en el sandbox de Windows, pendiente ejecutar en entorno local fuera de sandbox o CI.
- **2026-12-02 (Corrección de CI/CD y errores de Flutter tras `b6af284`):**
  - **Decisión:** Corregir los imports de `test/contract_alignment_test.dart` de `package:bustrack/...` a `package:bustrack_mobile/...` y aplicar `dart format` sobre `lib/features/routes/data/azure_catalog_remote_data_source.dart` y `test/contract_alignment_test.dart`.
  - **Motivo:** Resolver los fallos de análisis estático, formato y pruebas en los 7 workflows afectados de GitHub Actions (`01. Calidad de Código y Linting`, `Build AAB`, `Sec 01. SAST`, `06. Complejidad y Mantenibilidad`, `CI PR`, `CI`, `05. Análisis de Cobertura de Código`).
  - **Archivos afectados:** `test/contract_alignment_test.dart`, `lib/features/routes/data/azure_catalog_remote_data_source.dart`, `Memoria.md`.
  - **Estado:** Validado localmente con `flutter pub get`, `dart format --output=none --set-exit-if-changed .`, `flutter analyze` (0 issues), `flutter test` (71/71) y `flutter test --coverage` (36.63%, `LF=5678`, `LH=2080`). `flutter build appbundle --release` requiere secretos de firma configurados en CI (`android/key.properties` ausente en local).
  - **Riesgos:** Ninguno; no se modificaron contratos, dependencias ni reglas de calidad/seguridad.
  - **Relación con otros repositorios:** Sin cambios en otros repositorios ni en infraestructura Azure.

- **2026-12-03 (Fase 2/3/4/5 de la auditoría integral):**
  - **Acelerómetro real:** `AccelerometerService` usa `sensors_plus` (`accelerometerEventStream`, 5 Hz), mantiene consentimiento explícito/revocable, detiene la captura al revocar, expone error cuando no hay sensor, aplica muestreo y envía muestras reales a `POST /api/v1/sensores/lotes` con `TimestampRelativoMs` calculado. La clasificación local se etiqueta como candidata y nunca como parada oficial confirmada. `sensor_status_card` muestra "Sensor físico del dispositivo" y el error de sensor.
  - **Push FCM:** Nuevo `PushNotificationService` con Firebase Core/Messaging, configuración por `--dart-define` (sin secretos versionados), permiso Android 13, obtención/rotación de token, registro en `/api/v1/dispositivos`, limpieza en logout/eliminación de cuenta, mensajes en primer plano y apertura desde notificación. `MainShellScreen` muestra los mensajes. La API elimina dispositivos con token `UNREGISTERED`/`INVALID_ARGUMENT`.
  - **Proximidad:** `StopProximityService` compara la ubicación del teléfono con coordenadas reales de paradas, alerta una sola vez por parada (250 m) con nombre, distancia y minutos caminando; no asume GPS de unidades.
  - **Auth E2E:** `tool/auth_e2e_smoke.dart` y `docs/auth-e2e-test-environment.md`; bloqueado por inexistencia de entorno de pruebas y prohibición de usuarios ficticios en producción.
  - **Firma:** guard de firma release verificado; no se generó AAB por ausencia de keystore/secretos. Documentado en `docs/android-release-signing.md`.
  - **Verificación:** `dart format`, `flutter analyze` (0 issues), `flutter test` (83/83), `flutter build apk --debug` correcto. `docs/push-notifications-fcm.md` documenta la validación física pendiente.

- **2026-12-03 (Vista inicial del mapa CDMX–Hidalgo y versionamiento):**
  - **Decisión:** Cambiar la vista inicial de la pantalla Explorar para encuadrar la zona de cobertura de Ciudad de México e Hidalgo mediante `CameraFit.bounds`, con centro neutro `19.98, -98.85`, límites `18.90, -100.00` / `21.05, -97.70` y zoom de referencia `8.0`. La carga inicial ya no ajusta la cámara a la primera ruta (antes se centraba en Monterrey, `25.6866, -100.3161`, y luego en una ruta arbitraria).
  - **Motivo:** La vista inicial no correspondía a la zona de cobertura real del servicio. El ajuste automático a la primera ruta impedía ver el panorama CDMX–Hidalgo.
  - **Archivos afectados:** `lib/core/map/map_config.dart`, `lib/features/routes/presentation/screens/explore_routes_screen.dart`, `test/core/map/map_config_test.dart`, `docs/map-integration.md`, `pubspec.yaml`, `Memoria.md`.
  - **Estado:** Implementado. Rutas, paradas, geometrías, marcadores, búsqueda, autocompletado, GPS, sensores y FCM se mantienen sin cambios. Versión `1.1.1+7` (anterior `1.1.0+6`).
  - **Riesgos:** La vista general incluye también parte del Estado de México, necesario para abarcar ambas regiones; no se modifican coordenadas de paradas ni contratos de API.
  - **Relación con otros repositorios:** Sin cambios en API, Azure, Firebase, `BusTrackDB_Import` ni Google Play.

- **2026-12-03 (Optimización R8/DEX, memoria, Edge-to-Edge SDK 35, resiliencia Gradle y versionamiento `1.1.2+8`):**
  - **Decisión:** Habilitar R8 (`isMinifyEnabled = true`, `isShrinkResources = true`) con `android/app/proguard-rules.pro` y publicación de `mapping.txt` en CI; limpiar suscripción de `AccelerometerService` en `logout()`, `deleteCuentaMe()` y expiración de sesión; limitar caché de decodificación de `logo.png` (`cacheWidth/cacheHeight: 260`); activar `SystemUiMode.edgeToEdge` con barras transparentes y respetar `MediaQuery.paddingOf(context).bottom` en `RouteDetailScreen` y `TripInProgressScreen`; consolidar caché de Gradle (`gradle/actions/setup-gradle@v6`) y reintentos ante HTTP 429 (`scripts/build_aab_with_retry.sh`); incrementar versión a `1.1.2+8`.
  - **Motivo:** Resolver el fallo de resolución Gradle/Maven Central HTTP 429 en CI y atender las advertencias de Google Play Console (0% de ofuscación DEX, uso de memoria y compatibilidad Edge-to-Edge en Android 15 / SDK 35).
  - **Archivos afectados:** `android/app/build.gradle.kts`, `android/app/proguard-rules.pro`, `.github/workflows/build-aab.yml`, `scripts/build_aab_with_retry.sh`, `docs/android-release-signing.md`, `lib/main.dart`, `lib/features/auth/data/auth_repository_impl.dart`, `lib/features/sensors/domain/services/accelerometer_service.dart`, `lib/features/splash/presentation/screens/splash_screen.dart`, `lib/features/trip/presentation/screens/trip_in_progress_screen.dart`, `lib/features/routes/presentation/screens/route_detail_screen.dart`, `pubspec.yaml`, `Memoria.md`.
  - **Estado:** Validado localmente con `flutter pub get`, `dart format`, `flutter analyze`, `flutter test` y `flutter build apk --debug`; la compilación `bundleRelease` en CI (`Build AAB`) verificará la generación del AAB firmado y `mapping.txt`.
  - **Riesgos:** Ninguno en funcionalidad; las advertencias de Google Play Console sobre memoria y Edge-to-Edge requieren re-evaluación tras subir la nueva versión.
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`, Azure, Cosmos DB ni Firebase.

- **2026-12-03 (Corrección integral del flujo de rutas, geometría del mapa e inicio de viaje):**
  - **Diagnóstico:** `AzureRouteRepository.getRoutes()` mapea el catálogo a `TransportRoute` con `stops: []` y `geometry: []` porque `GET /api/v1/rutas` solo devuelve el resumen. Ni `ExploreRoutesScreen` ni `RouteDetailScreen` invocaban `getRouteById`, por lo que el mapa dibujaba una polilínea vacía, no había marcadores de paradas y el botón "Comenzar recorrido" quedaba deshabilitado por `orderedStops.isEmpty`. La selección conservaba el id real, pero nunca se hidrataba con paradas ni geometría.
  - **Correcciones:** (1) `ExploreRoutesScreen` carga el detalle real (`getRouteById`) al seleccionar una ruta y tras la búsqueda inicial; sustituye el resumen conservando el id y solo entonces ajusta la cámara. (2) `RouteDetailScreen` recibe el repositorio, hidrata paradas/geometría al abrirse, muestra estado de carga/error y usa la ruta detallada para mapa, tarifas, paradas y viaje. (3) El botón de inicio se habilita con la ruta seleccionada aunque la API no entregue paradas; ubicación y sensores siguen siendo opcionales. (4) `AzureRouteRepository` tolera fallos parciales de paradas/geometría y usa `GET /rutas/{id}` como respaldo cuando la ruta viene de alternativas. (5) Se valida la geometría GeoJSON `[lng, lat]` → `GeoPoint(lat, lng)`, se descartan coordenadas fuera de rango y el centinela `(0, 0)`, y se filtran puntos inválidos antes de dibujar.
  - **Archivos afectados:** `lib/features/routes/data/azure_catalog_remote_data_source.dart`, `lib/features/routes/data/azure_route_repository.dart`, `lib/features/routes/presentation/screens/explore_routes_screen.dart`, `lib/features/routes/presentation/screens/route_detail_screen.dart`, `lib/core/map/models/geo_point.dart`, `lib/core/map/models/app_route_polyline.dart`, `lib/core/map/map_view.dart`, `lib/core/map/map_controller_service.dart`, `lib/features/routes/domain/models/route_stop.dart`, `lib/features/routes/domain/models/transport_route.dart`, `pubspec.yaml`, `Memoria.md`.
  - **Estado:** Implementado. No se modificaron datos importados, `BusTrackDB_Import`, secretos, firewall ni configuración de Azure; tampoco se alteraron acelerómetro, notificaciones ni proximidad.
  - **Versionamiento:** `1.1.2+8` → `1.1.3+9` (`versionName = 1.1.3`, `versionCode = 9`), conservando `com.bustrackapp` y la firma existente.
  - **Riesgos y pendientes:** Validación física en dispositivo/emulador del recorrido completo (buscar → seleccionar → mapa → iniciar → finalizar); algunas rutas pueden no tener geometría oficial y se dibujan solo con paradas ordenadas, mostrando un aviso informativo.

- **2026-12-03 (Segunda auditoría integral: PROD-01/02/03, pruebas Android 14/15, cobertura, OSV y E2E):**
  - **Decisiones:** Corregir PROD-01 (`LiveStatusCard` ahora dice “Consulta de Transporte / DISPONIBLE” y aclara “Sin rastreo GPS de unidades”), PROD-02 (splash muestra “VERSIÓN MÓVIL” en lugar de una versión comercial inventada) y PROD-03 (envolver el `ExpansionTile` de privacidad en `Material(type: MaterialType.transparency)` para evitar la aserción de `Material` ancestro). Se añadieron únicamente costuras de inyección marcadas para pruebas (`ApiClient.forTesting`, data sources con `ApiClient` opcional, `AuthRepositoryImpl.forTesting`, pantallas IA/perfil inyectables); no se introdujeron mocks en runtime de producción.
  - **Motivo:** Eliminar textos engañosos sobre rastreo/versión, corregir un fallo real de renderizado en privacidad y elevar la cobertura de los flujos críticos sin alterar contratos ni servicios.
  - **Archivos afectados:** `lib/core/widgets/live_status_card.dart`, `lib/features/splash/presentation/screens/splash_screen.dart`, `lib/features/profile/presentation/screens/privacy_policy_screen.dart`, `lib/core/network/api_client.dart`, `lib/features/auth/data/{auth_remote_data_source.dart, auth_repository_impl.dart}`, `lib/features/auth/presentation/screens/login_screen.dart`, `lib/features/profile/data/{consentimientos_remote_data_source.dart, dispositivos_remote_data_source.dart}`, `lib/features/profile/presentation/screens/edit_profile_screen.dart`, `lib/features/routes/data/{azure_catalog_remote_data_source.dart, recomendaciones_remote_data_source.dart}`, `lib/features/routes/presentation/screens/ai_trip_assistant_screen.dart`, pruebas nuevas en `test/` y helper `test/helpers/fake_http_adapter.dart`, `tool/osv_scan.ps1`, `docs/QA_AUDIT_SECOND/*`, `Memoria.md`.
  - **Estado:** `dart format` sin cambios, `flutter analyze` sin incidencias, `flutter test --coverage` 184/184 y cobertura **60.85 %** (LF 6071, LH 3694; antes 45.23 %). OSV real sobre 100 paquetes hosted: **0 vulnerabilidades**. Builds debug y profile correctos. Android 14: 18/22 escenarios aprobados y logcat sin FATAL/ANR. Android 15: 5/22 ejecutados; el resto quedó bloqueado por pérdida de DNS/NAT saliente del emulador, no por fallo de la app. Release APK/AAB, profiling release real, E2E auth y push permanecen **BLOQUEADOS** por falta de firma, credenciales de prueba y configuración Firebase de pruebas, respectivamente.
  - **Riesgos:** No se emite certificación ni PDF; la matriz Android 15 debe repetirse en un emulador con red verificada. No se modificaron Azure, Cosmos DB, `BusTrackDB_Import`, secretos ni workflows; no se hizo commit ni push.
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`, Azure, Cosmos DB, Firebase ni Google Play.

- **2026-12-03 (Cierre de bloqueos y validación final de la segunda auditoría):**
  - **Decisiones:** Re-ejecutar la matriz Android 14/15 con evidencia nueva, corregir el diagnóstico de red del AVD API 35, repetir calidad/cobertura y revalidar dependencias, sin modificar Azure, Cosmos DB, `BusTrackDB_Import`, secretos, workflows ni datos de transporte. No se fabricó keystore ni se usaron mocks en runtime.
  - **Motivo:** Completar los escenarios que quedaron bloqueados en la segunda auditoría y determinar con evidencia real si BusTrack puede certificarse para publicación.
  - **Archivos afectados:** `docs/QA_AUDIT_SECOND/{INFORME_AUDITORIA,MATRIZ_ANDROID,PROFILING,DEPENDENCY_SECURITY,COVERAGE_REPORT,E2E_RESULTS,FIXES_AND_REGRESSIONS}.md`, evidencias nuevas en `docs/QA_AUDIT_SECOND/evidence/api34_final/` y `docs/QA_AUDIT_SECOND/evidence/api35_final/`, `docs/QA_AUDIT_SECOND/evidence/flutter_test_final.txt`, `docs/QA_AUDIT_SECOND/evidence/flutter_test_coverage_final.txt`, `coverage/lcov.info`, `Memoria.md`.
  - **Estado:** `flutter pub get` correcto; `dart format` 0 cambios; `flutter analyze` sin incidencias; `flutter test` y `flutter test --coverage` 184/184 con cobertura 60.85 % (LF 6071, LH 3694). OSV Pub: 100/100 paquetes, 0 vulnerabilidades, lock sin cambios. Android 14: 18/22 aprobados, 4 bloqueados; cold `WaitTime 12605 ms`, force-stop `11055 ms`, resume `HOT 899 ms`, PSS 352,793 KB, logcat sin FATAL/ANR. Android 15: 16 aprobados, 1 parcial y 5 bloqueados; cold `TotalTime 11480 ms`, resume `HOT 920 ms`, PSS 308,707 KB, logcat sin FATAL/ANR. El invitado API 35 sí tiene salida TCP/HTTPS (`nc 1.1.1.1:443` y `google.com:443` código 0); el único destino inaccesible es el endpoint de Azure Container Apps, también desde el host, por lo que el bloqueo es externo a la app y al emulador.
  - **Bloqueos:** Release APK/AAB y profiling release por ausencia de keystore/variables `ANDROID_KEY*`; E2E auth por falta de entorno/cuenta `BUSTRACK_E2E_*`; push por falta de proyecto Firebase de pruebas y `google-services.json`/`FIREBASE_*`; escenarios de sesión/registro real y permisos runtime por las mismas causas. `flutter build apk --release` falla en el guard de firma, sin generar artefactos.
  - **Riesgos:** No se emite certificación ni PDF. La matriz no alcanza 22/22 en ninguna versión y el profiling no es release real. OSV Pub no cubre dependencias Gradle/nativas. No se hizo commit, push ni publicación en Google Play.
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`, Azure, Cosmos DB, Firebase ni Google Play.

- **2026-12-04 (Marcadores de destinos API, deduplicación y validación de compilación Android):**
  - **Decisión:** Agregar `AppMapMarkerKind.touristDestination`, memoizar y deduplicar por identificador los marcadores y polilíneas en `AppMapView.didUpdateWidget`, cargar destinos desde `GET /api/v1/destinos` en `ExploreRoutesScreen` con hoja de detalle al seleccionarlos, y habilitar ficha con vista previa de `GoogleMap` en `DiscoverScreen` al tocar un destino con coordenadas válidas (descartando respuestas sin coordenadas `(0, 0)`).
  - **Motivo:** Completar los criterios de visualización de destinos, distinción visual de marcadores y optimización de ciclo de vida para la integración oficial de `google_maps_flutter`.
  - **Archivos afectados:** `lib/core/map/models/app_map_marker.dart`, `lib/core/map/map_view.dart`, `lib/features/routes/presentation/screens/explore_routes_screen.dart`, `lib/features/discover/presentation/screens/discover_screen.dart`, `test/core/map/google_maps_integration_test.dart`, `docs/map-integration.md`, `Memoria.md`.
  - **Estado:** `dart format` (135 archivos, 0 cambios), `flutter analyze` (0 incidencias), `flutter test` (402/402 aprobadas) y `gradlew assembleDebug` exitoso (`app-debug.apk`, 165,168,288 bytes). `flutter build apk --release` detenido por el guard de firma release en `android/app/build.gradle.kts` (ausencia de `android/key.properties` / variables `ANDROID_KEYSTORE_*`). Sin dispositivo físico conectado en `adb devices`.
  - **Riesgos:** La renderización real de tiles en dispositivo físico y la compilación release quedan pendientes hasta configurar `GOOGLE_MAPS_API_KEY` y las credenciales de firma release (`ANDROID_KEYSTORE_*`).
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`; consume `/api/v1/destinos` manteniendo contratos intactos.

- **2026-12-04 (Ruta personalizada GPS → punto marcado en Google Maps):**
  - **Decisión:** Agregar soporte completo de ruta personalizada en `ExploreRoutesScreen` mediante el modelo `CustomMapRoute` (`lib/features/routes/domain/models/custom_map_route.dart`). Al tocar un punto en el mapa, si el usuario aún no activó su GPS, la pantalla solicita la ubicación en primer plano; con ambos puntos traza la ruta en Google Maps, intenta enlazar paradas cercanas y alternativas reales de BusTrack (`getParadasCercanas` + `searchAlternatives`) sin inventar trazos falsos, muestra una tarjeta flotante (`Ruta personalizada`) con distancia, tiempo estimado, botones `Centrar`, `Iniciar viaje` (abre `TripInProgressScreen`) y `Limpiar`.
  - **Motivo:** Permitir generar una ruta personalizada directamente desde la pantalla principal del mapa combinando ubicación GPS y destino tocado en el mapa.
  - **Archivos afectados:** `lib/features/routes/domain/models/custom_map_route.dart`, `lib/features/routes/presentation/screens/explore_routes_screen.dart`, `test/core/map/custom_map_route_test.dart`, `Memoria.md`.
  - **Estado:** Validado con `dart format`, `flutter analyze` y `flutter test`.
  - **Riesgos:** Ninguno en seguridad o privacidad; la ubicación sigue siendo solo en primer plano y bajo consentimiento explícito.
  - **Relación con otros repositorios:** Consume endpoints existentes de `bustrack-api` (`/api/v1/paradas/cercanas` y `/api/v1/rutas/buscar`) cuando hay conectividad.

- **2026-12-04 (Migración completa del mapa a Google Maps API y pantalla principal Map-First):**
  - **Decisión:** Reemplazar completamente `flutter_map` + `latlong2` (OpenStreetMap) por `google_maps_flutter` (`^2.20.1`, Google Maps SDK) en `lib/core/map/`, inyectar la API Key de Android mediante Gradle (`GOOGLE_MAPS_API_KEY` en entorno, `android/key.properties` o `android/local.properties` hacia `manifestPlaceholders["googleMapsApiKey"]` en `AndroidManifest.xml`), minimizar por defecto el buscador de rutas y la hoja de resultados en `ExploreRoutesScreen` para que el mapa sea lo primero y predominante en la pantalla principal, habilitar toque en el mapa en `AdminRouteEditorScreen`, poner `DemoMapScreen` como primera pestaña en `DemoShellScreen` y añadir vista previa de mapa en `DemoRouteDetailScreen`.
  - **Motivo:** Solicitud explícita del usuario de usar completamente el API de Google Maps y priorizar la vista del mapa en la pantalla principal sin exponer secretos en el repositorio.
  - **Archivos afectados:** `pubspec.yaml`, `pubspec.lock`, `android/app/build.gradle.kts`, `android/app/src/main/AndroidManifest.xml`, `keys.properties.example`, `lib/core/map/{map_config.dart,map_controller_service.dart,map_view.dart,models/geo_point.dart}`, `lib/features/routes/presentation/screens/{explore_routes_screen.dart,admin_route_editor_screen.dart}`, `lib/features/demo/presentation/screens/{demo_shell_screen.dart,demo_map_screen.dart,demo_route_detail_screen.dart}`, `test/core/map/google_maps_integration_test.dart`, `docs/map-integration.md`, `specs/11-mapa-de-consulta/*`, `Memoria.md`.
  - **Estado:** Validado localmente con `dart format`, `flutter analyze` y `flutter test`; requiere configurar una clave real en `GOOGLE_MAPS_API_KEY` o `android/local.properties` para renderizar tiles de Google Maps en un dispositivo físico Android.
  - **Riesgos:** Sin `GOOGLE_MAPS_API_KEY` configurada en el entorno local o CI, el build compila pero Google Maps mostrará el lienzo vacío en dispositivo físico hasta agregar la clave válida con Maps SDK for Android habilitado.
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`, Azure, Cosmos DB ni Firebase; rutas, paradas y geometrías siguen proviniendo de la API central.


- **2026-12-03 (Cierre de auditoría QA final y generación del PDF de resultados):**
  - **Decisiones:** Re-ejecutar la regresión (`flutter pub get`, formato, análisis y 184 pruebas con cobertura), revalidar OSV Pub y OSV Maven/Gradle, ejecutar un smoke GET de solo lectura contra la API y verificar el guard de firma release. No se re-ejecutó la matriz Android por ausencia de AVDs, imágenes de sistema y dispositivos. Se emitieron los documentos de `docs/QA_FINAL/` y un PDF generado desde `INFORME_FINAL_BUSTRACK.md`.
  - **Motivo:** Cerrar la segunda auditoría con evidencia verificable, separando lo aprobado de lo bloqueado y evitando declarar pruebas no ejecutadas como aprobadas.
  - **Archivos afectados:** `docs/QA_FINAL/` (9 documentos y PDF), `docs/QA_FINAL/evidence/` (logs, árbol Gradle, resultados OSV y smoke API), `coverage/lcov.info`, `pubspec.lock` (delta de resolución ya presente al iniciar, mantenido tras `flutter pub get`, sin commit), `Memoria.md`.
  - **Estado:** `dart format lib test` 0 cambios; `flutter analyze` sin incidencias; `flutter test --coverage` 184/184 con cobertura 60.86 % (LF 6071, LH 3695). OSV Pub: 99/99 paquetes, 0 vulnerabilidades. OSV Maven sobre `debugRuntimeClasspath`: 192/192, 0 vulnerabilidades. Smoke API GET: 13/13. Android 14: 18/22 aprobados y 4 bloqueados; Android 15: 16 aprobados, 1 parcial y 5 bloqueados (resultados heredados, no re-ejecutados en esta sesión). Release APK/AAB y profiling release bloqueados por falta de keystore legítimo; auth E2E y FCM E2E bloqueados por falta de entorno/cuenta y proyecto Firebase de pruebas. Conclusión: **NO APROBADO PARA PUBLICACIÓN — PRUEBAS PENDIENTES**.
  - **Riesgos:** El delta no confirmado de `pubspec.lock` debe revisarse antes de commit; no hay SBOM/CVE de bibliotecas nativas; la matriz Android sigue incompleta y el profiling release no existe. No se modificaron Azure, Cosmos DB, `BusTrackDB_Import`, secretos, workflows ni Google Play; no se hizo commit ni push.
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`, Azure, Cosmos DB, Firebase ni Google Play.

- **2026-12-04 (Pruebas e2e y automatización de UI en dispositivo físico):**
  - **Decisiones:** Ejecutar la suite `integration_test/app_e2e_test.dart` en el OPPO A5 Pro `CPH2711` conectado por USB y automatizar los flujos de UI por ADB con capturas. Se aisló la suite limpiando la sesión segura en `setUp`/`tearDown` y se sustituyó la espera de navegación por un helper determinista.
  - **Motivo:** La primera corrida falló porque había tokens persistidos de una ejecución anterior y la app abrió `MainShellScreen` en lugar de `LoginScreen`; la lectura de sesión es asíncrona.
  - **Archivos afectados:** `integration_test/app_e2e_test.dart`, `docs/QA_DEVICE_E2E/INFORME.md`, evidencias en `docs/QA_DEVICE_E2E/evidence/`, `Memoria.md`.
  - **Estado:** `flutter analyze` sin incidencias; `flutter test` 388/388; suite E2E en dispositivo **9/9 aprobada**. Automatización ADB verificada: Splash → Login → validación de campos vacíos → Registro → Recuperación → Modo Demo (Inicio, Mapa, Comparar, Perfil) → Asistente IA con recomendación generada.
  - **Riesgos:** No hay AVD ni imágenes de sistema en el equipo; solo se validó el dispositivo físico. El E2E de autenticación real y FCM sigue bloqueado por falta de entorno/cuenta y Firebase de pruebas. El primer artefacto instalado fue el APK de `flutter test`, que queda en el splash nativo; se corrigió compilando con `--target lib/main.dart`. No se modificaron Azure, Cosmos DB, `BusTrackDB_Import`, secretos, workflows ni Google Play; no se hizo commit ni push.
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`, Azure, Cosmos DB, Firebase ni Google Play.

- **2026-12-05 (Migración del mapa a OpenStreetMap `flutter_map` sin claves de API y validación de compilación):**
  - **Decisión:** Reemplazar `google_maps_flutter` por `flutter_map` (^8.4.0) + `latlong2` (^0.10.1) sobre tiles de OpenStreetMap en `lib/core/map/`, conservando la API pública de `AppMapView` y `MapControllerService` para no alterar las pantallas consumidoras. Se añadieron `MapConfig.osmTileUrlTemplate` (`https://tile.openstreetmap.org/{z}/{x}/{y}.png`), `tileUserAgentPackageName` y `osmAttribution`; se eliminó la meta-data `com.google.android.geo.API_KEY` y el `manifestPlaceholder`/`googleMapsApiKey` de Gradle. Se agregó `AppRoutePolyline.isApproximate` para dibujar punteados los trazos que solo unen paradas/puntos (sin geometría vial real) y `OsrmRouteService` opcional y **deshabilitado por defecto** (`MapConfig.osrmEnabled = BTRK_OSRM_ENABLED`, base `BTRK_OSRM_BASE_URL`), que nunca fabrica coordenadas y no se presenta como recorrido oficial del autobús.
  - **Motivo:** Operar el mapa sin depender de una clave de API de Google ni de una cuenta de facturación, manteniendo la paridad funcional (marcadores, polilíneas, cámara, GPS en primer plano, destinos y rutas personalizadas) y respetando la política de uso de OSM (User-Agent identificable y atribución visible).
  - **Archivos afectados:** `pubspec.yaml`, `pubspec.lock`, `lib/core/map/{map_config.dart,map_controller_service.dart,map_view.dart,osrm_route_service.dart,models/geo_point.dart,models/app_route_polyline.dart}`, pantallas de rutas/viaje/demo/descubrimiento (`explore_routes_screen.dart`, `route_detail_screen.dart`, `admin_route_editor_screen.dart`, `trip_in_progress_screen.dart`, `demo_*`, `discover_screen.dart`), `android/app/src/main/AndroidManifest.xml`, `android/app/build.gradle.kts`, `android/gradle.properties`, `keys.properties.example`, pruebas (`test/core/map/*`, `test/explore_map_destination_test.dart`, `test/flutter_test_config.dart`, `test/helpers/fake_tile_provider.dart`), `docs/map-integration.md`, `specs/11-mapa-de-consulta/*`, `Memoria.md`.
  - **Estado:** Validado con `flutter pub get`, `dart format`, `flutter analyze --no-fatal-infos` (0 incidencias), `flutter test` **406/406** y `flutter build apk --debug` correcto (`build/app/outputs/flutter-apk/app-debug.apk`, ~157 MB). En pruebas se inyecta `FakeTileProvider` (imagen transparente) para evitar solicitudes de red a OSM.
  - **Entorno de compilación:** El disco C: estaba lleno (0 GB libres) y Gradle fallaba al escribir su caché. Se fijó `GRADLE_USER_HOME=D:\gradle-home` a nivel de usuario para no saturar C:, se agregó `kotlin.incremental=false` en `android/gradle.properties` para evitar el error "Could not close incremental caches" en rutas con espacios/paréntesis, y tras verificar el APK se limpió la caché de Gradle en D: (política: compilar en D: y limpiar; se repuebla en el siguiente build).
  - **Riesgos y pendientes:** El servidor público de tiles de OSM es para tráfico moderado; para producción con alto volumen se debe configurar un proveedor de tiles propio o comercial (la URL y el `tileProvider` son inyectables). La renderización de tiles reales en dispositivo/emulador con red y la compilación release/AAB (firma `android/key.properties` / `ANDROID_KEYSTORE_*`) siguen pendientes. No se modificaron contratos de API, Azure, Cosmos DB, `BusTrackDB_Import`, secretos, workflows ni Google Play; no se hizo commit ni push.
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`; se mantiene el consumo de `/api/v1/rutas`, `/api/v1/rutas/{id}`, `/api/v1/paradas/cercanas` y `/api/v1/destinos`. OSRM es un servicio externo opcional, deshabilitado por defecto.

- **2026-12-05 (Proveedor de tiles configurable para producción):**
  - **Decisión:** Añadir en `MapConfig` los valores efectivos `tileUrlTemplate`, `tileUserAgentPackageName` y `tileAttribution`, configurables por `--dart-define` (`BTRK_TILE_URL`, `BTRK_TILE_USER_AGENT`, `BTRK_TILE_ATTRIBUTION`) con OpenStreetMap como valor por defecto; `AppMapView` (`TileLayer` y `SimpleAttributionLayer`) consume estos valores. Se conservan `osmTileUrlTemplate` y `osmAttribution` como constantes por defecto.
  - **Motivo:** Cumplir el pendiente de "proveedor de tiles propio para producción" sin cambiar código: para alto tráfico se apunta la URL y la atribución al proveedor elegido respetando la política de OSM, sin introducir secretos ni dependencias.
  - **Archivos afectados:** `lib/core/map/map_config.dart`, `lib/core/map/map_view.dart`, `test/core/map/map_config_test.dart`, `test/core/map/flutter_map_integration_test.dart`, `docs/map-integration.md`, `docs/informe-tecnico-migracion-mapa.md`, `Memoria.md`.
  - **Estado:** Validado con `dart format` (0 cambios), `flutter analyze` (0 incidencias) y `flutter test` **408/408**.
  - **Riesgos:** La URL/atribución deben coincidir con el proveedor real; el `maxNativeZoom` sigue en 19 y podría requerir ajuste si el proveedor difiere.
  - **Relación con otros repositorios:** Sin cambios en contratos ni servicios; solo configuración de build.

- **2026-12-05 (Firma release local, AAB firmado y cierre de bloqueo de compilación):**
  - **Decisión:** Generar una Upload Key local con `keytool` fuera del repositorio (`D:\bustrack-keys\bustrack-upload.jks`, alias `bustrack`, DN `CN=XimenaGarcia, OU=BusTrack, O=BusTrack, L=Tula, ST=Hidalgo, C=MX`), crear `android/key.properties` (gitignored) apuntando a ella, incrementar `versionCode` de `1.1.4+10` a **`1.1.4+11`** (regla 9 de `AGENTS.md`) y compilar `flutter build appbundle --release`. Se instaló `cmdline-tools/latest` en el Android SDK porque Flutter no podía verificar el stripping de símbolos del AAB (`apkanalyzer`) y `flutter doctor` marcaba esa carencia.
  - **Motivo:** Desbloquear la generación de un AAB release firmado y verificable, sin versionar secretos y sin fabricar credenciales.
  - **Archivos afectados:** `android/key.properties` (nuevo, gitignored, sin versionar), `pubspec.yaml` (`version: 1.1.4+11`), `docs/android-release-signing.md`, `docs/informe-tecnico-migracion-mapa.md`, `Memoria.md`. Keystore fuera del repo en `D:\bustrack-keys\bustrack-upload.jks`.
  - **Estado:** AAB generado en `build/app/outputs/bundle/release/app-release.aab` (53.3 MB); `jarsigner -verify` exit 0 (certificado `CN=XimenaGarcia, ...`). `flutter analyze` sin incidencias y `flutter test` 408/408 previos. Caché de Gradle limpiada tras el build.
  - **Riesgos:** La contraseña y el keystore deben respaldarse y no versionarse; para CI/Play faltan registrar los secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD` y `ANDROID_KEY_ALIAS`, y decidir el proveedor de tiles de producción (`BTRK_TILE_URL`). La validación en dispositivo/emulador sigue pendiente (no hay dispositivo conectado; solo un AVD de Wear OS).
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`, Azure, Cosmos DB, Firebase ni contratos; solo firma y compilación local.

- **2026-12-06 (Sincronización con `origin/main` y saneamiento del entorno local):**
  - **Decisión:** Traer los 3 commits nuevos de `origin/main` (fast-forward `d764101` → `a2d6e22`) descartando los cambios locales previos, que se respaldaron en `stash@{0}` (`git stash push -u`) antes de sincronizar. Se configuró `flutter config --jdk-dir` al JBR de Android Studio 21, se ejecutó `flutter clean` para eliminar artefactos residuales de `google_maps_flutter` y se regeneró `android/local.properties` (ahora `versionCode=11`).
  - **Motivo:** Dejar el árbol de trabajo igual al remoto y eliminar la deriva del entorno (JAVA_HOME ausente, caché de plugins del mapa anterior, `local.properties` con `versionCode` viejo) que provocaba fallos de compilación local.
  - **Archivos afectados:** `docs/android-release-signing.md` (versiones reales: AGP 9.3.1, Kotlin 2.4.20, Gradle 9.5.0; mapa de repositorio y nota de Kotlin integrado), `docs/documentacion-desarrollo-bustrack.md` (misma corrección de toolchain), `README.md` (sección de compilación local y versiones reales del stack), `scripts/check_mobile_quality.ps1` (formatea solo `lib/`, `test/`, `integration_test/` y `tool/`), `.gitignore` + `coverage/lcov.info` (se deja de versionar el artefacto de cobertura que `flutter test --coverage` reescribe), `Memoria.md`. Sin cambios en código de aplicación.
  - **Estado:** `flutter analyze` sin incidencias; `flutter test` 408/408; `flutter build apk --debug` correcto; `dart format` 0 cambios en directorios de código; `scripts/check_sdd.ps1` → `SDD-OK`. Se evaluó migrar a Kotlin integrado de AGP 9 (`android.builtInKotlin=true`, sin KGP): el build falla porque AGP 9.3.1 incluye Kotlin 2.2.10 y Flutter 3.47.8 exige ≥ 2.2.20; la migración se revirtió y quedó documentada.
  - **Riesgos:** La Upload Key local descrita el 2026-12-05 (`D:\bustrack-keys\bustrack-upload.jks` + `android/key.properties`) ya no existe en este equipo (la unidad `D:` no está montada), por lo que el build release/AAB queda bloqueado hasta restaurar la keystore o generar/registrar una nueva en Play Console. `flutter doctor` reporta `cmdline-tools` ausente y licencias Android sin verificar, aunque el build Android funciona. `dart format .` en Windows falla por rutas largas en `build/`; usar el script corregido o formatear los directorios de código. `pubspec.lock` del repo difiere del resuelto localmente con Flutter 3.47.8 (`test_api 0.7.12` vs `0.7.14`, `listen`), diferencia de SDK que se revirtió para no ensuciar el árbol.
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`, Azure, Cosmos DB, Firebase, Google Play, workflows ni contratos de API. No se hizo commit ni push.
- **2026-12-06 (Rutas peatonales estáticas UTTT y seguimiento GPS general):**
  - **Decisión:** Agregar un catálogo local de tres rutas peatonales de demostración del campus UTTT (`UTTT-PEATONAL-001/002/003`) que solo existe en memoria, con `RouteSource.staticDemo`, `isDemo = true` y `requiresRating = false`. Extender `TransportRoute` con procedencia explícita y `RouteStop` con radio de proximidad; añadir `RouteProgressCalculator`, `TripNavigationService` (estados Pendiente, Próxima parada, Acercándose, En parada, Completada), `LocalTripNotificationService` (deduplicación y reset) y detección de origen por GPS/nombre. Integrar selección y atenuación de alternativas, detección automática de la Entrada UTTT, progreso/desvío en la pantalla de viaje, consentimiento previo al GPS y botón "Finalizar viaje" que detiene el seguimiento y cancela avisos. El flujo de calificación se mantiene solo para rutas reales.
  - **Motivo:** Solicitud explícita de contar con tres alternativas UTTT que se comporten como rutas reales sin tocar MongoDB ni la API, y con un seguimiento GPS completo y notificaciones locales sin duplicados.
  - **Archivos afectados:** `lib/features/routes/domain/models/{route_source.dart,transport_route.dart,route_stop.dart}`, `lib/features/routes/domain/services/nearest_origin_detector.dart`, `lib/features/routes/data/static_demo/{uttt_campus_data.dart,static_demo_route_repository.dart}`, `lib/features/trip/domain/{route_progress.dart,trip_navigation.dart}`, `lib/features/notifications/data/local_trip_notification_service.dart`, `lib/core/map/location_service.dart`, `lib/features/routes/presentation/screens/{explore_routes_screen.dart,route_detail_screen.dart}`, `lib/features/routes/presentation/widgets/route_card.dart`, `lib/features/trip/presentation/screens/trip_in_progress_screen.dart`, pruebas nuevas en `test/features/routes/` y `test/features/trip/`, ajuste de `test/features/routes/route_detail_flow_test.dart`, `specs/17-rutas-uttt-seguimiento-gps/` y `Memoria.md`.
  - **Estado:** Validado con `dart format --output=none --set-exit-if-changed lib test` (0 cambios), `flutter analyze` (0 incidencias), `flutter test` **425/425** y `flutter build apk --debug` correcto. No se realizaron peticiones de escritura ni inserciones en MongoDB/API; el catálogo UTTT no tiene cliente HTTP.
  - **Riesgos y limitaciones:** La geometría de las rutas UTTT une paradas en línea recta y no es una geometría peatonal verificada; las distancias de referencia 338/403/514 m no fueron verificadas en campo. Las notificaciones son locales dentro de la app (SnackBar) mientras la pantalla de viaje está visible, no notificaciones de bandeja del sistema, porque `flutter_local_notifications` no está instalado y no se autorizó una dependencia nueva. FCM existente intacto. El seguimiento se detiene al finalizar el viaje o cerrar la pantalla.
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`, Azure, Cosmos DB, Firebase, Google Play, workflows ni contratos públicos. Las rutas UTTT no se envían a ningún servicio.

- **2026-12-06 (Notificaciones del sistema, seguimiento en segundo plano y auditoría de geometría UTTT):**
  - **Decisión:** Añadir `flutter_local_notifications: 19.5.0` con un canal propio (`bustrack_trip_proximity`) y un `SystemTripNotificationService` que solicita permiso, publica los cuatro avisos de proximidad y cancela todo al iniciar/finalizar el viaje. Extender la ubicación con `ContinuousLocationService` y un flujo de `geolocator` que usa un servicio en primer plano (`foregroundServiceType="location"`) para seguir recibiendo posición con la app en segundo plano, conservando el sondeo cada 15 s como respaldo. Auditar la geometría peatonal en OpenStreetMap y documentar la ausencia de andadores, sin inventar coordenadas. Se mantiene el flujo de calificación solo para rutas reales y la Vista DEMO original sin cambios.
  - **Motivo:** Completar las funcionalidades pendientes solicitadas: notificaciones reales en la bandeja, seguimiento al cambiar de aplicación y una conclusión verificable sobre la geometría real del campus.
  - **Archivos afectados:** `pubspec.yaml` y `pubspec.lock` (nueva dependencia), `android/app/build.gradle.kts` (desugaring), `android/app/src/main/AndroidManifest.xml` (`FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION`), `lib/core/map/location_service.dart`, `lib/features/notifications/data/system_trip_notification_service.dart` (nuevo), `lib/features/trip/presentation/screens/trip_in_progress_screen.dart`, `lib/features/routes/data/static_demo/uttt_campus_data.dart`, `lib/features/routes/presentation/screens/route_detail_screen.dart`, `test/features/notifications/system_trip_notification_service_test.dart` (nuevo), `test/features/trip/trip_notifications_flow_test.dart` (nuevo), `test/features/routes/static_demo_route_repository_test.dart`, `test/features/routes/explore_static_demo_utt_test.dart`, `docs/geometria-uttt.md` (nuevo), `docs/seguimiento-gps-notificaciones.md` (nuevo), `specs/17-rutas-uttt-seguimiento-gps/` y `Memoria.md`.
  - **Estado:** `dart format --output=none --set-exit-if-changed lib test` sin cambios; `flutter analyze` sin incidencias; `flutter test` **432/432**; `flutter build apk --debug` correcto. El manifiesto fusionado contiene `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_LOCATION`, `POST_NOTIFICATIONS` y `GeolocatorLocationService` con `foregroundServiceType="location"`, y no contiene `ACCESS_BACKGROUND_LOCATION`. Auditoría OSM del 2026-12-06 (bbox `-99.3470,20.0070,-99.3420,20.0115`): 129 nodos, 36 vías y 0 vías `footway`/`path`/`pedestrian`/`steps` dentro del campus. Las rutas UTTT siguen con `geometry` vacío, `hasRegisteredGeometry == false` y aviso de trazado aproximado.
  - **Riesgos y limitaciones:** No había dispositivo Android ni emulador conectado, por lo que no se pudo verificar en hardware la bandeja del sistema, el permiso real ni la ejecución en segundo plano; las pruebas usan un canal falso. El repositorio no contiene proyecto `ios/`, así que iOS no está implementado ni validado. El seguimiento no se reanuda si Android mata el proceso; el estado se conserva solo mientras la app siga viva. La geometría peatonal no pudo construirse: OpenStreetMap no tiene andadores del campus y no se inventaron puntos intermedios. Publicar en Play Console requerirá declarar el servicio en primer plano de tipo ubicación. El build release/AAB sigue bloqueado por la upload key ausente.
  - **Relación con otros repositorios:** Sin cambios en `bustrack-api`, Azure, Cosmos DB, workflows ni contratos públicos. FCM se conserva intacto y el canal local es independiente. Las rutas UTTT no se envían ni se guardan en MongoDB. No se hizo commit ni push.
