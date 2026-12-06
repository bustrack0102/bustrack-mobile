import 'dart:math' as math;

import '../../../core/map/models/geo_point.dart';
import '../../routes/domain/models/route_stop.dart';
import 'route_progress.dart';

/// Estado de una parada dentro del seguimiento GPS del viaje.
enum StopNavigationState {
  /// Aún no es la parada inmediata.
  pending,

  /// Es la parada inmediata pero todavía está lejos.
  next,

  /// El usuario se está acercando al radio de llegada.
  approaching,

  /// El usuario se encuentra en la parada.
  atStop,

  /// La parada ya quedó atrás.
  completed,
}

extension StopNavigationStateLabel on StopNavigationState {
  String get label => switch (this) {
        StopNavigationState.pending => 'Pendiente',
        StopNavigationState.next => 'Próxima parada',
        StopNavigationState.approaching => 'Acercándose',
        StopNavigationState.atStop => 'En parada',
        StopNavigationState.completed => 'Completada',
      };

  bool get isDone =>
      this == StopNavigationState.atStop ||
      this == StopNavigationState.completed;
}

/// Tipo de aviso emitido por el seguimiento.
enum TripAnnouncementKind { nextStop, approaching, atStop, destination }

/// Aviso listo para mostrarse como notificación local.
class TripAnnouncement {
  const TripAnnouncement({
    required this.key,
    required this.message,
    required this.kind,
  });

  /// Clave estable para no repetir el mismo aviso en el mismo viaje.
  final String key;
  final String message;
  final TripAnnouncementKind kind;
}

/// Configuración del seguimiento. Todos los radios son configurables.
class TripNavigationConfig {
  const TripNavigationConfig({
    this.approachRadiusMeters = 180,
    this.arrivalRadiusMeters = 30,
    this.accuracyToleranceMeters = 25,
    this.deviationThresholdMeters = 75,
    this.deviationReadingsToAlarm = 3,
  });

  /// Distancia a la que se avisa "Acercándote a …".
  final double approachRadiusMeters;

  /// Distancia base para considerar que el usuario está en la parada.
  final double arrivalRadiusMeters;

  /// Tolerancia extra sumada al radio de llegada según la precisión del GPS.
  /// Evita falsos positivos por lecturas imprecisas sin desplazar el radio
  /// indefinidamente.
  final double accuracyToleranceMeters;

  /// Separación máxima respecto al trazado antes de considerar desvío.
  final double deviationThresholdMeters;

  /// Lecturas consecutivas fuera del trazado antes de marcar desvío.
  final int deviationReadingsToAlarm;
}

/// Estado calculado de una parada.
class StopNavigationStatus {
  const StopNavigationStatus({
    required this.stop,
    required this.state,
    this.distanceMeters,
  });

  final RouteStop stop;
  final StopNavigationState state;
  final double? distanceMeters;

  bool get isAtStop => state == StopNavigationState.atStop;
}

/// Resultado de procesar una lectura GPS.
class TripNavigationUpdate {
  const TripNavigationUpdate({
    required this.stops,
    required this.announcements,
    required this.currentStopIndex,
    required this.progress,
    required this.remainingMeters,
    required this.nextStopDistanceMeters,
    required this.isOffRoute,
    required this.hasArrived,
    required this.projection,
  });

  final List<StopNavigationStatus> stops;
  final List<TripAnnouncement> announcements;

  /// Índice de la parada actual (la última alcanzada o la siguiente).
  final int currentStopIndex;

  /// Progreso 0..1 sobre el trazado. Nunca retrocede.
  final double progress;

  /// Distancia restante hasta el destino final en metros.
  final double remainingMeters;

  /// Distancia a la siguiente parada, si existe.
  final double? nextStopDistanceMeters;

  /// Desvío sostenido respecto al trazado. No cambia la ruta por sí solo.
  final bool isOffRoute;

  /// Se alcanzó la última parada.
  final bool hasArrived;

  final RouteProjection projection;
}

/// Máquina de estados de paradas y progreso del viaje.
///
/// Recibe lecturas GPS reales y calcula estados, progreso y avisos. No mueve
/// usuarios, no simula posición y no modifica la ruta seleccionada.
class TripNavigationService {
  TripNavigationService({
    required List<RouteStop> stops,
    required List<GeoPoint> routePoints,
    this.config = const TripNavigationConfig(),
  })  : _stops = List.unmodifiable(
          [...stops]..sort((a, b) => a.order.compareTo(b.order)),
        ),
        _routePoints = _resolveRoutePoints(stops, routePoints) {
    _states = List<StopNavigationState>.filled(
      _stops.length,
      StopNavigationState.pending,
    );
    if (_stops.length == 1) {
      _states[0] = StopNavigationState.next;
    }
  }

  final List<RouteStop> _stops;
  final List<GeoPoint> _routePoints;
  final TripNavigationConfig config;

