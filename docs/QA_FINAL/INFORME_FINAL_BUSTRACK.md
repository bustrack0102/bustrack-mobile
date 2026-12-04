# Informe final de resultados — BusTrack Mobile

## 1. Identificación

| Campo | Valor |
|---|---|
| Proyecto | BusTrack Mobile |
| Paquete Android | `com.bustrackapp` |
| Versión auditada | `1.1.3+9` (`versionName=1.1.3`, `versionCode=9`) |
| Commit actual del repositorio | `68e5d77` |
| Commit de referencia de la auditoría | `c7a1b3b` |
| Fecha del informe | 2026-12-03 |
| Entorno | Windows; Flutter 3.47.8 / Dart 3.13.7; Android Studio JBR |
| API de auditoría | `https://bustrack-api.wonderfulpebble-cdcb3396.northcentralus.azurecontainerapps.io` |
| Base de datos de transporte | `BusTrackDB_Import` (solo consulta, sin modificaciones) |
| Alcance | Cierre de la segunda auditoría: regresión, dependencias, API de solo lectura, Android 14/15, release, profiling, E2E auth y FCM |

## 2. Resumen ejecutivo

| Área | Resultado | Estado |
|---|---|---|
| Regresión automatizada | 184/184 pruebas; analyze limpio; formato `lib test` sin cambios | APROBADO |
| Cobertura de líneas | 60.86 % (LF 6071, LH 3695) | INFORMATIVO |
| Dependencias Pub (OSV) | 99/99 paquetes, 0 vulnerabilidades | APROBADO |
| Dependencias Gradle/Maven (OSV) | 192/192 paquetes, 0 vulnerabilidades | APROBADO |
| Bibliotecas nativas | Inventario de `.so`; sin SBOM/CVE | PENDIENTE |
| API pública de solo lectura | 13/13 comprobaciones HTTP correctas | APROBADO |
| Android 14 (API 34) | 18 aprobadas, 4 bloqueadas | NO CUMPLE 22/22 |
| Android 15 (API 35) | 16 aprobadas, 1 parcial, 5 bloqueadas | NO CUMPLE 22/22 |
| Release APK/AAB firmado | Guard de firma activo; sin keystore | BLOQUEADO |
| Profiling release | Sin artefacto release | BLOQUEADO |
| Autenticación E2E | Sin entorno/cuenta de pruebas | BLOQUEADO |
| Push FCM E2E | Sin proyecto Firebase de pruebas | BLOQUEADO |
| Permisos runtime | `granted=false` en los flujos probados | BLOQUEADO |
| Cambios en producción/Azure/datos | Ninguno | CONFIRMADO |

## 3. Alcance y metodología

Se revisó el estado real del repositorio, los informes y evidencias de
`docs/QA_AUDIT_SECOND/`, y se ejecutaron únicamente las verificaciones posibles
con los recursos disponibles. Los resultados anteriores se conservaron y se
etiquetaron como heredados; no se presentan como pruebas nuevas.

Principios aplicados:

- Un resultado no ejecutado no se cuenta como aprobado.
- No se inventaron credenciales, cuentas, tokens, keystores ni respuestas.
- No se modificó código de producción, la API, Azure, Cosmos DB,
  `BusTrackDB_Import`, secretos ni workflows.
- No se desactivó el guard de firma ni se generó una keystore ficticia.
- No se hizo commit, push ni publicación.

## 4. Estado del repositorio

```text
HEAD: 68e5d77 feat: Se agregaron cambios de cierres de bloques y validacion final para publicación
Referencia de auditoría: c7a1b3b fix(routes): correct map geometry and trip initiation
```

`git status` al cierre:

```text
 M coverage/lcov.info
 M pubspec.lock
?? docs/QA_FINAL/
```

- `coverage/lcov.info`: regenerado por la corrida de cobertura.
- `pubspec.lock`: delta de resolución **ya presente al iniciar la sesión** y
  mantenido tras `flutter pub get`; se retiró la transitiva `listen` y
  `test_api` pasó de `0.7.15` a `0.7.12`. `pubspec.yaml` no cambió. El delta
  queda pendiente de decisión antes de un commit.
- `docs/QA_FINAL/`: documentación y evidencias nuevas, sin commit.

No se modificó código fuente en esta sesión. El commit `68e5d77` ya contiene las
correcciones PROD-01/02/03 y las pruebas de la segunda auditoría.

## 5. Calidad y regresión

| Comando | Resultado |
|---|---|
| `flutter pub get` | Dependencias resueltas; `EXIT=0` |
| `dart format --output=none --set-exit-if-changed lib test` | 122 archivos, 0 cambiados; `EXIT=0` |
| `flutter analyze` | `No issues found!`; `EXIT=0` |
| `flutter test --coverage` | `184/184`; `All tests passed!`; `EXIT=0` |

