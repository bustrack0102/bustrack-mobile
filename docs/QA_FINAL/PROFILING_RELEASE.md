# Profiling Release — BusTrack Mobile

- **Fecha:** 2026-12-03
- **Versión:** `1.1.3+9`
- **Commit actual:** `68e5d77` (base de auditoría `c7a1b3b`)
- **Entorno:** Windows, Flutter 3.47.8 / Dart 3.13.7, Android Studio JBR
- **Estado global:** **BLOQUEADO** para profiling `release` real

## 1. Resultado de esta sesión

El profiling de una compilación **Release firmada** no pudo ejecutarse porque no
existe una firma legítima configurada:

| Requisito | Estado |
|---|---|
| `android/key.properties` | No existe |
| Keystore `.jks` / `.keystore` | No encontrado en el repositorio ni en el entorno |
| Variables `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | Ausentes |
| APK/AAB release firmado | No generado |

Se ejecutaron los comandos de compilación para verificar el guard de firma:

```text
flutter build apk --release       -> BUILD FAILED (APK_EXIT=1)
flutter build appbundle --release -> BUILD FAILED (AAB_EXIT=1)
```

Ambos fallan en `android/app/build.gradle.kts:40` con el mensaje:

```text
Firma Release incompleta. Define ANDROID_KEYSTORE_PATH,
ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS y ANDROID_KEY_PASSWORD,
o crea android/key.properties con storeFile, storePassword, keyAlias y
keyPassword apuntando a una upload keystore existente.
```

El guard **no se desactivó** y **no se fabricó ningún keystore**. Evidencia:
`docs/QA_FINAL/evidence/release_guard_final.txt`.

## 2. Mediciones disponibles (no release)

Las siguientes cifras se conservan de la segunda auditoría y corresponden a
builds `debug`/`profile`, no a `release`:

| Escenario | Build | Dispositivo | Resultado |
|---|---|---|---|
| Arranque en frío | debug | API 34 | `Status: timeout`, `WaitTime 12605 ms` |
| Resume desde background | debug | API 34 | `Status: ok`, `HOT`, `TotalTime 899 ms` |
| Force-stop + relanzamiento | debug | API 34 | `Status: timeout`, `WaitTime 11055 ms` |
| Arranque en frío | debug | API 35 | `Status: timeout`, `WaitTime 17665 ms` |
| Resume desde background | debug | API 35 | `Status: ok`, `HOT`, `TotalTime 920 ms` |
| Force-stop + relanzamiento | debug | API 35 | `Status: ok`, `COLD`, `TotalTime 11480 ms` |
| Memoria tras recorrido | debug | API 34 | PSS 352,793 KB |
| Memoria tras recorrido | debug | API 35 | PSS 308,707 KB |
| Arranque en frío | profile | API 37 (Pixel 8) | PSS 111,109 KB |
| En caliente | profile | API 37 (Pixel 8) | PSS 110,058 KB |

Advertencia metodológica: las mediciones se hicieron sobre emuladores con
SwiftShader, con builds `debug`/`profile`. **No representan un dispositivo
físico ni una compilación release.** No se declara rendimiento de producción
aprobado.

## 3. Impacto

Sin APK/AAB release firmado no es posible:

1. Medir arranque en frío real con R8/minificación y `mapping.txt`.
2. Medir memoria, jank y estabilidad con el artefacto que se publicaría.
3. Verificar que R8 no elimina clases necesarias en runtime.
4. Comparar el rendimiento contra los objetivos de producto.

## 4. Procedimiento seguro para desbloquear

1. Obtener la **upload keystore legítima** de BusTrack (nunca una generada para
   la auditoría).
2. Configurarla fuera del repositorio:
   - `android/key.properties` local ignorado por Git, o
   - variables `ANDROID_KEY*` en el runner.
3. Verificar que `flutter build apk --release` y
   `flutter build appbundle --release` terminen con `BUILD SUCCESSFUL`.
4. Instalar el release en un dispositivo físico de gama media y en un emulador
   API 34/35.
5. Medir con `adb shell am start -W`, `dumpsys meminfo` y DevTools/Frame
   Timing; conservar `mapping.txt` para simbolizar fallos.
6. Registrar dispositivo, build, fecha y comandos exactos.

## 5. Conclusión

**Profiling release: BLOQUEADO.** No se ejecutó ni se aprueba. Las cifras
`debug`/`profile` son únicamente informativas y no sustituyen la medición
release.
