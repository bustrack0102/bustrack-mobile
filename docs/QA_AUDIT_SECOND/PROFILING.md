# Profiling y rendimiento

- **Fecha:** 2026-12-03
- **Artefactos:** `app-debug.apk` (188,913,183 bytes) y `app-profile.apk`
  (78,361,247 bytes).
- **Emuladores:** `Bustrack_API34` (Android 14), `Bustrack_API35`
  (Android 15), `Pixel_8` (API 37).
- **GPU del emulador:** SwiftShader (`-gpu swiftshader_indirect`).

## 1. Advertencia metodológica

Todas las mediciones se hicieron sobre emuladores con renderizado por software
y builds `debug`/`profile`. **No son representativas de un dispositivo físico
ni de un build `release`.** No se generó un release real porque no existe firma
válida; no se fabricó ningún keystore.

## 2. Arranque en frío

| Versión | Build | Comando | Resultado |
|---|---|---|---|
| API 34 | debug | `am start -W` tras instalación limpia | `Status: timeout`, `WaitTime: 11524 ms` |
| API 34 | debug | `am start -W` tras force-stop | `Status: timeout` (sin `TotalTime`) |
| API 35 | debug | `am start -W` tras instalación limpia | `Status: timeout`, `WaitTime: 12790 ms` |
| API 34 | debug | relanzamiento con proceso vivo | `Status: ok`, `TotalTime: 10088 ms` |

El timeout de `am start -W` no equivale a cuelgue de la app: la pantalla de
splash se mostró y la actividad quedó en `topResumedActivity`. El coste se
atribuye a la emulación de CPU/GPU y al modo debug.

## 3. Resume desde background

- API 34: `LaunchState: HOT`, `TotalTime: 1993 ms`, con el mapa demo y su
  estado conservados (`evidence/api34/23_resume_from_background.png`).
- API 35: no medido (bloqueo de red).

## 4. Memoria

| Escenario | PSS |
|---|---|
| API 34 debug, recién arrancada | 179,989 KB |
| API 34 debug, tras recorrido completo | 270,761 KB |
| API 37 profile, arranque en frío | 111,109 KB |
| API 37 profile, en caliente | 110,058 KB |

El PSS de debug duplica aproximadamente al de `profile`, coherente con el
overhead del modo debug (asserts, service extensions, JIT). El build `profile`
se acerca más al comportamiento esperado de release, pero sigue siendo una
aproximación.

## 5. Rotación

- API 34: mapa demo en horizontal (`evidence/api34/22_landscape_map.png`);
  el estado del mapa se conserva al volver a vertical.
- Sin caídas ni recreaciones anómalas observadas.

## 6. Rendimiento de red

- El login contra la API real mostró esperas de decenas de segundos en el
  emulador, incluyendo timeouts de conexión cuando el host de Azure no
  respondía. Esto es una limitación del entorno, no una medición de latencia
  de la app.
- El manejo de error se verificó: diálogo de error y recuperación posterior.

## 7. Recomendaciones

1. Repetir el profiling con un APK `release` firmado en un dispositivo físico
   de gama media.
2. Medir arranque en frío con `adb shell am start -W` en release y comparar
   contra el objetivo de producto.
3. Instrumentar `FlutterFrameTiming`/DevTools en release para jank del mapa.
4. Repetir las pruebas de memoria con la misma sesión funcional usada en debug
   para comparar de forma equivalente.

---

## 8. Actualización de cierre — 2026-12-03

Se repitieron las mediciones sobre builds **debug** en ambos emuladores. No hubo
release firmado, por lo que **no se declara profiling release aprobado**.

### 8.1 Arranque

| Dispositivo | Escenario | Resultado |
|---|---|---|
| API 34 | instalación limpia + `am start -W` | `Status: timeout`, `WaitTime: 12605 ms` |
| API 34 | resume desde background | `Status: ok`, `HOT`, `TotalTime: 899 ms` |
| API 34 | force-stop + relanzamiento | `Status: timeout`, `WaitTime: 11055 ms` |
| API 35 | instalación limpia + `am start -W` | `Status: timeout`, `WaitTime: 17665 ms` |
| API 35 | resume desde background | `Status: ok`, `HOT`, `TotalTime: 920 ms` |
| API 35 | force-stop + relanzamiento | `Status: ok`, `COLD`, `TotalTime: 11480 ms` |

El `timeout` de `am start -W` en arranque en frío no equivale a cuelgue: la
actividad quedó en `topResumedActivity` y el splash se renderizó. Se atribuye a
la emulación con SwiftShader y al modo debug.

### 8.2 Memoria

| Dispositivo | Momento | PSS |
|---|---|---|
| API 34 debug | tras recorrido completo | 352,793 KB |
| API 35 debug | tras recorrido y reintento de red | 308,707 KB |

No se observó crecimiento sostenido durante la navegación demo. No se hicieron
mediciones de release ni de dispositivo físico.

### 8.3 Rotación y ciclo de vida

- API 35 soportó rotación a horizontal y regreso a vertical conservando el
  estado del mapa (`22_landscape.png`).
- Background/resume y force-stop/relanzamiento funcionaron sin FATAL/ANR en
  ambos emuladores.
- Logcat filtrado sin `FATAL EXCEPTION` ni `ANR in com.bustrackapp`.

### 8.4 Limitación vigente

El profiling release real sigue **BLOQUEADO**: `flutter build apk --release`
falla por firma incompleta y no se fabricó ningún keystore. Las cifras debug no
son representativas de producción.
