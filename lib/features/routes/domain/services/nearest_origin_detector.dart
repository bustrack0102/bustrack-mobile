import '../../../../core/map/map_utils.dart';
import '../../../../core/map/models/geo_point.dart';
import '../models/route_source.dart';
import '../models/route_stop.dart';

/// Punto conocido de BusTrack que puede convertirse en origen del viaje.
class OriginCandidate {
  const OriginCandidate({
    required this.stop,
    required this.source,
    this.routeId,
    this.routeName,
  });

  /// Parada con coordenadas registradas.
  final RouteStop stop;

  /// Procedencia del dato (API o catálogo estático de demostración).
  final RouteSource source;

  final String? routeId;
  final String? routeName;

  String get id => stop.id;
  String get name => stop.name;
  GeoPoint get point => stop.location;
}

/// Resultado de intentar identificar el origen del viaje con GPS.
class OriginDetectionResult {
  const OriginDetectionResult({
    this.candidate,
    this.distanceMeters,
    this.rejectedReason,
  });

  /// Punto identificado, si la lectura fue confiable.
  final OriginCandidate? candidate;

  /// Distancia al punto identificado en metros.
  final double? distanceMeters;

  /// Motivo por el que no se identificó un origen (precisión insuficiente o
  /// ningún punto dentro del radio).
  final String? rejectedReason;

  bool get hasMatch => candidate != null;
}

/// Detector de origen por proximidad geográfica.
///
/// Reglas para no identificar ubicaciones incorrectas:
/// - La lectura GPS debe tener precisión conocida y suficiente.
/// - La distancia al punto debe estar dentro de [radiusMeters].
/// - Se elige siempre el punto más cercano.
class NearestOriginDetector {
  const NearestOriginDetector({
    this.radiusMeters = 120,
    this.maxAccuracyMeters = 80,
  });

  /// Radio máximo para considerar que el usuario está en un punto registrado.
  final double radiusMeters;

  /// Precisión GPS máxima aceptada (metros). Lecturas peores se descartan.
  final double maxAccuracyMeters;

  OriginDetectionResult detect({
    required GeoPoint location,
    double? accuracyMeters,
    required Iterable<OriginCandidate> candidates,
  }) {
    if (!location.isUsable) {
      return const OriginDetectionResult(
        rejectedReason: 'La ubicación recibida no es válida.',
      );
    }

    if (accuracyMeters != null && accuracyMeters > maxAccuracyMeters) {
      return OriginDetectionResult(
        rejectedReason: 'La precisión del GPS (±${accuracyMeters.round()} m) '
            'no es suficiente para identificar el origen con seguridad. '
            'Espera una mejor señal e inténtalo de nuevo.',
      );
    }

    OriginCandidate? nearest;
    var nearestMeters = double.infinity;
    for (final candidate in candidates) {
      if (!candidate.point.isUsable) continue;
      final meters = MapUtils.distanceKm(location, candidate.point) * 1000.0;
      if (meters < nearestMeters) {
        nearestMeters = meters;
        nearest = candidate;
      }
    }

    if (nearest == null) {
      return const OriginDetectionResult(
        rejectedReason: 'No hay puntos registrados para comparar tu ubicación.',
      );
    }

    if (nearestMeters > radiusMeters) {
      return OriginDetectionResult(
        rejectedReason:
            'No estás dentro del radio de ${radiusMeters.round()} m '
            'de un punto registrado. Puedes escribir el origen manualmente.',
      );
    }

    return OriginDetectionResult(
      candidate: nearest,
      distanceMeters: nearestMeters,
    );
  }
}
