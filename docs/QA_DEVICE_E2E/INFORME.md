# Pruebas e2e y automatización de UI en dispositivo físico

- **Fecha:** 2026-12-04
- **Dispositivo:** OPPO A5 Pro `CPH2711`, Android 16 (API 36), 720 × 1604, conexión USB.
- **Herramientas:** Flutter 3.47.8 / Dart 3.13.7, `flutter test`, ADB 36, `uiautomator`.
- **Alcance:** ejecución de la suite E2E existente, corrección de su aislamiento y
  automatización de UI por ADB con capturas de pantalla.
- **Resultado global:** **APROBADO** para los flujos automatizados ejecutados.

## 1. Suite E2E en el dispositivo

| Elemento | Resultado |
|---|---|
| Comando | `flutter test integration_test/app_e2e_test.dart -d 2d26c092` |
| Escenarios | **9/9 aprobados** |
| Evidencia | `evidence/flutter_test_device_run2.txt` |

Escenarios cubiertos: arranque en Splash, navegación a Login, Login → Registro,
Login → Recuperación de contraseña, validación de envío vacío, configuración de
`ApiConfig`, persistencia/limpieza de tokens y dos flujos de navegación.

### Incidencia encontrada y corregida

La primera corrida falló 1/9 y dejó 5 escenarios sin completar
(`evidence/flutter_test_device_run1.txt`). Causa raíz: la app conservaba tokens
en almacenamiento seguro de una ejecución anterior, por lo que «Comenzar»
abría `MainShellScreen` en lugar de `LoginScreen`. Además, la lectura de sesión
es asíncrona y la prueba no esperaba de forma determinista.

Correcciones en `integration_test/app_e2e_test.dart`:

1. `setUp`/`tearDown` que limpian la sesión segura antes y después de cada
   escenario.
2. Helper `_tapStartAndWaitLogin` que espera la navegación asíncrona en lugar de
   confiar en un único `pumpAndSettle`.

## 2. Validación local

| Comando | Resultado |
|---|---|
| `dart format integration_test/app_e2e_test.dart` | 0 cambios |
| `flutter analyze` | Sin incidencias |
| `flutter test` | **388/388 aprobadas** (`evidence/flutter_unit_tests.txt`) |

## 3. Automatización de UI por ADB

La app se compiló con `flutter build apk --debug --target lib/main.dart` y se
instaló en el dispositivo. Cada paso se ejecutó con `adb shell input tap`,
verificando el estado con el árbol de accesibilidad (`uiautomator dump`) y una
captura de pantalla.

| Paso | Acción | Evidencia | Resultado |
|---|---|---|---|
| 1 | Abrir app | `04_splash_retry.png` | Splash con «Comenzar» |
| 2 | Pulsar «Comenzar» | `05_login.png` | Login con campos y botón «Ingresar» |
| 3 | Enviar vacío | `06_login_validation.png` | Mensajes «Ingresa tu correo/contraseña»; no cierra la app |
| 4 | Pulsar «Regístrate aquí» | `07_register.png` | Formulario «Crear Cuenta» completo |
| 5 | Volver y pulsar «¿Olvidaste tu contraseña?» | `08_forgot.png` | Pantalla de recuperación |
| 6 | Entrar a Modo Demo | `09_demo_shell.png` | Shell demo con 4 pestañas |
| 7 | Pestaña Mapa | `10_demo_map.png` | Mapa con teselas, ruta L-01 y 6 paradas |
| 8 | Pestaña Comparar | `11_demo_compare.png` | Comparativa L-01/H-01 con costo y tiempo |
| 9 | Pestaña Perfil | `12_demo_profile.png` | Perfil demostrativo de solo lectura |
| 10 | Asistente IA | `13_ai_assistant.png` | Diálogo de recomendación |
| 11 | Generar recomendación | `14_ai_result.png` | Recomendación H-01 con costo y tiempo |

Los árboles de UI (`ui_*.xml`) confirman que las pantallas y textos esperados
estuvieron presentes; las capturas confirman el renderizado visual.

## 4. Incidencias documentadas

- **`01_splash.png`**: el lanzador de OPPO interceptó la apertura con su
  pantalla de «prueba de seguridad». Se evitó lanzando la actividad con
  `am start -n com.bustrackapp/.MainActivity`.
- **`02_after_load.png` y `03_app_splash.png`**: splash nativo. El primer APK
  instalado era el artefacto de `flutter test integration_test`, cuyo entrypoint
  es la propia prueba y queda esperando al runner. Se resolvió compilando un
  APK normal con `--target lib/main.dart`.
- **`04_splash_retry.png`** es el splash real de la app.
- No se modificaron datos de usuario ni se crearon cuentas. El modo Demo es
  local y no consume APIs.

## 5. Limitaciones

- No hay AVD ni imágenes de sistema instaladas en el equipo; la ejecución se
  hizo en el dispositivo físico conectado por USB, que se desconectó una vez y
  se reconectó.
- El E2E de autenticación real y FCM sigue bloqueado por falta de entorno de
  pruebas, cuenta autorizada y configuración Firebase de pruebas, según
  `docs/QA_AUDIT_SECOND/E2E_RESULTS.md`.
- No se hizo commit ni push.
