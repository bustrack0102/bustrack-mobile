# Evidencias — BusTrack Mobile

- **Fecha:** 2026-12-03
- **Versión:** `1.1.3+9`
- **Commit actual:** `68e5d77` (base de auditoría `c7a1b3b`)
- **Directorio de evidencias nuevas:** `docs/QA_FINAL/evidence/`

## 1. Evidencias generadas en esta sesión

| Archivo | Contenido | Bytes | SHA-256 |
|---|---|---:|---|
| `flutter_pub_get_final.txt` | Resolución de dependencias | 989 | `984F8737E6090150FCD4EE2C50DFC29DB4915230F79F2B78F31025C86DD98692` |
| `dart_format_final.txt` | Formato `lib test` | 114 | `FAD3DD5C63A5227DD2D7A998EC75B1581DE5A8F7EB45F6EEC781A850E0CF02B3` |
| `flutter_analyze_final.txt` | `flutter analyze` | 166 | `146FD437892B3111A3610EF131281B75E6644070B8DCEED55FB87DEAFE10A0C4` |
| `flutter_test_coverage_final.txt` | `flutter test --coverage` (184 pruebas) | 49,918 | `CEF2CF8624774B08A02FDE5C7E5F74AC86B0DD42084537AA44C98CABCF5C05DC` |
| `gradle_dependencies_final.txt` | Árbol `debugRuntimeClasspath` | 92,283 | `6D9AB3A372DDC9A92C52428BD0F0F0724AC0900FF7D07C90B02403E3F259CDC7` |
| `gradle_maven_packages_final.txt` | 192 coordenadas Maven resueltas | 9,090 | `9606F09E23306F9C82E76EBFD72D59BFED60AC2724B9983EFD1B885BD3A01C0C` |
| `osv_pub_packages_final.txt` | 99 paquetes Pub consultados | 2,160 | `BD9F55F9E7F61169380EE107A5A9FC8D6D78C91E464D1866A927655FBAB070A3` |
| `osv_pub_findings_final.json` | Resultado OSV Pub | 128 | `FD7AD6C71AC1411A6D2371D952D73A67A6C0BFF06F3B8483348BF939EE1E0A98` |
| `osv_gradle_findings_final.json` | Resultado OSV Maven | 177 | `BBEA3FCEF95C1F510624190DE9518709F964BD515594EA6FDC76D8D26F38AE85` |
| `osv_gradle_findings_recheck.json` | Revalidación OSV sobre lista previa | 130 | `D52E17AF7225CDEF1E4515223675902C2A9AA7F8CE03B290DFC6F03035E5299E` |
| `live_api_readonly_final.txt` | Smoke GET de solo lectura | 1,709 | `EDD79E7A392FAE317A2C3BD9F2B7F207043152BCFE115A25FF8C10370BC274D9` |
| `release_guard_final.txt` | Fallo controlado de release APK/AAB | 2,661 | `3C75C415B0EF33ACF9008568527F9D2E4E3BE1A372CF87E30C72905CFED13B51` |
| `android_environment_final.txt` | AVDs, dispositivos y prerrequisitos ausentes | 368 | `59FA7D7E60E269411C5B05DEA4D33DD9BF1BFCC2F32A3288D43C75B26CD7C29C` |
| `coverage/lcov.info` | Cobertura cruda | 59,390 | `7ACD229B4C314591431DFEF8CADA9C037E634E4D1D6ED2ECDEB4220F634F3736` |
| `INFORME_FINAL_BUSTRACK.pdf` | PDF del informe final (5 páginas) | 79,101 | `24A73C97763AF185BA0EB568B7E89008B7F1F1DC426D9667A243035D7C77C327` |

Los logs se normalizaron a UTF-8 sin BOM para que sean legibles y
reproducibles. No contienen credenciales, tokens, correos reales ni datos
personales.

También se conservaron los artefactos de la ejecución interrumpida anterior
(`gradle_maven_packages.txt` y `osv_gradle_findings.json`). No se usaron como
resultado único: el análisis se repitió y se revalidó con
`gradle_maven_packages_final.txt`, `osv_gradle_findings_final.json` y
`osv_gradle_findings_recheck.json`.

## 2. Evidencias heredadas de la segunda auditoría

Se conservan sin sobrescribir:

| Directorio / archivo | Contenido | Cantidad |
|---|---|---:|
| `docs/QA_AUDIT_SECOND/evidence/api34/` | Capturas, UI dumps y logcat API 34 | 45 archivos |
| `docs/QA_AUDIT_SECOND/evidence/api34_final/` | Cierre API 34 | 48 archivos |
| `docs/QA_AUDIT_SECOND/evidence/api35/` | Capturas iniciales API 35 | 8 archivos |
| `docs/QA_AUDIT_SECOND/evidence/api35_final/` | Cierre API 35 | 43 archivos |
| `docs/QA_AUDIT_SECOND/evidence/flutter_test_final.txt` | Pruebas de la fase previa | 1 archivo |
| `docs/QA_AUDIT_SECOND/evidence/flutter_test_coverage_final.txt` | Cobertura de la fase previa | 1 archivo |
| `docs/QA_AUDIT_SECOND/osv_scan_packages.txt` | 100 paquetes Pub previos | 1 archivo |
| `docs/QA_AUDIT_SECOND/osv_raw_findings.json` | Respuesta OSV previa | 1 archivo |

## 3. Mapa de evidencia por afirmación

| Afirmación | Evidencia principal |
|---|---|
| 184/184 pruebas aprobadas | `flutter_test_coverage_final.txt` (última línea `+184: All tests passed!`) |
| Cobertura 60.86 % | `coverage/lcov.info` (LF 6071, LH 3695) |
| Analyze limpio | `flutter_analyze_final.txt` (`No issues found!`) |
| Formato `lib test` sin cambios | `dart_format_final.txt` (`122 files (0 changed)`) |
| Pub 99 paquetes, 0 vulnerabilidades | `osv_pub_findings_final.json` |
| Gradle 192 paquetes, 0 vulnerabilidades | `osv_gradle_findings_final.json` |
| API pública 13/13 | `live_api_readonly_final.txt` (`FAILURES=0`) |
| Release bloqueado por firma | `release_guard_final.txt` (`APK_EXIT=1`, `AAB_EXIT=1`) |
| Android 14/15 heredado | `docs/QA_AUDIT_SECOND/evidence/api34*`, `api35*` |

## 4. Evidencias que no existen porque la prueba no se ejecutó

No hay evidencia de:

- Login exitoso con cuenta real.
- Refresh/logout con token real.
- Registro y verificación de correo.
- Recepción de notificación FCM.
- APK/AAB release firmado.
- Profiling release.
- Matriz Android re-ejecutada en esta sesión.

Su ausencia es intencional y se documenta como bloqueo o pendiente; no se
sustituye con capturas de otras fases ni con resultados simulados.

## 5. Reproducibilidad

Los comandos principales están documentados en:

- `COBERTURA_Y_PRUEBAS.md`
- `SEGURIDAD_DEPENDENCIAS.md`
- `E2E_AUTENTICACION_Y_NOTIFICACIONES.md`
- `PROFILING_RELEASE.md`

Cualquier repetición debe usar un entorno autorizado y no debe modificar
producción, secretos, Azure, Cosmos DB ni `BusTrackDB_Import`.
