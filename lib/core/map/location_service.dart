import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'models/geo_point.dart';

/// Estado del acceso a la ubicación del usuario.
enum LocationAccessStatus {
  granted,
  denied,
  deniedForever,
  serviceDisabled,
  error,
}

/// Resultado tipado de una solicitud de ubicación.
class UserLocationResult {
  final LocationAccessStatus status;
  final GeoPoint? position;
  final String message;

  /// Precisión horizontal reportada por el GPS en metros (si el sistema la
  /// expone). Se usa para no identificar paradas con lecturas imprecisas.
  final double? accuracyMeters;

  const UserLocationResult({
    required this.status,
    required this.message,
    this.position,
    this.accuracyMeters,
  });

  bool get isGranted =>
      status == LocationAccessStatus.granted && position != null;

  factory UserLocationResult.granted(
    GeoPoint position, {
    double? accuracyMeters,
  }) =>
      UserLocationResult(
        status: LocationAccessStatus.granted,
        position: position,
        accuracyMeters: accuracyMeters,
        message: 'Ubicación autorizada.',
      );

  factory UserLocationResult.denied() => const UserLocationResult(
        status: LocationAccessStatus.denied,
        message:
            'Permiso de ubicación rechazado. Puedes seguir usando el mapa y la '
            'ruta sin tu posición.',
      );

  factory UserLocationResult.deniedForever() => const UserLocationResult(
        status: LocationAccessStatus.deniedForever,
        message:
            'El permiso de ubicación está bloqueado. Actívalo desde los ajustes '
            'del sistema si deseas ver tu posición.',
      );

  factory UserLocationResult.serviceDisabled() => const UserLocationResult(
        status: LocationAccessStatus.serviceDisabled,
        message:
            'El servicio de ubicación del dispositivo está desactivado. El '
            'mapa sigue disponible.',
      );

  factory UserLocationResult.error() => const UserLocationResult(
        status: LocationAccessStatus.error,
        message: 'No se pudo obtener tu ubicación. Puedes continuar sin ella.',
      );
}

/// Contrato de acceso controlado a la ubicación.
abstract class LocationService {
  Future<UserLocationResult> requestCurrentPosition();
}

/// Contrato opcional para el seguimiento continuo de la ubicación.
///
/// Se mantiene separado de [LocationService] para no obligar a las
/// implementaciones existentes (y a las pruebas) a soportar un flujo continuo.
abstract class ContinuousLocationService {
  /// Emite lecturas mientras el viaje está activo.
  ///
  /// En Android el flujo se apoya en un servicio en primer plano con
  /// notificación persistente, lo que permite seguir recibiendo ubicación
  /// cuando el usuario cambia de aplicación o apaga la pantalla.
  Stream<UserLocationResult> watchPosition();

  /// Permite al sistema indicar que la ubicación en segundo plano no está
  /// autorizada. Devuelve `true` cuando el flujo continuo puede usarse.
  Future<bool> canTrackContinuously();
}

/// Implementación con `geolocator`.
///
/// La ubicación solo se solicita cuando el usuario activa una función que la
/// necesita. El seguimiento del viaje usa un flujo continuo con servicio en
/// primer plano; no se persiste la ubicación.
class GeolocatorLocationService
    implements LocationService, ContinuousLocationService {
  const GeolocatorLocationService();

  @override
  Future<UserLocationResult> requestCurrentPosition() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return UserLocationResult.serviceDisabled();
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        return UserLocationResult.denied();
      }
      if (permission == LocationPermission.deniedForever) {
        return UserLocationResult.deniedForever();
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );

      return UserLocationResult.granted(
        GeoPoint(position.latitude, position.longitude),
        accuracyMeters: position.accuracy.isFinite ? position.accuracy : null,
      );
    } catch (_) {
      return UserLocationResult.error();
    }
  }

  @override
  Future<bool> canTrackContinuously() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      final permission = await Geolocator.checkPermission();
      return permission == LocationPermission.always ||
          permission == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  @override
  Stream<UserLocationResult> watchPosition() async* {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        yield UserLocationResult.serviceDisabled();
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        yield UserLocationResult.denied();
        return;
      }
      if (permission == LocationPermission.deniedForever) {
        yield UserLocationResult.deniedForever();
        return;
      }

      // El servicio en primer plano mantiene las lecturas con la aplicación en
      // segundo plano. Se inicia desde la pantalla visible del viaje, que es la
      // vía admitida por Android sin solicitar ubicación "todo el tiempo".
      final settings = defaultTargetPlatform == TargetPlatform.android
          ? AndroidSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
              intervalDuration: const Duration(seconds: 15),
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: 'BusTrack · viaje en curso',
                notificationText:
                    'Seguimiento de tu recorrido y de las paradas cercanas.',
                notificationChannelName: 'Seguimiento de viaje',
                notificationIcon: AndroidResource(
                  name: 'ic_launcher',
                  defType: 'mipmap',
                ),
                enableWakeLock: true,
                setOngoing: true,
              ),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 10,
            );

      await for (final position in Geolocator.getPositionStream(
        locationSettings: settings,
      )) {
        yield UserLocationResult.granted(
          GeoPoint(position.latitude, position.longitude),
          accuracyMeters: position.accuracy.isFinite ? position.accuracy : null,
        );
      }
    } catch (_) {
      yield UserLocationResult.error();
    }
  }
}
