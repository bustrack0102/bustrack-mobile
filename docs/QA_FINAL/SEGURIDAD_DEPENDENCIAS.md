# Seguridad de dependencias — BusTrack Mobile

- **Fecha:** 2026-12-03
- **Versión:** `1.1.3+9`
- **Commit actual:** `68e5d77` (referencia de auditoría `c7a1b3b`)
- **Escáner:** OSV (`https://api.osv.dev/v1/querybatch`)
- **Ecosistemas analizados:** Pub (Dart/Flutter) y Maven (Gradle/Android)
- **Estado global:** **PARCIAL** — Pub y Gradle aprobados; bibliotecas nativas
  inventariadas pero sin escaneo CVE/SBOM equivalente.

## 1. Resultado general

| Ecosistema | Paquetes consultados | Respuestas | Vulnerabilidades | Estado |
|---|---:|---:|---:|---|
| Pub (`pubspec.lock`) | 99 | 99 | 0 | APROBADO |
| Maven (`debugRuntimeClasspath`) | 192 | 192 | 0 | APROBADO |
| Bibliotecas nativas `.so` | 3 nombres / 3 ABIs | No aplica | No evaluado | NO VERIFICADO |

> El resultado “0 vulnerabilidades” aplica **solo** a las coordenadas y
> versiones consultadas en OSV. No equivale a una garantía absoluta ni cubre
> código propio, configuraciones, secretos o artefactos nativos.

## 2. Pub / Dart

- `pubspec.lock` del árbol de trabajo: **99 paquetes `hosted`**.
- Consulta OSV por lote: **99/99 respuestas**, **0 hallazgos**.
- Evidencias:
  - `docs/QA_FINAL/evidence/osv_pub_packages_final.txt`
  - `docs/QA_FINAL/evidence/osv_pub_findings_final.json`

La segunda auditoría reportó 100 paquetes y 0 hallazgos sobre el lock del commit
`c7a1b3b`. El árbol de trabajo **ya presentaba** al iniciar esta sesión un delta
**no confirmado** en `pubspec.lock`: se retiró la transitiva `listen` y
`test_api` pasó de `0.7.15` a `0.7.12`, por la resolución del SDK local.
`flutter pub get` resolvió sin errores y no revirtió ese delta. No se modificó
`pubspec.yaml` ni se actualizaron dependencias directas. El delta sigue en el
árbol de trabajo, sin commit. Por eso el conteo actual es 99, no 100.

## 3. Gradle / Android

Comando ejecutado con Android Studio JBR:

```powershell
$env:JAVA_HOME='C:\Users\ximeg\AppData\Local\Programs\Android Studio\jbr'
.\gradlew.bat :app:dependencies --configuration debugRuntimeClasspath --console=plain
```

Resultado: `BUILD SUCCESSFUL in 2m 23s`. Se extrajeron las coordenadas
`grupo:artefacto@versión` resueltas (incluyendo sustituciones `->`) y se
consultaron en OSV con ecosistema `Maven`.

- Paquetes únicos: **192**
- Respuestas OSV: **192**
- Hallazgos: **0**
- Evidencias:
  - `docs/QA_FINAL/evidence/gradle_dependencies_final.txt` (árbol completo)
  - `docs/QA_FINAL/evidence/gradle_maven_packages_final.txt` (coordenadas)
  - `docs/QA_FINAL/evidence/osv_gradle_findings_final.json`

La consulta de revalidación sobre la lista previa de 98 paquetes también
devolvió 0 hallazgos (`osv_gradle_findings_recheck.json`). La lista nueva es más
amplia porque el árbol Gradle actual incluye dependencias resueltas y de
depuración que el listado anterior no contenía.

## 4. Bibliotecas nativas

Inventario del APK debug auditado
(`build/app/outputs/flutter-apk/app-debug.apk`):

| Biblioteca | ABIs | Origen |
|---|---|---|
| `libflutter.so` | arm64-v8a, armeabi-v7a, x86_64 | Motor Flutter |
| `libdartjni.so` | arm64-v8a, armeabi-v7a, x86_64 | Paquete `jni` |
| `libdatastore_shared_counter.so` | arm64-v8a, armeabi-v7a, x86_64 | AndroidX DataStore |
| `libVkLayer_khronos_validation.so` | arm64-v8a | Capa de validación Vulkan, solo build debug |

**Limitación:** OSV no ofrece un ecosistema genérico para `.so` de Android y no
se generó un SBOM del APK/AAB release. Por tanto, **no se declara que las
bibliotecas nativas estén libres de vulnerabilidades**; solo se inventariaron.
La capa Vulkan de validación no debería formar parte de un release; debe
confirmarse en el AAB firmado cuando exista.

## 5. Dependencias desactualizadas

`flutter pub get` reportó 19 paquetes con versiones más nuevas incompatibles con
las restricciones actuales, entre ellos `flutter_map 8.3.2 -> 8.4.0`,
`cupertino_icons 1.0.9 -> 2.0.0`, `flutter_lints 3.0.2 -> 6.0.0` y varias
transitivas. **Ninguna tiene un CVE reportado en OSV para la versión actual.**

No se actualizaron dependencias en esta fase: no hay hallazgo de seguridad que
lo justifique y hacerlo exige una regresión visual/funcional del mapa y la UI.
Se recomienda una tarea separada y controlada.

## 6. Limitaciones

1. OSV cubre vulnerabilidades publicadas, no revisión de código ni licencias.
2. El análisis Gradle se hizo sobre `debugRuntimeClasspath`; no se generó un
   `gradle.lockfile` ni se escaneó `releaseRuntimeClasspath`.
3. No hay SBOM del APK/AAB release ni de las librerías nativas.
4. No se escaneó la imagen del sistema Android ni el SDK/NDK.
5. El delta de `pubspec.lock` debe revisarse y decidirse antes de un commit.

## 7. Conclusión

- **Pub:** 99/99, 0 vulnerabilidades → APROBADO para el lock actual.
- **Gradle/Maven:** 192/192, 0 vulnerabilidades → APROBADO para la configuración
  depurada.
- **Nativas:** sin verificación CVE → PENDIENTE.

El área de dependencias queda **PARCIAL**, no certificada de forma absoluta.
