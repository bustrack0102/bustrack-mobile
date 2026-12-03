# Seguridad de dependencias

- **Fecha:** 2026-12-03
- **Fuente de verdad:** `pubspec.lock` del commit auditado `c7a1b3b`.
- **Escáner:** OSV (`https://api.osv.dev/v1/querybatch`), ecosistema `Pub`.
- **Paquetes analizados:** 100 paquetes `hosted`.

## 1. Resultado del escaneo OSV

| Métrica | Valor |
|---|---|
| Paquetes hosted enviados | 100 |
| Vulnerabilidades conocidas | **0** |
| Paquetes afectados | 0 |

Evidencias generadas en esta auditoría:

- `osv_scan_packages.txt` — lista `paquete@versión` consultada.
- `osv_raw_findings.json` — respuesta cruda de la API de OSV.
- Script reproducible: `tool/osv_scan.ps1`.

Comando conceptual:

```powershell
powershell -ExecutionPolicy Bypass -File tool/osv_scan.ps1
```

El script lee `pubspec.lock`, envía únicamente paquetes `source: hosted` a OSV
y reporta `FINDINGS`. En la corrida final: `PACKAGES=100`, `FINDINGS=0`.

## 2. Dependencias desactualizadas

`flutter pub outdated` reportó versiones más nuevas para:

| Paquete | Actual | Última | Tipo |
|---|---|---|---|
| `cupertino_icons` | 1.0.9 | 2.0.0 | directa |
| `flutter_map` | 8.3.2 | 8.4.0 | directa |
| `flutter_lints` | 3.0.2 | 6.0.0 | dev |
| `archive` | 4.6.0 | 4.7.1 | transitiva |
| `code_assets` | 1.2.1 | 2.2.0 | transitiva |
| `dbus` | 0.7.15 | 0.8.1 | transitiva |
| `geolocator_apple` | 2.4.3 | 2.4.4 | transitiva |
| `gsettings` | 0.2.8 | 0.2.9 | transitiva |
| `hooks` | 2.0.2 | 2.2.0 | transitiva |
| `jni` | 1.1.2 | 1.2.1 | transitiva |
| `jni_flutter` | 1.0.4+1 | 1.1.0 | transitiva |
| `material_color_utilities` | 0.13.0 | 0.13.1 | transitiva |
| `objective_c` | 9.5.0 | 9.6.4 | transitiva |
| `petitparser` | 7.0.2 | 7.2.0 | transitiva |
| `proj4dart` | ver salida | ver salida | transitiva |

Notas:

- `cupertino_icons`, `dbus`, `gsettings` y `material_color_utilities` no son
  resolubles a la última sin cambiar restricciones del proyecto.
- Varias actualizaciones son de plataformas no objetivo (iOS/macOS:
  `geolocator_apple`, `objective_c`).
- **Ninguna de estas versiones tiene una vulnerabilidad reportada en OSV.**

## 3. Decisión

No se actualizaron dependencias en esta auditoría:

1. No hay CVE que lo justifique.
2. `flutter_map` y `cupertino_icons` son dependencias directas con impacto en
   UI/mapas; actualizarlas exige regresión visual y funcional.
3. Cambiar restricciones de transitivas puede alterar la resolución completa y
   el lockfile, sin beneficio de seguridad demostrado.

## 4. Plan recomendado

1. Abrir una tarea separada de actualización controlada.
2. Actualizar primero las transitivas sin cambio de major.
3. Ejecutar `flutter pub get`, `flutter analyze`, `flutter test --coverage` y
   repetir OSV tras cada lote.
4. Actualizar `flutter_map`/`cupertino_icons` con regresión de mapa y UI.
5. No suprimir ni ocultar hallazgos del escáner.

## 5. Limitaciones

- OSV cubre vulnerabilidades publicadas; no sustituye una revisión de código ni
  un análisis de licencias.
- El escaneo se hizo sobre `pubspec.lock` (incluye transitivas resueltas), no
  sobre un SBOM de artefactos nativos Android.

---

## 6. Revisión de cierre — 2026-12-03

### 6.1 Revalidación

- `git status pubspec.lock pubspec.yaml` sin cambios: el lockfile auditado sigue
  siendo el mismo.
- `osv_scan_packages.txt` → 100 paquetes.
- `osv_raw_findings.json` → 100 entradas, 0 vulnerabilidades.
- `flutter pub get` resolvió sin errores; no se actualizaron dependencias.

| Métrica | Valor |
|---|---|
| Paquetes enviados | 100 |
| Resultados recibidos | 100 |
| Vulnerabilidades | 0 |
| Paquetes afectados | 0 |

### 6.2 Cobertura del escaneo por ecosistema

| Ecosistema | ¿Cubierto por este OSV? | Nota |
|---|---|---|
| Dart/Flutter (`pubspec.lock`) | Sí | 100 paquetes hosted |
| Gradle/Android (`build.gradle.kts`, catálogo de versiones) | No | Requiere OSV/Gradle o Dependabot aparte |
| Librerías nativas (.so, NDK) | No | Requiere SBOM/escaneo de artefactos |
| SDK/imagen del sistema Android | No | Fuera del alcance del proyecto |

**No se declara seguridad absoluta con 0 resultados.** El cero aplica sólo a los
100 paquetes Pub consultados. Las dependencias Gradle y nativas quedan como
riesgo no verificado en esta fase, no como “sin vulnerabilidades”.

### 6.3 Recomendación inmediata

1. Añadir un escaneo Gradle (p. ej. OSV-Scanner sobre `gradle.lockfile` o
   Dependency-Check) en una tarea separada.
2. Generar SBOM del APK/AAB release cuando exista firma.
3. Repetir OSV Pub en cada cambio de `pubspec.lock`.
