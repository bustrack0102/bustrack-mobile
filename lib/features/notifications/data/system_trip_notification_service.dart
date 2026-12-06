import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../trip/domain/trip_navigation.dart';

/// Canal mínimo que necesita el viaje para publicar avisos en el sistema.
///
/// Se abstrae para poder probar la deduplicación y la cancelación sin depender
/// del plugin nativo. La implementación real es
/// [FlutterLocalTripNotificationChannel].
abstract class TripSystemNotificationChannel {
  Future<void> initialize();

  /// Solicita permiso de notificaciones. Devuelve `false` si el usuario lo
  /// rechaza o si la plataforma no lo admite.
  Future<bool> requestPermission();

  Future<void> show({
    required int id,
    required String title,
    required String body,
  });

  Future<void> cancelAll();
}

/// Canal real basado en `flutter_local_notifications`.
///
/// Usa un canal propio (`bustrack_trip_proximity`) distinto de los mensajes
/// remotos de Firebase Cloud Messaging, de modo que ambos conviven sin
/// compartir identificadores ni configuraciones.
class FlutterLocalTripNotificationChannel
    implements TripSystemNotificationChannel {
  FlutterLocalTripNotificationChannel({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String channelId = 'bustrack_trip_proximity';
  static const String channelName = 'Avisos de viaje BusTrack';
  static const String channelDescription =
      'Proximidad a paradas y llegada al destino durante un viaje activo.';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;

  bool get _supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  @override
  Future<void> initialize() async {
    if (_initialized || !_supported) return;
    _initialized = true;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    try {
      await _plugin.initialize(
        const InitializationSettings(
          android: androidSettings,
          iOS: darwinSettings,
        ),
      );

      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await android?.createNotificationChannel(
          const AndroidNotificationChannel(
            channelId,
            channelName,
            description: channelDescription,
            importance: Importance.high,
          ),
        );
      }
    } catch (_) {
      // Sin canal nativo (por ejemplo, en pruebas o plataformas no
      // admitidas) los avisos siguen mostrándose dentro de la app.
      _initialized = false;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    if (!_initialized) await initialize();
    if (!_initialized) return false;

    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final android = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        return await android?.requestNotificationsPermission() ?? false;
      }

      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> show({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_supported) return;
    if (!_initialized) await initialize();
    if (!_initialized) return;

    try {
      await _plugin.show(
        id,
        title,
        body,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.high,
            priority: Priority.high,
            category: AndroidNotificationCategory.navigation,
            onlyAlertOnce: true,
            autoCancel: true,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
    } catch (_) {
      // La notificación del sistema es complementaria; el SnackBar queda.
    }
  }

  @override
  Future<void> cancelAll() async {
    if (!_supported) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {
      // Nada que cancelar si el plugin no está disponible.
    }
  }
}

/// Publica los avisos de proximidad como notificaciones del sistema operativo.
///
/// Mantiene la deduplicación por clave del viaje y un identificador numérico
/// estable por aviso, de modo que repetir una lectura no genera notificaciones
/// duplicadas. Al iniciar y finalizar el viaje se cancelan los avisos de viajes
/// anteriores.
class SystemTripNotificationService {
  SystemTripNotificationService({TripSystemNotificationChannel? channel})
      : _channel = channel ?? FlutterLocalTripNotificationChannel();

  final TripSystemNotificationChannel _channel;
  final Map<String, int> _ids = <String, int>{};
  final Set<String> _shownKeys = <String>{};
  int _nextId = 1000;
  bool? _permissionGranted;

  /// `true`/`false` cuando ya se preguntó; `null` si aún no se solicita.
  bool? get permissionGranted => _permissionGranted;

  bool get hasPermission => _permissionGranted == true;

  Future<void> initialize() => _channel.initialize();

  /// Solicita permiso una sola vez por instancia.
  Future<bool> requestPermission() async {
    final cached = _permissionGranted;
    if (cached != null) return cached;
    await _channel.initialize();
    final granted = await _channel.requestPermission();
    _permissionGranted = granted;
    return granted;
  }

  /// Prepara el canal y descarta notificaciones de viajes anteriores.
  Future<void> startTrip() async {
    _shownKeys.clear();
    _ids.clear();
    _nextId = 1000;
    await _channel.initialize();
    await _channel.cancelAll();
  }

  /// Muestra el aviso en la bandeja del sistema.
  ///
  /// Devuelve `false` si ya se mostró en este viaje o si la plataforma no
  /// admite notificaciones.
  Future<bool> publish(TripAnnouncement announcement) async {
    if (!_shownKeys.add(announcement.key)) return false;

    final id = _ids.putIfAbsent(announcement.key, () => _nextId++);
    await _channel.show(
      id: id,
      title: _titleFor(announcement.kind),
      body: announcement.message,
    );
    return true;
  }

  /// Cancela todas las notificaciones locales del plugin.
  ///
  /// No afecta a las notificaciones remotas de FCM, que se gestionan aparte.
  Future<void> endTrip() async {
    _shownKeys.clear();
    _ids.clear();
    await _channel.cancelAll();
  }

  static String _titleFor(TripAnnouncementKind kind) => switch (kind) {
        TripAnnouncementKind.nextStop => 'Próxima parada',
        TripAnnouncementKind.approaching => 'Acercándote',
        TripAnnouncementKind.atStop => 'En parada',
        TripAnnouncementKind.destination => 'Destino alcanzado',
      };
}
