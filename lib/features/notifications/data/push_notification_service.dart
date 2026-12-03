import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../../core/storage/secure_storage_service.dart';
import '../../profile/data/dispositivos_remote_data_source.dart';

/// Mensaje Push recibido o abierto desde una notificación FCM.
class PushMessage {
  final String? id;
  final String? title;
  final String? body;
  final Map<String, dynamic> data;
  final DateTime receivedAt;

  const PushMessage({
    this.id,
    this.title,
    this.body,
    this.data = const {},
    required this.receivedAt,
  });

  factory PushMessage.fromRemoteMessage(RemoteMessage message) {
    return PushMessage(
      id: message.messageId,
      title: message.notification?.title,
      body: message.notification?.body,
      data: Map<String, dynamic>.from(message.data),
      receivedAt: DateTime.now(),
    );
  }
}

/// Handler de mensajes en segundo plano.
///
/// Los mensajes con bloque `notification` son mostrados automáticamente por el
/// sistema operativo Android, por lo que aquí solo se atienden cargas data-only.
/// La app no ejecuta trabajo prolongado en segundo plano.
@pragma('vm:entry-point')
Future<void> _firebaseBackgroundHandler(RemoteMessage message) async {
  // No-op intencional: Android muestra la notificación del sistema y la app
  // procesa la apertura cuando el usuario toca la notificación.
}

/// Servicio de notificaciones Push basado en Firebase Cloud Messaging.
///
/// La configuración de Firebase se inyecta por `--dart-define` para no
/// versionar secretos ni `google-services.json`:
///   FIREBASE_API_KEY, FIREBASE_APP_ID, FIREBASE_MESSAGING_SENDER_ID,
///   FIREBASE_PROJECT_ID, FIREBASE_STORAGE_BUCKET (opcional).
///
/// Si no hay configuración, el servicio queda inactivo de forma explícita y la
/// app sigue funcionando sin Push.
class PushNotificationService extends ChangeNotifier {
  static final PushNotificationService _instance =
      PushNotificationService._internal();
  factory PushNotificationService() => _instance;
  PushNotificationService._internal();

  final SecureStorageService _storage = SecureStorageService();
  final DispositivosRemoteDataSource _devices = DispositivosRemoteDataSource();

  final StreamController<PushMessage> _foregroundController =
      StreamController<PushMessage>.broadcast();
  final StreamController<PushMessage> _openedController =
      StreamController<PushMessage>.broadcast();

  bool _initialized = false;
  bool _available = false;
  String? _lastError;
  PushMessage? _pendingOpenedMessage;
  StreamSubscription<String>? _tokenRefreshSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;

  /// `true` cuando existen los valores mínimos de Firebase.
  bool get isConfigured => _firebaseOptions != null;

  /// `true` cuando Firebase se inicializó correctamente en el dispositivo.
  bool get isAvailable => _available;

  /// Último error de configuración o registro, si ocurrió.
  String? get lastError => _lastError;

  /// Mensajes recibidos con la app en primer plano.
  Stream<PushMessage> get foregroundMessages => _foregroundController.stream;

  /// Mensajes abiertos desde una notificación del sistema.
  Stream<PushMessage> get openedMessages => _openedController.stream;

  static FirebaseOptions? get _firebaseOptions {
    const apiKey = String.fromEnvironment('FIREBASE_API_KEY');
    const appId = String.fromEnvironment('FIREBASE_APP_ID');
    const senderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const storageBucket = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

    if (apiKey.isEmpty ||
        appId.isEmpty ||
        senderId.isEmpty ||
        projectId.isEmpty) {
      return null;
    }

    return FirebaseOptions(
      apiKey: apiKey,
      appId: appId,
      messagingSenderId: senderId,
      projectId: projectId,
      storageBucket:
          storageBucket.isEmpty ? '$projectId.appspot.com' : storageBucket,
    );
  }

