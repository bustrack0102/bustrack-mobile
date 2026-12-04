# Matriz de compatibilidad Android — BusTrack Mobile

- **Fecha:** 2026-12-03
- **Versión auditada:** `1.1.3+9` (`versionName=1.1.3`, `versionCode=9`)
- **Paquete:** `com.bustrackapp`
- **Commit de referencia de la auditoría:** `c7a1b3b`
- **Commit actual del repositorio:** `68e5d77` (incluye las correcciones y evidencias de la segunda auditoría)
- **Dispositivos objetivo:** Android 14 (API 34) y Android 15 (API 35)
- **APK usado en las pruebas heredadas:** `app-debug.apk` (`1.1.3+9`)

> **Importante:** los resultados de la matriz de 22 escenarios que se muestran
> abajo provienen de la fase de cierre de la segunda auditoría y están
> respaldados por las capturas, UI dumps y logs de
> `docs/QA_AUDIT_SECOND/evidence/`. En esta sesión **no se volvieron a ejecutar**
> porque el equipo no tiene AVDs, imágenes de sistema ni dispositivos conectados.
> No se presentan como pruebas nuevas.

## 1. Disponibilidad del entorno en esta sesión

| Recurso | Estado | Evidencia |
|---|---|---|
| `adb devices` | Sin dispositivos | Lista vacía |
| AVDs (`emulator -list-avds`) | Ninguno | Lista vacía |
| Imágenes de sistema Android (`system-images`) | Ausentes | Directorio vacío |
| Emulador Android 14/API 34 | No disponible | No hay AVD ni imagen |
| Emulador Android 15/API 35 | No disponible | No hay AVD ni imagen |
| Dispositivo físico | No disponible | `adb devices` vacío |

Evidencia de estas comprobaciones:
`docs/QA_FINAL/evidence/android_environment_final.txt`.

Conclusión de entorno: **no fue posible re-ejecutar la matriz Android en esta
sesión**. Los resultados heredados se conservan y se etiquetan como tales.

## 2. Leyenda

| Estado | Significado |
|---|---|
| APROBADO | Ejecutado y verificado con captura, UI dump o log. |
| PARCIAL | Se verificó una parte; el resto depende de otro entorno. |
| BLOQUEADO | No ejecutable por falta de red, firma, credenciales, permisos o proyecto autorizado. |
| NO EJECUTADO | No se intentó en esta sesión; no equivale a aprobado. |

## 3. Matriz de 22 escenarios — resultados heredados

