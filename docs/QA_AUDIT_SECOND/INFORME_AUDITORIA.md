# Informe de auditoría integral — BusTrack Mobile

- **Fecha de auditoría:** 2026-12-03
- **Versión auditada:** `1.1.3+9` (`versionName=1.1.3`, `versionCode=9`)
- **Commit base:** `c7a1b3b` (`fix(routes): correct map geometry and trip initiation`)
- **Paquete:** `com.bustrackapp`
- **SDK objetivo:** `targetSdk=36`, `minSdk=24`
- **Alcance:** corrección de hallazgos de producción, pruebas en Android 14/15, profiling, dependencias, E2E y verificación de regresiones.

> Este documento no certifica la app como lista para producción. Los bloqueos
> declarados al final impiden emitir una certificación y no se contabilizan como
> aprobados.

## 1. Resumen ejecutivo

| Área | Resultado | Estado |
|---|---|---|
| Hallazgos PROD-01/02/03 | Corregidos y verificados | APROBADO |
| Análisis estático (`flutter analyze`) | Sin incidencias | APROBADO |
| Formato (`dart format`) | 0 archivos por cambiar | APROBADO |
| Pruebas automatizadas | 184/184 | APROBADO |
| Cobertura de líneas | 60.85 % (LF 6071, LH 3694) | INFORMATIVO |
| Escaneo OSV | 100 paquetes hosted, 0 vulnerabilidades | APROBADO |
| Build debug | APK generado | APROBADO |
| Build profile | APK generado | APROBADO |
| Build release firmado | Bloqueado por ausencia de firma | BLOQUEADO |
| Android 14 (API 34) | 18/22 aprobados, 1 parcial, 3 bloqueados | PARCIAL |
| Android 15 (API 35) | 5/22 ejecutados, resto bloqueado por red del emulador | PARCIAL |
| Profiling release real | No ejecutable sin firma; se usó `profile` | PARCIAL |
| E2E auth | Requiere entorno de pruebas autorizado | BLOQUEADO |
| E2E push | Requiere proyecto Firebase de pruebas | BLOQUEADO |

## 2. Hallazgos de producción corregidos

### PROD-01 — Texto de tarjeta de estado induciendo a error

- **Problema:** la tarjeta mostraba “Transporte en Vivo / EN SERVICIO” y
  “monitoreo en tiempo real”, cuando la app no rastrea unidades por GPS.
- **Corrección:** `lib/core/widgets/live_status_card.dart` ahora muestra
  “Consulta de Transporte”, “DISPONIBLE” y “Sin rastreo GPS de unidades”.
- **Verificación:** visible en login de API 34 y API 35
  (`evidence/api34/03_login.png`, `evidence/api35/02_login.png`).

### PROD-02 — Versión comercial inventada en splash

- **Problema:** el splash mostraba “V2.0 OFICIAL”, sin relación con el
  versionado real de la app.
- **Corrección:** `lib/features/splash/presentation/screens/splash_screen.dart`
  muestra “VERSIÓN MÓVIL”; la versión técnica vive en `pubspec.yaml`.
- **Verificación:** `evidence/api34/01_splash.png`, `evidence/api35/01_splash.png`.

### PROD-03 — Fallo de layout en la política de privacidad

- **Problema:** `ExpansionTile` se renderizaba sin un `Material` ancestro, lo
  que provocaba una aserción de Flutter al abrir las secciones de privacidad.
- **Corrección:** `lib/features/profile/presentation/screens/privacy_policy_screen.dart`
  envuelve el tile en `Material(type: MaterialType.transparency)`.
- **Verificación:** prueba automatizada de privacidad incluida en
  `test/features/ui/second_audit_screens_test.dart` y apertura manual del modal
  en API 34 (`evidence/api34/16_privacy_modal.png`).

## 3. Calidad de código y pruebas

- `flutter analyze` → **No issues found!**
- `dart format --output=none --set-exit-if-changed lib test` → **0 archivos por cambiar**.
- `flutter test --coverage` → **184/184 pruebas aprobadas**.
- Cobertura: **60.85 %** de líneas (6071 LF / 3694 LH). Antes de esta auditoría
  la cobertura era 45.23 %.
- Se añadieron 8 suites y el helper `test/helpers/fake_http_adapter.dart`.
- Cobertura destacada: `api_client` 100 %, data sources/repositorio de auth
  ~92–93 %, catálogo 90.7 %, discover 83.2 %, IA 71.7 %, admin 73.4 %,
  perfil/privacidad 97.8 %.