El comando de formato sobre todo el árbol (`.`) no pudo completarse por un
directorio transformado obsoleto en `build/` (`PathNotFoundException`). No es un
fallo de formato del código: el alcance `lib test` pasa con 0 cambios. No se
borró `build/` ni archivos no rastreados.

## 6. Cobertura

| Métrica | Valor |
|---|---:|
| LF | 6071 |
| LH | 3695 |
| Cobertura de líneas | 60.86 % |
| Pruebas aprobadas | 184 |
| Pruebas fallidas | 0 |

La segunda auditoría reportó 60.85 % (LH 3694). La diferencia es una línea
cubierta adicional. La cobertura de ramas no está agregada en `lcov.info`
(BRF/BRH = 0). La cobertura es informativa y no sustituye las pruebas en
dispositivo, E2E ni release.

## 7. Dependencias y seguridad

### 7.1 Pub / Dart

- `pubspec.lock` actual: 99 paquetes `hosted`.
- OSV: 99/99 respuestas, **0 vulnerabilidades**.
- Evidencias: `osv_pub_packages_final.txt`, `osv_pub_findings_final.json`.

### 7.2 Gradle / Maven

- Comando: `gradlew.bat :app:dependencies --configuration debugRuntimeClasspath`.
- Resultado: `BUILD SUCCESSFUL in 2m 23s`.
- Coordenadas resueltas: 192.
- OSV Maven: 192/192 respuestas, **0 vulnerabilidades**.
- Evidencias: `gradle_dependencies_final.txt`,
  `gradle_maven_packages_final.txt`, `osv_gradle_findings_final.json`.

### 7.3 Bibliotecas nativas

Inventario del APK debug: `libflutter.so`, `libdartjni.so` y
`libdatastore_shared_counter.so` para arm64-v8a, armeabi-v7a y x86_64;
`libVkLayer_khronos_validation.so` solo en arm64-v8a (build debug). No se generó
SBOM ni se aplicó un escáner CVE específico de `.so`, por lo que **no se declara
seguridad absoluta** en nativas.

## 8. API y contratos públicos

Se ejecutó un smoke **GET de solo lectura** contra la API de auditoría, sin
credenciales y sin los POST de recomendaciones/telemetría. Resultado: **13/13**
comprobaciones HTTP correctas, incluyendo `/health`, `/health/ready`, catálogo de
empresas, rutas paginadas, detalle, paradas, geometría, autocompletado, paradas
cercanas, categorías de destinos, horarios, estado de catálogos y `401` en
`/api/v1/viajes` sin JWT.

Esto confirma disponibilidad y contratos públicos, pero **no** valida login
exitoso, sesión autenticada, refresh, logout ni datos privados.

## 9. Android 14 y Android 15

En esta sesión no había AVDs, imágenes de sistema ni dispositivos conectados
(`adb devices` vacío), por lo que **no se re-ejecutó la matriz**. Se conservan
los resultados de la fase de cierre anterior, respaldados por capturas, UI dumps
y logs en `docs/QA_AUDIT_SECOND/evidence/`:

| Versión | Aprobados | Parciales | Bloqueados | Total |
|---|---:|---:|---:|---:|
| Android 14 (API 34) | 18 | 0 | 4 | 22 |
| Android 15 (API 35) | 16 | 1 | 5 | 22 |

Escenarios bloqueados en ambas versiones: 19 (permisos runtime), 20 (sesión
autenticada/rutas reales), 21 (registro real) y 22 (push FCM). En API 35 se suma
el 5 (credenciales inválidas contra API) y el 7 queda parcial. No se alcanza
22/22 en ninguna versión.

## 10. Release y firma

No existe `android/key.properties`, keystore `.jks`/`.keystore` ni variables
`ANDROID_KEY*`. Se ejecutaron:

```text
flutter build apk --release       -> BUILD FAILED (APK_EXIT=1)
flutter build appbundle --release -> BUILD FAILED (AAB_EXIT=1)
```

Ambos fallan en `android/app/build.gradle.kts:40` con el mensaje de firma
incompleta. El guard **no se desactivó** y **no se generó ningún keystore**.
No se produjo APK/AAB release ni `mapping.txt`.

## 11. Profiling

No se pudo perfilar un release real porque no hay release firmado. Las cifras
disponibles son de builds `debug`/`profile` en emuladores con SwiftShader:

- API 34 debug: cold `WaitTime 12605 ms`, resume `HOT 899 ms`, force-stop
  `11055 ms`, PSS 352,793 KB.
- API 35 debug: cold `WaitTime 17665 ms`, resume `HOT 920 ms`, force-stop
  `COLD 11480 ms`, PSS 308,707 KB.
