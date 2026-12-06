import '../../trip/domain/trip_navigation.dart';

/// Notificación local emitida durante un viaje.
///
/// Son avisos generados en el dispositivo a partir del GPS; no usan FCM ni
/// ningún servicio remoto. El servicio conserva el historial de la sesión y
/// evita repetir el mismo aviso.
class LocalTripNotification {
  const LocalTripNotification({
    required this.id,
    required this.message,
    required this.kind,
    required this.createdAt,
  });

  final String id;
  final String message;
  final TripAnnouncementKind kind;
  final DateTime createdAt;
}

/// Registro y control de duplicados de las notificaciones locales del viaje.
///
/// La presentación (franja/snackbar) la realiza la pantalla que lo consume.
/// No requiere dependencias nuevas ni permisos del sistema.
class LocalTripNotificationService {
  final List<LocalTripNotification> _history = <LocalTripNotification>[];
  final Set<String> _shownKeys = <String>{};

  List<LocalTripNotification> get history => List.unmodifiable(_history);

  /// Publica un aviso si no se mostró antes en este viaje.
  ///
  /// Devuelve `true` solo la primera vez para una [TripAnnouncement.key].
  bool publish(TripAnnouncement announcement) {
    if (!_shownKeys.add(announcement.key)) return false;
    _history.add(
      LocalTripNotification(
        id: announcement.key,
        message: announcement.message,
        kind: announcement.kind,
        createdAt: DateTime.now(),
      ),
    );
    return true;
  }

  bool wasShown(String key) => _shownKeys.contains(key);

  /// Cancela el estado de notificaciones al finalizar el viaje.
  void reset() {
    _history.clear();
    _shownKeys.clear();
  }
}