- Detalle completo en `COVERAGE_REPORT.md`.

## 4. Seguridad de dependencias

- Escaneo real contra OSV (`https://api.osv.dev/v1/querybatch`) sobre
  **100 paquetes hosted** declarados en `pubspec.lock`:
  **0 vulnerabilidades conocidas**.
- Evidencias: `osv_scan_packages.txt`, `osv_raw_findings.json`.
- `flutter pub outdated` muestra actualizaciones disponibles, pero no CVE
  asociados; se difieren para no introducir cambios de runtime sin plan de
  regresión. Detalle en `DEPENDENCY_SECURITY.md`.

## 5. Android 14 / Android 15

- **API 34:** instalación limpia, arranque, splash, login, validaciones, 401
  real contra la API, recuperación de contraseña, registro y validación,
  política de privacidad, consentimiento, demo (home, mapa con teselas OSM y
  geometría, comparación, perfil), rotación, background/resume,
  pérdida/recuperación de conectividad, force-stop/relanzamiento y escaneo de
  logcat sin FATAL/ANR.
- **API 35:** instalación limpia, splash, login, validación de campos y manejo
  de error de red. El resto de escenarios quedó **bloqueado** porque el
  emulador perdió resolución DNS y conectividad saliente (ver §7).
- Matriz completa en `MATRIZ_ANDROID.md`.

## 6. Profiling

- Build `profile` ejecutado en emulador API 37 (Pixel 8):
  - PSS en frío: **111,109 KB**
  - PSS en caliente: **110,058 KB**
- API 34 (debug): PSS **270,761 KB**; resume HOT **1993 ms**.
- Arranque en frío debug: timeout de `am start -W` (>15 s) en API 34;
  `WaitTime=12790 ms` en API 35. Medido sobre emulador con SwiftShader, no
  representativo de un dispositivo físico ni de un build release.
- Un profiling release real requiere firma válida; no se fabricó ninguna.
  Detalle en `PROFILING.md`.

## 7. Bloqueos y riesgos abiertos

1. **Firma release ausente.** No existen `android/key.properties`, archivo
   `.jks`/`.keystore` ni variables `ANDROID_KEY*`. El guard de
   `android/app/build.gradle.kts` impide generar APK/AAB release. Por tanto no
   hay release ni mapping para certificar.
2. **Emulador API 35 sin conectividad saliente.** El 2026-12-03, tras el
   reinicio, el guest resolvía DNS contra `10.0.2.3` pero no alcanzaba
   `1.1.1.1:443` ni el host de la API. Se reinició con
   `-dns-server 8.8.8.8,1.1.1.1` sin efecto; el problema es del NAT del
   emulador en este equipo, no de la app. Los escenarios que requieren red se
   marcan como bloqueados, no como aprobados.
3. **Sin credenciales de prueba.** No se ejecutaron login exitoso, rutas
   reales, registro real ni push. Requieren un entorno autorizado
   (`BUSTRACK_E2E_*`) y un proyecto Firebase de pruebas.
4. **Permisos de ubicación/notificaciones.** Están declarados en el manifest,
   pero no se solicitan en los flujos de login/demo (`granted=false`). Los
   escenarios que dependen de ellos quedan bloqueados.
5. **Disponibilidad de la API.** Durante la sesión, el host de Azure Container
   Apps dejó de aceptar conexiones intermitentemente; esto afectó pruebas de
   red y debe considerarse al repetir la matriz.

## 8. Conclusión

Las correcciones de producto y la calidad interna (análisis, formato, pruebas,
cobertura y dependencias) están verificadas con evidencia. **No se emite
certificación de release**: faltan firma, ejecución completa en API 35 y E2E
autenticado/push. No se generó PDF de certificación por ese motivo.

## 9. Evidencias

- `evidence/api34/` — 27 capturas, UI dumps y `logcat_fatal_anr_scan.txt`.
- `evidence/api35/` — capturas de splash, login, validación y error de red.
- `osv_scan_packages.txt` — 100 paquetes escaneados.
- `osv_raw_findings.json` — respuesta cruda de OSV.
- `coverage/lcov.info` — cobertura de la corrida final.

---

## 10. Actualización de cierre — 2026-12-03

Esta sección conserva los resultados anteriores y agrega la re-ejecución de la
fase de cierre. **No sustituye ni borra el histórico.**

### 10.1 Comparación de resultados