  /// Inicializa Firebase y registra los manejadores de mensajes.
  ///
  /// Es seguro llamarlo varias veces. Si no hay configuración, no lanza.
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    final options = _firebaseOptions;
    if (options == null) {
      _lastError = 'Firebase no está configurado en esta compilación (faltan '
          'FIREBASE_API_KEY/FIREBASE_APP_ID/FIREBASE_MESSAGING_SENDER_ID/'
          'FIREBASE_PROJECT_ID). El Push queda deshabilitado.';
      return;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: options);
      }
      final messaging = FirebaseMessaging.instance;
      await messaging.setAutoInitEnabled(true);
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      FirebaseMessaging.onBackgroundMessage(_firebaseBackgroundHandler);

      _foregroundSubscription = FirebaseMessaging.onMessage.listen(
        (message) => _foregroundController.add(
          PushMessage.fromRemoteMessage(message),
        ),
      );
      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        (message) {
          final pushMessage = PushMessage.fromRemoteMessage(message);
          _pendingOpenedMessage = pushMessage;
          _openedController.add(pushMessage);
          notifyListeners();
        },
      );

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        _pendingOpenedMessage = PushMessage.fromRemoteMessage(initialMessage);
      }

      _available = true;
      _lastError = null;
    } catch (error) {
      _available = false;
      _lastError = 'No se pudo inicializar Firebase Messaging: '
          '${error.runtimeType}';
    }
    notifyListeners();
  }

  /// Obtiene (o renueva) el token FCM y lo registra en la API para el usuario
  /// autenticado. Debe llamarse después de guardar la sesión.
  Future<bool> registerCurrentDevice() async {
    if (!isConfigured) return false;
    if (!_available) await initialize();
    if (!_available) return false;

    try {
      final messaging = FirebaseMessaging.instance;
      final token = await messaging.getToken();
      if (token == null || token.isEmpty) {
        _lastError = 'Firebase no devolvió un token FCM para este dispositivo.';
        notifyListeners();
        return false;
      }

      final registered = await _devices.registrarDispositivo(
        tokenFcm: token,
        plataforma:
            defaultTargetPlatform == TargetPlatform.iOS ? 'iOS' : 'Android',
      );

      if (registered == null) {
        _lastError = 'La API no confirmó el registro del dispositivo Push.';
        notifyListeners();
        return false;
      }

      await _storage.saveDeviceRegistrationId(registered.id);
      _lastError = null;

      // Re-registrar ante cualquier rotación futura del token.
      await _tokenRefreshSubscription?.cancel();
      _tokenRefreshSubscription = messaging.onTokenRefresh.listen(
        (newToken) => _registerToken(newToken),
      );

      notifyListeners();
      return true;
    } catch (error) {
      _lastError = 'No se pudo registrar el dispositivo Push: '
          '${error.runtimeType}';
      notifyListeners();
      return false;
    }
  }

  Future<void> _registerToken(String token) async {
    try {
      if (token.isEmpty) return;
      final registered = await _devices.registrarDispositivo(
        tokenFcm: token,
        plataforma:
            defaultTargetPlatform == TargetPlatform.iOS ? 'iOS' : 'Android',
      );
      if (registered != null) {
        await _storage.saveDeviceRegistrationId(registered.id);
      }
    } catch (_) {
      // La próxima apertura de la app volverá a intentar el registro.
    }
  }

  /// Desvincula el dispositivo actual en la API y elimina el token FCM local.
  /// Debe llamarse antes de limpiar la sesión (requiere JWT vigente).
  Future<void> unregisterCurrentDevice() async {
    try {
      final deviceId = await _storage.getDeviceRegistrationId();
      if (deviceId != null && deviceId.isNotEmpty) {
        await _devices.eliminarDispositivo(deviceId);
      }
    } catch (_) {
      // Si falla la red, la sesión local se limpia de todas formas.
    } finally {
      await _storage.clearDeviceRegistrationId();
      await _tokenRefreshSubscription?.cancel();
      _tokenRefreshSubscription = null;
      if (_available) {
        try {
          await FirebaseMessaging.instance.deleteToken();
        } catch (_) {
          // Sin token local no hay nada más que limpiar.
        }
      }
    }
  }

  /// Devuelve y consume el mensaje que abrió la app desde una notificación.
  PushMessage? takePendingOpenedMessage() {
    final message = _pendingOpenedMessage;
    _pendingOpenedMessage = null;
    return message;
  }

  @override
  void dispose() {
    _tokenRefreshSubscription?.cancel();
    _foregroundSubscription?.cancel();
    _openedSubscription?.cancel();
    _foregroundController.close();
    _openedController.close();
    super.dispose();
  }
}