| # | Escenario | API 34 | Evidencia API 34 | API 35 | Evidencia / nota API 35 |
|---|---|---|---|---|---|
| 1 | Instalación limpia y arranque | APROBADO | `api34/01_splash.png`, `api34/02_splash.png` | APROBADO | `api35_final/01_install_splash.png` |
| 2 | Splash → login (Comenzar) | APROBADO | `api34/03_login.png` | APROBADO | `api35_final/03_login.png` |
| 3 | Render de login y textos PROD-01/PROD-02 | APROBADO | `api34/03_login.png`, `api34/03_login_ui.xml` | APROBADO | `api35_final/03_login.png` |
| 4 | Validación de campos vacíos | APROBADO | `api34/04_login_validation.png` | APROBADO | `api35_final/04_login_empty_validation.png` |
| 5 | Credenciales inválidas contra API real (401) | APROBADO | `api34/07_*`, `api34/08_*`, `api34/11_login_invalid_final.png` | BLOQUEADO | API Azure inaccesible durante la fase anterior |
| 6 | Login sin conectividad (modo avión) | APROBADO | `api34/25_offline_login_error.png` | APROBADO | `api35_final/25_offline_login.png` |
| 7 | Recuperación tras reconectar | APROBADO | `api34/26_connectivity_recovered.png` | PARCIAL | `api35_final/26_connectivity_restored_retry.png`; red restaurada, API inaccesible |
| 8 | Recuperar contraseña: pantalla y validación | APROBADO | `api34/12_forgot_password.png`, `api34/13_forgot_validation.png` | APROBADO | `api35_final/06`–`08` |
| 9 | Registro: formulario y validación | APROBADO | `api34/14_register.png`, `api34/15_register_validation.png` | APROBADO | `api35_final/09`, `10` |
| 10 | Política de privacidad (PROD-03) | APROBADO | `api34/16_privacy_modal.png`, `api34/16_privacy_modal_ui.xml` | APROBADO | `api35_final/11`, `12` |
| 11 | Aceptar consentimiento y entrar a demo | APROBADO | `api34/17_register_after_accept.png`, `api34/18_demo_home.png` | APROBADO | `api35_final/13`, `14` |
| 12 | Demo: home | APROBADO | `api34/18_demo_home.png` | APROBADO | `api35_final/15_demo_home.png` |
| 13 | Demo: mapa OSM, geometría y marcadores | APROBADO | `api34/19_demo_map.png` | APROBADO | `api35_final/16_demo_map.png` |
| 14 | Demo: comparación de rutas | APROBADO | `api34/20_demo_compare.png` | APROBADO | `api35_final/17_demo_compare.png` |
| 15 | Demo: perfil | APROBADO | `api34/21_demo_profile.png` | APROBADO | `api35_final/18_demo_profile.png` |
| 16 | Rotación de pantalla | APROBADO | `api34/22_landscape_map.png` | APROBADO | `api35_final/22_landscape.png` |
| 17 | Background / resume | APROBADO | `api34/23_resume_from_background.png` (HOT 1993 ms) | APROBADO | `api35_final/23_resume_background.png` (HOT 920 ms) |
| 18 | Force-stop y relanzamiento | APROBADO | `api34/27_relaunch_after_close.png` | APROBADO | `api35_final/24_relaunch.png` (COLD 11480 ms) |
| 19 | Permisos de ubicación/notificaciones en runtime | BLOQUEADO | Declarados en manifest; `granted=false` | BLOQUEADO | Declarados; `granted=false` |
| 20 | Sesión autenticada y rutas/geometría reales | BLOQUEADO | Requiere credenciales de prueba | BLOQUEADO | Requiere credenciales y API alcanzable |
| 21 | Registro real de usuario | BLOQUEADO | Requiere entorno autorizado | BLOQUEADO | Requiere entorno autorizado |
| 22 | Push FCM (recepción) | BLOQUEADO | Requiere proyecto Firebase de pruebas | BLOQUEADO | Requiere proyecto Firebase de pruebas |

## 4. Resultado agregado (heredado)

| Versión | Aprobados | Parciales | Bloqueados | Total |
|---|---:|---:|---:|---:|
| Android 14 (API 34) | 18 | 0 | 4 | 22 |
| Android 15 (API 35) | 16 | 1 | 5 | 22 |

Escenarios bloqueados en ambas versiones: 19, 20, 21 y 22. En API 35 se suma
el escenario 5 (bloqueado) y el 7 queda parcial.

## 5. Estabilidad observada en la evidencia heredada

| Verificación | API 34 | API 35 |
|---|---|---|
| `logcat` con `FATAL EXCEPTION` | Sin coincidencias | Sin coincidencias |
| `ANR in com.bustrackapp` | Sin coincidencias | Sin coincidencias |
| Arranque en frío (`am start -W`) | `timeout`, `WaitTime 12605 ms` | `timeout`, `WaitTime 17665 ms` |
| Force-stop / relanzamiento | `timeout`, `WaitTime 11055 ms` | `ok`, `COLD`, `TotalTime 11480 ms` |
| Resume desde background | `ok`, `HOT`, `TotalTime 899 ms` | `ok`, `HOT`, `TotalTime 920 ms` |
| PSS tras recorrido | 352,793 KB | 308,707 KB |

Los valores de arranque corresponden a emuladores con SwiftShader y build
`debug`; no son representativos de un dispositivo físico ni de un build
`release`.

## 6. Qué falta para completar 22/22

1. AVD o dispositivo con Android 14 y Android 15, con salida a Internet
   verificada.
2. Endpoint de API alcanzable desde el emulador/dispositivo.
3. Cuenta de prueba autorizada en un entorno no productivo.
4. Proyecto Firebase de pruebas y credenciales FCM inyectadas de forma segura.
5. Conceder permisos de ubicación y notificaciones en runtime para el escenario 19.
6. Repetir los escenarios 5, 7, 19–22 y registrar evidencia nueva.

## 7. Conclusión de la matriz

**No se alcanza 22/22 en ninguna versión.** El resultado consolidado es
**PARCIAL** y no permite declarar compatibilidad Android completamente
verificada. Los escenarios no ejecutados se mantienen como pendientes.
