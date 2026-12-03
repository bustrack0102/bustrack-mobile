# Reglas R8 / ProGuard mínimas para BusTrack Mobile.
# Los plugins de AndroidX, Firebase, Play Services y Flutter incluyen sus
# propias reglas consumer-proguard. Solo se conservan los puntos de entrada
# estrictamente necesarios para evitar romper reflexión sin desactivar ofuscación.

# Atributos útiles para desofuscar stack traces mediante mapping.txt en Play Console.
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# Punto de entrada declarado en AndroidManifest.xml
-keep class com.bustrackapp.MainActivity { *; }

# Anotaciones opcionales referenciadas por bibliotecas de terceros en compile-time
-dontwarn javax.annotation.**
-dontwarn com.google.errorprone.annotations.**
