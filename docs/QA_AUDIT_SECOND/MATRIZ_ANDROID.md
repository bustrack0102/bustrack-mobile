# Matriz de pruebas Android 14 / Android 15

- **Dispositivos:** emuladores `Bustrack_API34` (Android 14, API 34) y
  `Bustrack_API35` (Android 15, API 35), 1080×2400.
- **APK:** `build/app/outputs/flutter-apk/app-debug.apk` (`1.1.3+9`).
- **Fecha:** 2026-12-03.
- **Regla:** un escenario bloqueado no se cuenta como aprobado.

## Leyenda

| Estado | Significado |
|---|---|
| APROBADO | Ejecutado y verificado con captura/UI dump/log. |
| PARCIAL | Se verificó una parte; el resto depende de otro entorno. |
| BLOQUEADO | No ejecutable por falta de red, firma, credenciales o proyecto autorizado. |

## Matriz de 22 escenarios

| # | Escenario | API 34 | Evidencia API 34 | API 35 | Evidencia / nota API 35 |
|---|---|---|---|---|---|
| 1 | Instalación limpia y arranque | APROBADO | `01_splash.png`, `02_splash.png` | APROBADO | `01_splash.png` |
| 2 | Splash → login (Comenzar) | APROBADO | `03_login.png` | APROBADO | `02_login.png` |
| 3 | Render de login y textos PROD-01/PROD-02 | APROBADO | `03_login.png`, `03_login_ui.xml` | APROBADO | `02_login.png` |
| 4 | Validación de campos vacíos | APROBADO | `04_login_validation.png` | APROBADO | `03_login_validation.png` |
| 5 | Credenciales inválidas contra API real (401) | APROBADO | `07_*`, `08_*`, `11_login_invalid_final.png` | BLOQUEADO | Sin NAT/DNS saliente; no se alcanzó la API |
| 6 | Login sin conectividad (modo avión) | APROBADO | `25_offline_login_error.png` | APROBADO* | `04c_login_invalid_api.png` (error de red real por caída de DNS) |
| 7 | Recuperación tras reconectar | APROBADO | `26_connectivity_recovered.png` | BLOQUEADO | Sin conectividad del emulador |
| 8 | Recuperar contraseña: pantalla y validación | APROBADO | `12_forgot_password.png`, `13_forgot_validation.png` | BLOQUEADO | No se alcanzó a navegar con red estable |
| 9 | Registro: formulario y validación | APROBADO | `14_register.png`, `15_register_validation.png` | BLOQUEADO | — |
| 10 | Política de privacidad (PROD-03) | APROBADO | `16_privacy_modal.png`, `16_privacy_modal_ui.xml` | BLOQUEADO | — |
| 11 | Aceptar consentimiento y entrar a demo | APROBADO | `17_register_after_accept.png`, `18_demo_home.png` | BLOQUEADO | — |
| 12 | Demo: home | APROBADO | `18_demo_home.png` | BLOQUEADO | — |
| 13 | Demo: mapa OSM, geometría y marcadores | APROBADO | `19_demo_map.png` | BLOQUEADO | — |
| 14 | Demo: comparación de rutas | APROBADO | `20_demo_compare.png` | BLOQUEADO | — |
| 15 | Demo: perfil | APROBADO | `21_demo_profile.png` | BLOQUEADO | — |
| 16 | Rotación de pantalla | APROBADO | `22_landscape_map.png` | BLOQUEADO | — |
| 17 | Background / resume | APROBADO | `23_resume_from_background.png` (HOT 1993 ms) | BLOQUEADO | — |
| 18 | Force-stop y relanzamiento | APROBADO | `27_relaunch_after_close.png` | BLOQUEADO | — |
| 19 | Permisos de ubicación/notificaciones en runtime | BLOQUEADO | Manifest declarado; `granted=false` | BLOQUEADO | Mismo estado |
| 20 | Sesión autenticada y rutas/geometría reales | BLOQUEADO | Requiere credenciales | BLOQUEADO | Requiere credenciales |
| 21 | Registro real de usuario | BLOQUEADO | Requiere entorno autorizado | BLOQUEADO | Requiere entorno autorizado |
| 22 | Push FCM (recepción) | BLOQUEADO | Requiere proyecto Firebase de pruebas | BLOQUEADO | Requiere proyecto Firebase de pruebas |

\* El escenario 6 de API 35 se aprobó como **manejo de error de red**, no como
validación de credenciales: el emulador no tenía salida a Internet y la app
mostró el diálogo de error correspondiente.

## Resultado agregado

| Versión | Aprobados | Parciales | Bloqueados |
|---|---|---|---|
| Android 14 (API 34) | 18 | 0 | 4 |
| Android 15 (API 35) | 5 | 0 | 17 |

## Verificación transversal de estabilidad

- **API 34:** `adb logcat -d` filtrado por `FATAL EXCEPTION` y
  `ANR in com.bustrackapp` sin coincidencias. Evidencia:
  `evidence/api34/logcat_fatal_anr_scan.txt`.
- **API 35:** no se ejecutó el ciclo completo; el filtro de logcat queda
  pendiente para la repetición.

## Motivo del bloqueo de API 35

