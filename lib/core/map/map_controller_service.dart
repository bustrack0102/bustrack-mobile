import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'map_config.dart';
import 'models/geo_point.dart';

/// Administra la cámara, el zoom y los desplazamientos de Google Maps.
class MapControllerService {
  GoogleMapController? _controller;

  bool _isReady = false;
  GeoPoint _currentCenter = MapConfig.defaultCenter;
  double _currentZoom = MapConfig.defaultZoom;
  List<GeoPoint>? _pendingFitPoints;
  EdgeInsets _pendingPadding = const EdgeInsets.all(48);

  bool get isReady => _isReady;

  GoogleMapController? get controller => _controller;

  GeoPoint get currentCenter => _currentCenter;

  double get currentZoom => _currentZoom;

  void attach(GoogleMapController controller) {
    _controller = controller;
    _isReady = true;

    final pending = _pendingFitPoints;
    if (pending != null && pending.isNotEmpty) {
      _pendingFitPoints = null;
      unawaited(fitPoints(pending, padding: _pendingPadding));
    }
  }

  void markReady() {
    _isReady = true;
  }

  void updateCameraPosition(CameraPosition position) {
    _currentCenter = GeoPoint(
      position.target.latitude,
      position.target.longitude,
    );
    _currentZoom = position.zoom;
  }

  Future<void> moveTo(GeoPoint point, {double? zoom}) async {
    if (!point.isValid) return;
    _currentCenter = point;
    if (zoom != null) {
      _currentZoom = zoom.clamp(MapConfig.minZoom, MapConfig.maxZoom);
    }

    final controller = _controller;
    if (!_isReady || controller == null) return;

    try {
      await controller.animateCamera(
        CameraUpdate.newLatLngZoom(point.toLatLng(), _currentZoom),
      );
    } catch (_) {
      // El controlador puede haberse liberado durante una transición de pantalla.
    }
  }

  /// Ajusta la cámara para que todos los puntos válidos queden visibles.
  Future<void> fitPoints(
    List<GeoPoint> points, {
    EdgeInsets padding = const EdgeInsets.all(48),
  }) async {
    final validPoints = points.where((point) => point.isUsable).toList();
    if (validPoints.isEmpty) return;

    final controller = _controller;
    if (!_isReady || controller == null) {
      _pendingFitPoints = validPoints;
      _pendingPadding = padding;
      return;
    }

    try {
      if (validPoints.length == 1) {
        await controller.animateCamera(
          CameraUpdate.newLatLngZoom(validPoints.first.toLatLng(), 15.0),
        );
        return;
      }

      var minLat = validPoints.first.latitude;
      var maxLat = validPoints.first.latitude;
      var minLng = validPoints.first.longitude;
      var maxLng = validPoints.first.longitude;

      for (final point in validPoints.skip(1)) {
        minLat = math.min(minLat, point.latitude);
        maxLat = math.max(maxLat, point.latitude);
        minLng = math.min(minLng, point.longitude);
        maxLng = math.max(maxLng, point.longitude);
      }

      if ((maxLat - minLat).abs() < 1e-6 && (maxLng - minLng).abs() < 1e-6) {
        await controller.animateCamera(
          CameraUpdate.newLatLngZoom(validPoints.first.toLatLng(), 15.0),
        );
        return;
      }

      final bounds = LatLngBounds(
        southwest: LatLng(minLat, minLng),
        northeast: LatLng(maxLat, maxLng),
      );
      final minAxisPadding =
          math.min(padding.horizontal, padding.vertical) / 2.0;
      final boundsPadding = minAxisPadding.clamp(32.0, 96.0);

      await controller.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, boundsPadding),
      );
    } catch (_) {
      // Ignora errores transitorios cuando el viewport aún no tiene tamaño final.
    }
  }

  Future<void> zoomIn() async {
    final controller = _controller;
    if (!_isReady || controller == null) return;
    try {
      await controller.animateCamera(CameraUpdate.zoomIn());
    } catch (_) {}
  }

  Future<void> zoomOut() async {
    final controller = _controller;
    if (!_isReady || controller == null) return;
    try {
      await controller.animateCamera(CameraUpdate.zoomOut());
    } catch (_) {}
  }

  /// Alias de conveniencia para ajustar la vista a una lista de puntos.
  void centerOnPoints(List<GeoPoint> points) {
    unawaited(fitPoints(points));
  }

  void dispose() {
    _controller?.dispose();
    _controller = null;
    _isReady = false;
    _pendingFitPoints = null;
  }
}
