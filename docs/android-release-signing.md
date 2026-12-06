# Firma Release de Android y generación automatizada del AAB

> Documento operativo. No contiene contraseñas, keystores ni credenciales.
> Aplica a BusTrack Mobile (`com.bustrackapp`) sobre Flutter + Android Gradle.

## 1. Estado actual del proyecto

| Elemento | Valor |
| --- | --- |
| Flutter | stable (probado con 3.47.8) |
| Dart | 3.13.7 |
| Java | 17 (Temurin CI) / 21 (JBR de Android Studio local) |
| Gradle | 9.5.0 (`android/gradle/wrapper/gradle-wrapper.properties`) |
| Android Gradle Plugin | 9.3.1 (`android/settings.gradle.kts`) |
| Kotlin | 2.4.20 (Kotlin Gradle Plugin aplicado en `android/settings.gradle.kts`) |
| DSL Gradle | Kotlin (`build.gradle.kts`) |
| `applicationId` / `namespace` | `com.bustrackapp` |
| Ruta del proyecto Flutter | raíz del repositorio (`pubspec.yaml`) |
| Proyecto Android | `android/` |
| Salida del AAB | `build/app/outputs/bundle/release/app-release.aab` |

La firma Release se toma de una **Upload Key** externa al repositorio. El modo Debug
conserva la firma de depuración por defecto de Android.

### 1.1 Mapa del repositorio (evita abrir el proyecto equivocado)

- **Proyecto Flutter real:** raíz del repositorio (`pubspec.yaml`, `lib/`).
- **Módulo Android real:** `android/`. Ese es el directorio que se abre como proyecto
  Gradle en Android Studio cuando se compila de forma nativa.
- **Legado Kotlin (solo referencia de migración):** `app/`, `settings.gradle.kts`,
  `build.gradle.kts`, `gradlew`, `gradlew.bat`, `gradle/`, `detekt.yml` y
  `gradle.properties` de la raíz. **No se compila** y no genera el APK/AAB: no lo abras
  como proyecto Android ni lo uses para firmar. Su contenido se conserva por la spec
  `specs/03-migracion-de-kotlin-a-flutter/`.
- **No editar `android/local.properties`:** lo regenera Flutter en cada build
  (`flutter.sdk`, `sdk.dir`, `flutter.versionName`, `flutter.versionCode`).

> Nota de Kotlin integrado: `android/gradle.properties` mantiene
> `android.builtInKotlin=false` a propósito. El Kotlin integrado de AGP 9.3.1 incluye
> Kotlin 2.2.10, inferior al mínimo de Flutter 3.47.8 (2.2.20), por lo que la app usa el
> Kotlin Gradle Plugin 2.4.20. Revisar esta decisión al subir AGP o Flutter.

## 2. Upload Key vs. Play App Signing

- **Upload Key**: clave privada con la que tú firmas el AAB antes de subirlo a Google Play.
  Debe conservarse siempre; Google la usa para autenticar que el paquete proviene de ti.
- **App Signing Key (Play App Signing)**: clave que administra Google Play y con la que se
  firma la app que reciben los dispositivos. No necesitas poseerla ni subirla.

No confundir ambas. Este repositorio solo configura la **Upload Key**. La firma de
distribución la administra Google Play.

## 3. Crear la Upload Keystore (solo una vez, local)

Requisitos: JDK 17 (`keytool` disponible) y una contraseña robusta guardada en un gestor
de secretos.

```bash
keytool -genkeypair \
  -alias upload \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -storetype JKS \
  -keystore upload-keystore.jks \
  -dname "CN=BusTrack Upload, O=BusTrack, C=MX"
```

- Guarda el archivo `.jks` **fuera del repositorio** (por ejemplo, en un almacenamiento
  cifrado y con copia de respaldo).
- Usa la misma contraseña para `storepass` y `keypass` o define dos distintas; ambas se
  registran como secretos independientes.
- No vuelvas a generar la clave para actualizaciones futuras: debe ser la misma.

## 4. Codificar la keystore en Base64

Linux/macOS:

```bash
base64 -w 0 upload-keystore.jks > upload-keystore.jks.base64
```

Si tu `base64` no soporta `-w 0`:

```bash
base64 upload-keystore.jks | tr -d '\n' > upload-keystore.jks.base64
```

PowerShell:

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("upload-keystore.jks")) |
  Set-Content -NoNewline "upload-keystore.jks.base64"