- API 37 profile: PSS 111,109 KB en frío y 110,058 KB en caliente.

Estas cifras **no son representativas de un dispositivo físico ni de un build
release**. El profiling release queda **BLOQUEADO**.

## 12. E2E de autenticación y FCM

### 12.1 Autenticación

**BLOQUEADO.** No hay entorno de pruebas, cuenta autorizada ni variables
`BUSTRACK_E2E_BASE_URL`, `BUSTRACK_E2E_EMAIL` y `BUSTRACK_E2E_PASSWORD`. No se
creó ninguna cuenta en producción. El script `tool/auth_e2e_smoke.dart` está
listo, pero no se ejecutó.

### 12.2 Notificaciones push

**BLOQUEADO.** No existe `android/app/google-services.json`, no hay variables
`FIREBASE_*` y el APK auditado se compiló sin `--dart-define` de Firebase. El
servicio queda `isConfigured=false`; `POST_NOTIFICATIONS` está declarado pero no
concedido en runtime. No se inventaron tokens ni mensajes.

## 13. Bloqueos y recursos necesarios

| Bloqueo | Recurso concreto necesario |
|---|---|
| Release APK/AAB y profiling release | Upload keystore legítima y `key.properties`/`ANDROID_KEY*`; no fabricar keystore |
| Android 14/15 | AVDs o dispositivos con imágenes API 34/35 y red saliente verificada |
| Auth E2E | API de pruebas no productiva, cuenta con correo verificado, buzón controlado y variables `BUSTRACK_E2E_*` |
| Push FCM | Proyecto Firebase de pruebas con `com.bustrackapp` y credenciales `FIREBASE_*` |
| Permisos runtime | Conceder ubicación y notificaciones en dispositivo/emulador |
| Nativas | SBOM del AAB y escáner CVE de bibliotecas `.so` |

## 14. Riesgos y limitaciones

1. La matriz Android no está completa y no se pudo repetir en esta sesión.
2. No hay verificación de sesión autenticada ni de datos privados.
3. No hay verificación de recepción de notificaciones.
4. No hay artefacto release firmado ni medición release.
5. La cobertura de 60.86 % deja módulos de sesión, permisos y editor admin sin
   cobertura.
6. El delta no confirmado de `pubspec.lock` debe revisarse antes de commit.
7. La verificación de dependencias nativas es solo inventario.
8. La API respondió en esta sesión, pero su disponibilidad puede variar; no se
   usa como sustituto de un entorno de pruebas controlado.

## 15. Conclusión

La calidad interna, la regresión automatizada, las dependencias Pub/Gradle y los
contratos públicos de solo lectura están verificados y aprobados. Sin embargo,
los criterios obligatorios de publicación **no se cumplen**: la matriz Android
no alcanza 22/22, y release, profiling release, autenticación E2E, push FCM,
permisos runtime y verificación nativa siguen bloqueados o pendientes.

> ## NO APROBADO PARA PUBLICACIÓN — PRUEBAS PENDIENTES

No se emite certificación de release ni se autoriza publicación en Google Play.

## 16. Evidencias

| Evidencia | Ruta |
|---|---|
| Regresión y cobertura | `docs/QA_FINAL/evidence/flutter_test_coverage_final.txt` |
| Formato | `docs/QA_FINAL/evidence/dart_format_final.txt` |
| Análisis estático | `docs/QA_FINAL/evidence/flutter_analyze_final.txt` |
| `pub get` | `docs/QA_FINAL/evidence/flutter_pub_get_final.txt` |
| Árbol Gradle | `docs/QA_FINAL/evidence/gradle_dependencies_final.txt` |
| Coordenadas Maven | `docs/QA_FINAL/evidence/gradle_maven_packages_final.txt` |
| OSV Pub | `docs/QA_FINAL/evidence/osv_pub_findings_final.json` |
| OSV Gradle | `docs/QA_FINAL/evidence/osv_gradle_findings_final.json` |
| API solo lectura | `docs/QA_FINAL/evidence/live_api_readonly_final.txt` |
| Guard de release | `docs/QA_FINAL/evidence/release_guard_final.txt` |
| Cobertura cruda | `coverage/lcov.info` |
| Evidencia Android heredada | `docs/QA_AUDIT_SECOND/evidence/api34*`, `api35*` |

## 17. Declaración de no cambios en producción

No se modificó ni desplegó la API de producción. No se cambiaron recursos de
Azure, secretos, firewall, Cosmos DB ni `BusTrackDB_Import`. No se modificaron
ni importaron datos de producción. No se crearon usuarios de prueba en
producción. No se publicó en Google Play. No se hizo commit ni push. No se
borraron archivos no rastreados. No se desactivó el guard de firma ni se generó
un keystore ficticio.

---

**Fin del informe.**
