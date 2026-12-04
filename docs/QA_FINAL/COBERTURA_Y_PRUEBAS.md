# Cobertura y pruebas — BusTrack Mobile

- **Fecha:** 2026-12-03
- **Versión:** `1.1.3+9`
- **Commit actual:** `68e5d77` (base de auditoría `c7a1b3b`)
- **Entorno:** Windows, Flutter 3.47.8 / Dart 3.13.7
- **Estado global:** **APROBADO** para la regresión automatizada ejecutada

## 1. Resultados de la regresión

| Comando | Resultado | Estado | Evidencia |
|---|---|---|---|
| `flutter pub get` | Dependencias resueltas | APROBADO | `evidence/flutter_pub_get_final.txt` |
| `dart format --output=none --set-exit-if-changed lib test` | 122 archivos, 0 cambiados | APROBADO | `evidence/dart_format_final.txt` |
| `flutter analyze` | **No issues found!** (6.4 s) | APROBADO | `evidence/flutter_analyze_final.txt` |
| `flutter test --coverage` | **184/184 pruebas aprobadas** | APROBADO | `evidence/flutter_test_coverage_final.txt` |
| Cobertura de líneas | **60.86 %** (LF 6071, LH 3695) | INFORMATIVO | `coverage/lcov.info` |

No hubo pruebas fallidas, omitidas ni canceladas en la corrida. La última línea
del log es `00:24 +184: All tests passed!` con `EXIT=0`.

## 2. Cobertura

| Métrica | Valor |
|---|---:|
| Líneas instrumentadas (LF) | 6071 |
| Líneas cubiertas (LH) | 3695 |
| Cobertura de líneas | **60.86 %** |
| Pruebas aprobadas | 184 |
| Pruebas fallidas | 0 |

La segunda auditoría reportó 60.85 % (LF 6071, LH 3694); la diferencia de
0.01 puntos corresponde a una línea cubierta adicional en esta corrida. No se
añadieron pruebas ni se modificó código de producción en esta sesión. La
cobertura de ramas no está agregada en `lcov.info` (BRF/BRH = 0).

Archivos críticos cubiertos según el reporte previo: `api_client` 100 %,
autenticación ~92–93 %, catálogo 90.7 %, discover 83.2 %, IA 71.7 %, admin
73.4 % y privacidad 97.8 %. Las pantallas que dependen de sesión real, permisos
del SO o tokens están reservadas para E2E autorizado.

## 3. Verificación de formato en todo el árbol

El comando exigido por `AGENTS.md` sobre todo el árbol:

```text
dart format --output=none --set-exit-if-changed .
```

**no pudo completarse** en este entorno. Dart terminó con
`PathNotFoundException` al intentar listar un directorio transformado obsoleto
de Gradle:

```text
build\firebase_core\.transforms\...\bundleLibRuntimeToDirDebug\...\*
(OS Error: El sistema no puede encontrar la ruta especificada, errno = 3)
```

No es un error de formato del código: es un residuo de `build/`. El alcance
`lib test`, que contiene el código fuente y las pruebas, sí se verificó:
**122 archivos, 0 cambios**. No se borró `build/` ni archivos no rastreados.

## 4. Pruebas que no se ejecutaron

| Prueba | Motivo | Estado |
|---|---|---|
| Android 14/15 en emulador o dispositivo | Sin AVDs, imágenes de sistema ni dispositivos | NO EJECUTADA |
| Autenticación E2E | Sin entorno/cuenta autorizada | BLOQUEADA |
| Push FCM E2E | Sin proyecto Firebase de pruebas | BLOQUEADO |
| Release APK/AAB | Sin keystore legítimo | BLOQUEADO |
| Profiling release | Sin release firmado | BLOQUEADO |
| Permisos runtime | No concedidos en los flujos | BLOQUEADO |

Estas pruebas **no se cuentan como aprobadas** por no ejecutarse.

## 5. Interpretación

- La calidad interna del código está verificada con análisis estático limpio,
  formato consistente en `lib/` y `test/`, y 184 pruebas aprobadas.
- La cobertura de 60.86 % es informativa; no mide por sí sola la calidad ni
  sustituye las pruebas E2E y de dispositivo.
- La regresión no detectó fallos en los flujos cubiertos por pruebas
  automatizadas. Los flujos autenticados, push, permisos y release siguen sin
  verificar.

## 6. Conclusión

**Regresión automatizada: APROBADA.** Cobertura: **60.86 %**. Las pruebas
obligatorias de dispositivo, E2E, release y profiling permanecen pendientes.