  late final List<StopNavigationState> _states;
  final Set<String> _announcedKeys = <String>{};

  int _completedCount = 0;
  int _currentIndex = 0;
  double _maxFraction = 0;
  int _deviationStreak = 0;
  bool _hasArrived = false;

  List<RouteStop> get stops => _stops;
  List<StopNavigationState> get states => List.unmodifiable(_states);
  bool get hasStops => _stops.isNotEmpty;
  bool get hasArrived => _hasArrived;

  /// Parada actual según la máquina de estados.
  RouteStop? get currentStop =>
      _stops.isEmpty ? null : _stops[_currentIndex.clamp(0, _stops.length - 1)];

  RouteStop? get nextStop {
    if (_stops.isEmpty) return null;
    final index = _currentIndex + 1;
    return index < _stops.length ? _stops[index] : null;
  }

  RouteStop? get previousStop {
    if (_stops.isEmpty || _currentIndex == 0) return null;
    return _stops[_currentIndex - 1];
  }

  double get progress => _maxFraction;

  /// Procesa una lectura GPS y devuelve el estado actualizado.
  TripNavigationUpdate update({
    required GeoPoint location,
    double? accuracyMeters,
  }) {
    if (_stops.isEmpty || !location.isUsable) {
      return TripNavigationUpdate(
        stops: const [],
        announcements: const [],
        currentStopIndex: 0,
        progress: 0,
        remainingMeters: 0,
        nextStopDistanceMeters: null,
        isOffRoute: false,
        hasArrived: false,
        projection: RouteProgressCalculator.project(
          points: _routePoints,
          location: location,
        ),
      );
    }

    final announcements = <TripAnnouncement>[];
    final projection = RouteProgressCalculator.project(
      points: _routePoints,
      location: location,
    );

    final accuracy = accuracyMeters == null || !accuracyMeters.isFinite
        ? 0.0
        : accuracyMeters.clamp(0.0, config.accuracyToleranceMeters);
    final arrivalTolerance = config.arrivalRadiusMeters + accuracy;

    // 1. ¿El usuario está dentro de alguna parada pendiente?
    int? arrivedIndex;
    for (var index = _completedCount; index < _stops.length; index++) {
      final stop = _stops[index];
      if (!stop.location.isUsable) continue;
      final allowed = math.max(
        arrivalTolerance,
        stop.proximityRadiusMeters,
      );
      if (_distanceMeters(location, stop.location) <= allowed) {
        arrivedIndex = index;
        break;
      }
    }

    if (_states.isNotEmpty &&
        _states[_currentIndex] == StopNavigationState.atStop &&
        arrivedIndex == null) {
      // Si la lectura sigue dentro del radio de la parada actual, se conserva
      // "En parada"; si el usuario se aleja, la parada queda completada.
      final current = _stops[_currentIndex];
      final allowed = math.max(
        arrivalTolerance,
        current.proximityRadiusMeters,
      );
      if (_distanceMeters(location, current.location) <= allowed * 1.4) {
        arrivedIndex = _currentIndex;
      }
    }

    if (arrivedIndex != null) {
      for (var index = 0; index < arrivedIndex; index++) {
        _states[index] = StopNavigationState.completed;
      }
      _completedCount = arrivedIndex;
      _currentIndex = arrivedIndex;
      _states[arrivedIndex] = StopNavigationState.atStop;

      final stop = _stops[arrivedIndex];
      _announce(announcements, stop, 'atStop');
      if (arrivedIndex == _stops.length - 1) {
        _hasArrived = true;
        final key = 'destination:${stop.id}';
        if (_announcedKeys.add(key)) {
          announcements.add(
            TripAnnouncement(
              key: key,
              message: 'Has llegado a tu destino: ${stop.name}',
              kind: TripAnnouncementKind.destination,
            ),
          );
        }
      }
      _markNextStop(announcements, location, arrivedIndex + 1);
    } else {
      final nextIndex = _completedCount;
      if (nextIndex < _stops.length) {
        _currentIndex = nextIndex;
        if (_states[nextIndex] == StopNavigationState.pending) {
          _states[nextIndex] = StopNavigationState.next;
        }
        _markUpcoming(announcements, location, nextIndex);
      }
    }

    // 2. Progreso monotónico y distancia restante.
    final total = projection.totalMeters;
    final fraction = total <= 0 ? 0.0 : projection.fraction;
    if (fraction > _maxFraction) _maxFraction = fraction;
    final remaining =
        total <= 0 ? 0.0 : math.max(0.0, total * (1 - _maxFraction));

    // 3. Desvío sostenido sin alterar la ruta.
    if (projection.isUsable &&
        projection.totalMeters > 0 &&
        projection.offsetMeters > config.deviationThresholdMeters &&
        !_hasArrived) {
      _deviationStreak++;
    } else {
      _deviationStreak = 0;
    }
    final isOffRoute =
        _deviationStreak >= math.max(1, config.deviationReadingsToAlarm);

    final nextStop = _currentIndex + 1 < _stops.length
        ? _stops[_currentIndex + 1]
        : (_states[_currentIndex] == StopNavigationState.atStop
            ? null
            : _stops[_currentIndex]);

    return TripNavigationUpdate(
      stops: [
        for (var index = 0; index < _stops.length; index++)
          StopNavigationStatus(
            stop: _stops[index],
            state: _states[index],
            distanceMeters: _stops[index].location.isUsable
                ? _distanceMeters(location, _stops[index].location)
                : null,
          ),
      ],
      announcements: announcements,
      currentStopIndex: _currentIndex,
      progress: _maxFraction,
      remainingMeters: remaining,
      nextStopDistanceMeters: nextStop == null || !nextStop.location.isUsable
          ? null
          : _distanceMeters(location, nextStop.location),
      isOffRoute: isOffRoute,
      hasArrived: _hasArrived,
      projection: projection,
    );
  }