Tras reiniciar el AVD, el guest mantuvo `DnsAddresses: /10.0.2.3` y no alcanzó
`1.1.1.1:443` ni el host de Azure Container Apps. Se probó:

- reinicio con `-dns-server 8.8.8.8,1.1.1.1`;
- `svc wifi disable/enable`;
- `settings put global private_dns_mode off`;
- `adb root` y pruebas de `ndc` (no soportado en la imagen).

El fallo persistió. Es un problema del NAT/DNS del emulador en este equipo, no
un fallo reproducido de la app.

## Repetición pendiente

Para completar API 35 se requiere un emulador con salida a Internet verificada
(`adb shell ping -c 1 google.com` y `nc -z 1.1.1.1 443`) y repetir los
escenarios 5, 7–18. Los escenarios 19–22 siguen requiriendo credenciales,
proyecto Firebase y entorno autorizado.

---

## Actualización de cierre — 2026-12-03

### Corrección del diagnóstico API 35

La pérdida de conectividad **no se reprodujo** en esta fase. Evidencia medida:

| Prueba desde el invitado | Resultado |
|---|---|
| `ip addr show wlan0` | `10.0.2.16/24`, DNS `10.0.2.3`, gateway `10.0.2.2` |
| `ping -c 1 google.com` | Resuelve, ICMP 100 % pérdida (filtrado) |
| `nc -z -w 8 1.1.1.1 443` | código 0 |
| `nc -z -w 8 www.google.com 443` | código 0 |
| `nc -z -w 10 <api-azure> 443` | timeout |
| Host → `https://www.google.com` | HTTP 200 |
| Host → `64.236.173.106:443` | TCP falla / ping timeout |

El invitado tiene salida TCP/HTTPS real. El único destino inalcanzable es el
endpoint de Azure Container Apps, igual que desde el host. Los `ping` fallidos
no demuestran falta de red porque ICMP está filtrado.

### Matriz API 35 re-ejecutada

| # | Escenario | API 35 final | Evidencia |
|---|---|---|---|
| 1 | Instalación limpia y arranque | APROBADO | `api35_final/01_install_splash.png` |
| 2 | Splash → login | APROBADO | `03_login.png` |
| 3 | Render login PROD-01/PROD-02 | APROBADO | `03_login.png` |
| 4 | Validación de campos vacíos | APROBADO | `04_login_empty_validation.png` |
| 5 | Credenciales inválidas contra API real (401) | BLOQUEADO | API Azure inaccesible |
| 6 | Login sin conectividad (modo avión) | APROBADO | `25_offline_login.png` |
| 7 | Recuperación tras reconectar | PARCIAL | `26_connectivity_restored_retry.png` (red restaurada; API sigue inaccesible) |
| 8 | Recuperar contraseña y validación | APROBADO | `06`–`08` |
| 9 | Registro y validación | APROBADO | `09`, `10` |
| 10 | Política de privacidad (PROD-03) | APROBADO | `11`, `12` |
| 11 | Consentimiento → demo | APROBADO | `13`, `14` |
| 12 | Demo: home | APROBADO | `15_demo_home.png` |
| 13 | Demo: mapa, geometría y marcadores | APROBADO | `16_demo_map.png` |
| 14 | Demo: comparación | APROBADO | `17_demo_compare.png` |
| 15 | Demo: perfil | APROBADO | `18_demo_profile.png` |
| 16 | Rotación | APROBADO | `22_landscape.png` |
| 17 | Background / resume | APROBADO | `23_resume_background.png` (`HOT 920 ms`) |
| 18 | Force-stop y relanzamiento | APROBADO | `24_relaunch.png` (`COLD 11480 ms`) |
| 19 | Permisos runtime ubicación/notificaciones | BLOQUEADO | Declarados, `granted=false` |
| 20 | Sesión autenticada y rutas reales | BLOQUEADO | API inaccesible + sin credenciales |
| 21 | Registro real de usuario | BLOQUEADO | Sin entorno autorizado |
| 22 | Push FCM | BLOQUEADO | Sin proyecto Firebase de pruebas |

Además se verificaron en API 35 el asistente IA (`19`–`20`), el detalle de ruta
con paradas y geometría (`21`) y el escaneo de logcat
(`logcat_fatal_anr_scan.txt`) sin FATAL/ANR.

### Resultado agregado final

| Versión | Aprobados | Parciales | Bloqueados |
|---|---|---|---|
| Android 14 (API 34) | 18 | 0 | 4 |
| Android 15 (API 35) | 16 | 1 | 5 |

### Verificación transversal final

- **API 34:** cold `WaitTime 12605 ms`, force-stop `11055 ms`, resume
  `HOT 899 ms`, PSS 352,793 KB, logcat sin FATAL/ANR.
- **API 35:** cold `TotalTime 11480 ms`, resume `HOT 920 ms`, PSS 308,707 KB,
  logcat sin FATAL/ANR.
- El diálogo “System UI isn't responding” es del System UI del emulador, no de
  BusTrack.

### Qué falta exactamente

1. Endpoint de API alcanzable y credenciales válidas para escenarios 5, 20.
2. Entorno autorizado para registro real (21).
3. Proyecto Firebase de pruebas + `google-services.json`/`--dart-define` (22).
4. Conceder permisos en runtime para validar 19.
5. Keystore legítimo para release y profiling release.
