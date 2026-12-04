# Certificación final — BusTrack Mobile

- **Fecha:** 2026-12-03
- **Versión:** `1.1.3+9`
- **Paquete:** `com.bustrackapp`
- **Commit actual:** `68e5d77`
- **Commit de referencia de la auditoría:** `c7a1b3b`
- **Entorno:** Windows, Flutter 3.47.8 / Dart 3.13.7
- **Alcance:** cierre de la segunda auditoría, regresión, dependencias, E2E,
  release, profiling y matriz Android.

## 1. Criterios obligatorios

| # | Criterio | Resultado | Estado |
|---|---|---|---|
| 1 | Regresión automatizada (`pub get`, formato, analyze, test) | 184/184; analyze limpio; formato `lib test` 0 cambios | APROBADO |
| 2 | Cobertura registrada | 60.86 % (LF 6071, LH 3695) | INFORMATIVO |
| 3 | Dependencias Pub sin vulnerabilidades conocidas | 99/99, 0 hallazgos | APROBADO |
| 4 | Dependencias Gradle/Maven sin vulnerabilidades conocidas | 192/192, 0 hallazgos | APROBADO |
| 5 | Bibliotecas nativas verificadas con SBOM/CVE | Solo inventario; sin SBOM | PENDIENTE |
| 6 | Android 14 (API 34) 22/22 | 18 aprobadas, 4 bloqueadas | NO CUMPLE |
| 7 | Android 15 (API 35) 22/22 | 16 aprobadas, 1 parcial, 5 bloqueadas | NO CUMPLE |
| 8 | Autenticación E2E contra entorno de pruebas | Sin entorno ni cuenta | BLOQUEADO |
| 9 | Push FCM E2E con proyecto de pruebas | Sin Firebase de pruebas | BLOQUEADO |
| 10 | Release APK/AAB firmado | Guard de firma activo; sin keystore | BLOQUEADO |
| 11 | Profiling de release firmado | Sin artefacto release | BLOQUEADO |
| 12 | Permisos runtime de ubicación/notificaciones | `granted=false` | BLOQUEADO |
| 13 | API pública de solo lectura | 13/13 HTTP correctos | APROBADO |
| 14 | Sin cambios en producción, Azure, Cosmos DB o datos | Confirmado | APROBADO |

## 2. Resumen de bloqueos

| Bloqueo | Requisito ausente | Impacto |
|---|---|---|
| Firma release | Upload keystore legítima y `key.properties`/`ANDROID_KEY*` | No hay APK/AAB release ni `mapping.txt`; no se puede publicar ni perfilar release |
| Android 14/15 | AVDs, imágenes de sistema o dispositivos; red estable | Matriz incompleta; escenarios 19–22 sin ejecutar |
| Auth E2E | Entorno de pruebas, cuenta autorizada, buzón y variables `BUSTRACK_E2E_*` | No se valida login exitoso, sesión, refresh, logout ni registro real |
| FCM E2E | Proyecto Firebase de pruebas y credenciales `FIREBASE_*` | No se valida recepción de notificaciones |
| Permisos runtime | Concesión de permisos en dispositivo | No se valida el flujo de ubicación/notificaciones |
| Nativas | SBOM y escáner CVE de `.so` | Cobertura de seguridad incompleta |

## 3. Recursos concretos necesarios

1. **Keystore de upload legítima** de BusTrack, configurada fuera del
   repositorio (`android/key.properties` o variables `ANDROID_KEY*`). No se debe
   generar una keystore ficticia.
2. **Entorno API de pruebas** no productivo, con base de datos sintética, y una
   **cuenta E2E** con correo verificado y contraseña en variables de entorno.
3. **Buzón controlado** (Mailpit/MailHog o equivalente) para verificación de
   correo.
4. **Proyecto Firebase de pruebas** con la app `com.bustrackapp` y credenciales
   inyectadas de forma segura.
5. **Emulador o dispositivo Android 14 y Android 15** con salida a Internet
   verificada, o dispositivo físico equivalente.
6. **Concesión de permisos** de ubicación y notificaciones durante la prueba.
7. Opcional: `gradle.lockfile`, SBOM del AAB y escáner de bibliotecas nativas.

## 4. Lo que no se hizo

- No se modificó ni desplegó la API de producción.
- No se cambiaron recursos de Azure, secretos, firewall, Cosmos DB ni
  `BusTrackDB_Import`.
- No se modificaron ni importaron datos de producción.
- No se crearon usuarios de prueba en producción.
- No se publicó en Google Play ni se inició una publicación.
- No se hizo commit ni push.
- No se borraron archivos no rastreados.
- No se desactivó el guard de firma ni se generó un keystore ficticio.
- No se declaró aprobada ninguna prueba no ejecutada.

## 5. Conclusión

Los criterios de calidad interna, regresión, dependencias Pub/Gradle y API
pública de solo lectura están aprobados. **Los criterios obligatorios de
publicación no se cumplen**: la matriz Android no alcanza 22/22, y release,
profiling release, autenticación E2E, push FCM, permisos runtime y verificación
nativa siguen bloqueados o pendientes.

> ## NO APROBADO PARA PUBLICACIÓN — PRUEBAS PENDIENTES

No se emite una certificación de release. La app no debe publicarse hasta
completar los escenarios y aportar las evidencias indicadas.