  /// Reinicia todo el estado para un nuevo viaje.
  void reset() {
    _announcedKeys.clear();
    _states.fillRange(0, _states.length, StopNavigationState.pending);
    if (_states.length == 1) {
      _states[0] = StopNavigationState.next;
    }
    _completedCount = 0;
    _currentIndex = 0;
    _maxFraction = 0;
    _deviationStreak = 0;
    _hasArrived = false;
  }

  void _markNextStop(
    List<TripAnnouncement> announcements,
    GeoPoint location,
    int index,
  ) {
    // La parada previa queda completada y se evalúa la siguiente.
    for (var cursor = index; cursor < _stops.length; cursor++) {
      if (_states[cursor] == StopNavigationState.atStop) continue;
      _states[cursor] = StopNavigationState.pending;
    }
    if (index < _stops.length) _markUpcoming(announcements, location, index);
  }

  void _markUpcoming(
    List<TripAnnouncement> announcements,
    GeoPoint location,
    int index,
  ) {
    if (index >= _stops.length) return;
    final stop = _stops[index];
    if (!stop.location.isUsable) {
      _states[index] = StopNavigationState.pending;
      return;
    }

    final distance = _distanceMeters(location, stop.location);
    final approachRadius = math.max(
      config.approachRadiusMeters,
      stop.proximityRadiusMeters,
    );
    final wasApproaching = _states[index] == StopNavigationState.approaching;

    if (distance <= approachRadius) {
      _states[index] = StopNavigationState.approaching;
      _announce(announcements, stop, 'approaching');
      return;
    }

    if (wasApproaching && distance <= approachRadius * 1.25) {
      // Histéresis: pequeñas variaciones del GPS no regresan el estado.
      _states[index] = StopNavigationState.approaching;
      return;
    }

    _states[index] = StopNavigationState.next;
    _announce(announcements, stop, 'next');
  }

  void _announce(
    List<TripAnnouncement> announcements,
    RouteStop stop,
    String state,
  ) {
    final key = '$state:${stop.id}';
    if (!_announcedKeys.add(key)) return;

    final message = switch (state) {
      'approaching' => 'Acercándote a ${stop.name}',
      'next' => 'Próxima parada: ${stop.name}',
      'atStop' => 'Actualmente en ${stop.name}',
      _ => stop.name,
    };
    final kind = switch (state) {
      'approaching' => TripAnnouncementKind.approaching,
      'next' => TripAnnouncementKind.nextStop,
      'atStop' => TripAnnouncementKind.atStop,
      _ => TripAnnouncementKind.nextStop,
    };
    announcements.add(
      TripAnnouncement(key: key, message: message, kind: kind),
    );
  }

  static double _distanceMeters(GeoPoint a, GeoPoint b) {
    // Distancia geodésica aproximada por proyección local; suficiente para
    // radios urbanos y sin dependencias externas.
    const metersPerDegree = 111320.0;
    final meanLatitude = (a.latitude + b.latitude) / 2;
    final dx = (a.longitude - b.longitude) *
        metersPerDegree *
        math.cos(meanLatitude * math.pi / 180.0);
    final dy = (a.latitude - b.latitude) * metersPerDegree;
    return math.sqrt(dx * dx + dy * dy);
  }

  static List<GeoPoint> _resolveRoutePoints(
    List<RouteStop> stops,
    List<GeoPoint> routePoints,
  ) {
    if (routePoints.where((point) => point.isUsable).length >= 2) {
      return List.unmodifiable(
        routePoints.where((point) => point.isUsable),
      );
    }
    final ordered = [...stops]..sort((a, b) => a.order.compareTo(b.order));
    return List.unmodifiable(
      ordered.map((stop) => stop.location).where((point) => point.isUsable),
    );
  }
}
