import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

import 'map_config.dart';
import 'models/geo_point.dart';

/// Administra la cámara, el zoom y los desplazamientos de [FlutterMap].
///
/// La API pública se mantiene estable respecto a la implementación anterior
/// basada en Google Maps para no alterar las pantallas consumidoras.
class MapControllerService {
  MapControllerService({MapController? controller})
      : _controller = controller ?? MapController();

  final MapController _controller;

  bool _isReady = false;
  GeoPoint _currentCenter = MapConfig.defaultCenter;
  double _currentZoom = MapConfig.defaultZoom;
  List<GeoPoint>? _pendingFitPoints;
  EdgeInsets _pendingPadding = const EdgeInsets.all(48);
  _PendingMove? _pendingMove;

  bool get isReady => _isReady;

  /// Controlador que [AppMapView] pasa a [FlutterMap].
  MapController get controller => _controller;

  GeoPoint get currentCenter => _currentCenter;

  double get currentZoom => _currentZoom;

  /// Marca el mapa como listo y aplica movimientos pendientes.
  ///
  /// Se invoca desde `MapOptions.onMapReady`, cuando el controlador ya tiene
  /// cámara y tamaño de viewport asignados.
  void markReady() {
    _isReady = true;

    final pendingFit = _pendingFitPoints;
    _pendingFitPoints = null;
    if (pendingFit != null && pendingFit.isNotEmpty) {
      unawaited(fitPoints(pendingFit, padding: _pendingPadding));
    }

    final pendingMove = _pendingMove;
    _pendingMove = null;
    if (pendingMove != null) {
      unawaited(moveTo(pendingMove.point, zoom: pendingMove.zoom));
    }
  }

  /// Refleja el estado de la cámara tras cada movimiento del usuario.
  void updateCameraPosition(MapCamera camera) {
    _currentCenter = GeoPoint(
      camera.center.latitude,
      camera.center.longitude,
    );
    _currentZoom = camera.zoom;
  }

  Future<void> moveTo(GeoPoint point, {double? zoom}) async {
    if (!point.isValid) return;

    _currentCenter = point;
    if (zoom != null) {
      _currentZoom = zoom.clamp(MapConfig.minZoom, MapConfig.maxZoom);
    }

    if (!_isReady) {
      _pendingMove = _PendingMove(point, _currentZoom);
      _pendingFitPoints = null;
      return;
    }

    try {
      _controller.move(point.toLatLng(), _currentZoom);
    } catch (_) {
      // El controlador puede no tener viewport todavía.
      _pendingMove = _PendingMove(point, _currentZoom);
    }
  }

  /// Ajusta la cámara para que todos los puntos válidos queden visibles.
  Future<void> fitPoints(
    List<GeoPoint> points, {
    EdgeInsets padding = const EdgeInsets.all(48),
  }) async {
    final validPoints = points.where((point) => point.isUsable).toList();
    if (validPoints.isEmpty) return;

    if (!_isReady) {
      _pendingFitPoints = validPoints;
      _pendingPadding = padding;
      return;
    }

    try {
      if (validPoints.length == 1) {
        _currentCenter = validPoints.first;
        _currentZoom = MapConfig.singlePointZoom;
        _controller.move(validPoints.first.toLatLng(), _currentZoom);
        return;
      }

      final latLngs = validPoints.map((point) => point.toLatLng()).toList();
      final bounds = LatLngBounds.fromPoints(latLngs);

      final isDegenerate = latLngs.every((latLng) => latLng == latLngs.first);
      if (isDegenerate) {
        _currentCenter = validPoints.first;
        _currentZoom = MapConfig.singlePointZoom;
        _controller.move(validPoints.first.toLatLng(), _currentZoom);
        return;
      }

      _controller.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: padding,
          maxZoom: MapConfig.fitMaxZoom,
        ),
      );
    } catch (_) {
      // Reintenta cuando la cámara esté disponible.
      _pendingFitPoints = validPoints;
      _pendingPadding = padding;
    }
  }

  Future<void> zoomIn() async => _changeZoom(1);

  Future<void> zoomOut() async => _changeZoom(-1);

  void _changeZoom(double delta) {
    final target =
        (_currentZoom + delta).clamp(MapConfig.minZoom, MapConfig.maxZoom);
    _currentZoom = target;

    if (!_isReady) return;

    try {
      final camera = _controller.camera;
      _controller.move(camera.center, target);
    } catch (_) {
      // Sin viewport disponible todavía.
    }
  }

  /// Alias de conveniencia para ajustar la vista a una lista de puntos.
  void centerOnPoints(List<GeoPoint> points) {
    unawaited(fitPoints(points));
  }

  void dispose() {
    _controller.dispose();
    _isReady = false;
    _pendingFitPoints = null;
    _pendingMove = null;
  }
}

class _PendingMove {
  const _PendingMove(this.point, this.zoom);

  final GeoPoint point;
  final double zoom;
}