```

El archivo `.base64` también es un secreto: no lo subas al repositorio ni lo pegues en
issues, chats o logs.

## 5. Registrar los GitHub Secrets

En GitHub: `Settings → Secrets and variables → Actions → New repository secret`.

| Secret | Contenido |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Contenido completo del archivo `.jks` codificado en Base64 (una sola línea, sin saltos) |
| `ANDROID_KEYSTORE_PASSWORD` | Contraseña del keystore (`storepass`) |
| `ANDROID_KEY_PASSWORD` | Contraseña de la clave (`keypass`) |
| `ANDROID_KEY_ALIAS` | Alias de la clave (por ejemplo `upload`) |

El workflow `Build AAB` decodifica la keystore a `android/upload-keystore.jks`, crea
`android/key.properties` con permisos restringidos, compila y **elimina ambos archivos**
al finalizar, incluso si la compilación falla.

## 6. Ejecutar el workflow

1. Ve a `Actions → Build AAB`.
2. Pulsa `Run workflow` sobre la rama `main`.
3. También se ejecuta automáticamente en cada push a `main`.

Pasos que ejecuta:

1. `flutter doctor -v`
2. `flutter pub get`
3. `flutter analyze`
4. `flutter test`
5. Configuración de caché de Gradle (`gradle/actions/setup-gradle`).
6. Recuperación y validación de la keystore y el alias.
7. `flutter build appbundle --release` mediante `scripts/build_aab_with_retry.sh`.
8. Verificación de existencia del AAB.
9. `jarsigner -verify` y comparación de la huella SHA-256 del certificado del AAB con la
   de la Upload Key.
10. Publicación del artefacto.
11. Limpieza de credenciales temporales (`if: always()`).

Si falta un secret o la firma no coincide, el job falla y **no** publica el artefacto.

### Reintentos ante HTTP 429

El paso de compilación usa `scripts/build_aab_with_retry.sh`:

- Máximo 3 intentos, sin reintentos infinitos.
- Espera progresiva de 30 s y 60 s entre intentos.
- Solo reintenta errores transitorios de red o rate limiting (HTTP 429, timeouts,
  5xx de repositorios).
- Conserva la salida original de Gradle y no reintenta errores de firma,
  configuración o compilación.
- La caché oficial de Gradle reduce las descargas repetidas de Maven Central y
  Gradle Plugin Portal entre ejecuciones.

## 7. Descargar el AAB

1. Abre la ejecución del workflow en `Actions`.
2. En la sección `Artifacts`, descarga `app-release-aab-<número-de-ejecución>`.
3. Descomprime el artefacto: contiene `app-release.aab`.

Ruta interna generada: `build/app/outputs/bundle/release/app-release.aab`.

## 8. Comprobar la firma manualmente

```bash
jarsigner -verify -verbose -certs app-release.aab
```

Resultado esperado: `jar verified.` (puede advertir que el certificado es autofirmado,
lo cual es normal para una Upload Key).

Comparar la huella del certificado del AAB con la de la keystore:

```bash
keytool -printcert -jarfile app-release.aab
keytool -list -v -keystore upload-keystore.jks -alias upload
```

Los valores `SHA256` deben coincidir. No publiques las huellas ni capturas con datos
sensibles.

## 9. Compilación local (opcional)

Crea `android/key.properties` (ignorado por Git):

```properties
storeFile=/ruta/absoluta/a/upload-keystore.jks
storePassword=TU_PASSWORD
keyAlias=upload
keyPassword=TU_KEY_PASSWORD
```

Luego:

```bash
flutter build appbundle --release
```

También se aceptan las variables de entorno `ANDROID_KEYSTORE_PATH`,
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` y `ANDROID_KEY_PASSWORD`, que tienen
prioridad sobre `key.properties`.

Si se solicita una build Release sin firma válida, Gradle aborta con un mensaje explícito.

## 10. Respaldo y protección

- Guarda la `.jks` en al menos dos ubicaciones cifradas y controla el acceso.
- Registra las contraseñas y el alias en un gestor de secretos.
- No envíes la keystore por correo, chat ni la incluyas en imágenes.
- No uses la firma Debug para producción.
- Rota la clave solo si se ve comprometida; hacerlo tiene implicaciones en Play Console.

## 11. Si se pierde la Upload Key

1. Si **Play App Signing está habilitado**, solicita a Google Play Console el reinicio de
   la Upload Key (`App integrity → Upload key reset`) y sigue el procedimiento oficial.
2. Si **no** está habilitado y ya publicaste con esa clave, perderla impide actualizar la
   app; contacta al soporte de Google Play.
3. Genera una nueva keystore, actualiza los cuatro secrets y vuelve a ejecutar el workflow.

Nunca intentes subir un AAB firmado con otra clave sin completar el reinicio en Play Console.

## 12. Compatibilidad con Google Play

- `applicationId`: `com.bustrackapp` (estable, no cambiar).
- `versionCode` y `versionName` provienen de `pubspec.yaml` (`version: 1.1.4+11`).
  Incrementa `versionCode` en cada envío sin reiniciar la numeración.
- `minSdk`/`targetSdk` provienen de los valores de Flutter. `targetSdk` debe cumplir el
  nivel de API mínimo vigente exigido por Google Play; verifícalo antes de cada publicación.
- Entrega en formato Android App Bundle (`.aab`), no APK.

## 13. Intervención manual pendiente

- Crear la Upload Keystore (si aún no existe) y respaldarla.
- Registrar los cuatro GitHub Secrets.
- Ejecutar el workflow y confirmar que el artefacto descargado pasa `jarsigner -verify`
  antes de subirlo a Play Console.

## 14. Estado verificado en este repositorio

- `applicationId` y `namespace` se mantienen en `com.bustrackapp`.
- `android/app/build.gradle.kts` lee la firma desde variables de entorno
  (`ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`,
  `ANDROID_KEY_PASSWORD`) o desde `android/key.properties` (no versionado).
- Si se solicita una tarea `release` sin firma válida, Gradle aborta con un
  mensaje explícito antes de compilar.
- **Firma local configurada:** se creó una Upload Key fuera del repositorio
  (`D:\bustrack-keys\bustrack-upload.jks`, alias `bustrack`) y `android/key.properties`
  (gitignored) apunta a ella. La contraseña **no** se documenta aquí.
- **AAB release verificado localmente:** `flutter build appbundle --release` generó
  `build/app/outputs/bundle/release/app-release.aab` (53.3 MB, versión `1.1.4+11`) y
  `jarsigner -verify` terminó con código 0 (certificado `CN=XimenaGarcia, OU=BusTrack,
  O=BusTrack, L=Tula, ST=Hidalgo, C=MX`).
- **cmdline-tools instalado:** se añadió `cmdline-tools/latest` al Android SDK para que
  Flutter pueda verificar el stripping de símbolos del AAB (`apkanalyzer`).
- Build Debug verificado: `flutter build apk --debug` genera
  `build/app/outputs/flutter-apk/app-debug.apk`.
- Pendiente para CI/Play: registrar los cuatro GitHub Secrets y respaldar la keystore.