| Área | Segunda auditoría | Cierre de esta fase | Estado final |
|---|---|---|---|
| `flutter analyze` | No issues found | No issues found | APROBADO |
| `dart format` | 0 archivos | 0 archivos (122 revisados) | APROBADO |
| `flutter test` | 184/184 | 184/184 | APROBADO |
| Cobertura | 60.85 % | 60.85 % (LF 6071, LH 3694) | SIN CAMBIO |
| OSV (Pub) | 100 paquetes, 0 vulns | 100/100, 0 vulns; lock sin cambios | APROBADO |
| Android 14 (API 34) | 18/22 | Re-ejecutados los 18 no bloqueados | 18/22, 4 bloqueados |
| Android 15 (API 35) | 5/22 | 16 aprobados, 1 parcial, 5 bloqueados | PARCIAL |
| Release firmado | Bloqueado | Guard real falla por falta de firma | BLOQUEADO |
| Profiling release | Bloqueado | Sin release firmado; sólo debug | BLOQUEADO |
| E2E auth | Bloqueado | Sin `BUSTRACK_E2E_*` ni cuenta | BLOQUEADO |
| Push FCM | Bloqueado | Sin proyecto Firebase de pruebas | BLOQUEADO |

### 10.2 Corrección del diagnóstico de red

La hipótesis anterior (“el emulador perdió DNS/NAT saliente”) **no era exacta**.
En esta fase, con el AVD `Bustrack_API35` recién arrancado:

- `wlan0` obtuvo `10.0.2.16/24`, DNS `10.0.2.3` y ruta por defecto `10.0.2.2`.
- `ping google.com` resolvió a IP, pero el ICMP está filtrado (100 % pérdida).
- `nc -z 1.1.1.1 443` → código 0; `nc -z www.google.com 443` → código 0.
- `nc -z bustrack-api...azurecontainerapps.io 443` → timeout.
- Desde el host: `https://www.google.com` responde 200; el host de la API
  (`64.236.173.106:443`) no acepta TCP y tampoco responde a ping.

**Conclusión:** el invitado sí tiene salida TCP/HTTPS real. El bloqueo es del
endpoint de Azure Container Apps, no del emulador ni de la app. El ICMP
filtrado explica los falsos negativos de `ping`.

### 10.3 Android 35 — evidencia nueva

Directorio `evidence/api35_final/`:

- Instalación limpia, splash con “VERSIÓN MÓVIL” y “Red Metropolitana
  Conectada” (`01_install_splash.png`).
- Login con “Consulta de Transporte / DISPONIBLE” y aviso “Sin rastreo GPS de
  unidades” (`03_login.png`).
- Validación de campos vacíos (`04_login_empty_validation.png`).
- Recuperación de contraseña y validación (`06`, `07`, `08`).
- Registro, validaciones, privacidad 2.1 y consentimiento (`09`–`14`).
- Demo: home, mapa OSM con geometría y marcadores, comparación, perfil,
  asistente IA y detalle de ruta (`15`–`21`).
- Rotación, background/resume (`HOT 920 ms`), force-stop/relanzamiento
  (`COLD 11480 ms`), modo avión y reintento tras reconectar (`22`–`26`).
- Permisos declarados y `granted=false`; PSS 308,707 KB; logcat sin
  `FATAL EXCEPTION` ni `ANR in com.bustrackapp`.

El diálogo “System UI isn't responding” observado al inicio es del System UI del
emulador con SwiftShader; no pertenece a BusTrack y no dejó ANR de la app.

### 10.4 Release y secretos

- `android/key.properties` → no existe.
- `android/app/google-services.json` → no existe.
- Variables `ANDROID_KEY*`, `BUSTRACK_E2E*`, `FIREBASE_*` → ausentes.
- `flutter build apk --release` falla en `android/app/build.gradle.kts:40` con
  el mensaje de firma incompleta. Se conserva el guard; no se fabricó keystore.
- No se generó APK/AAB release, no se hizo commit, push ni publicación.

### 10.5 Conclusión final

Los hallazgos PROD-01/02/03 siguen corregidos y la calidad interna se mantiene.
Sin embargo, los criterios de publicación **no se cumplen**: API 34 y API 35 no
tienen 22/22, y release, profiling release, E2E auth y push siguen bloqueados
por dependencias externas. Por tanto:

> **NO APROBADO PARA PUBLICACIÓN — PRUEBAS PENDIENTES**

No se generó PDF de certificación.
