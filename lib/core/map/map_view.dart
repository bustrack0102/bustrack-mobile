import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

import 'map_config.dart';
import 'map_controller_service.dart';
import 'models/app_map_marker.dart';
import 'models/app_route_polyline.dart';
import 'models/geo_point.dart';

/// Componente reutilizable de mapa interactivo sobre OpenStreetMap
/// ([FlutterMap]). No requiere claves de API.
class AppMapView extends StatefulWidget {
  final MapControllerService? controllerService;
  final GeoPoint? initialCenter;
  final double initialZoom;
  final List<GeoPoint> fitPoints;
  final List<AppMapMarker> markers;
  final List<AppRoutePolyline> polylines;
  final bool showAttribution;
  final void Function(AppMapMarker marker)? onMarkerTap;
  final void Function(GeoPoint point)? onMapTap;
  final VoidCallback? onMapReady;

  /// Permite inyectar un proveedor de tiles alterno (por ejemplo, en pruebas
  /// para evitar solicitudes de red).
  final TileProvider? tileProvider;

  /// Seam de pruebas: proveedor de tiles usado cuando [tileProvider] es nulo.
  /// En producción permanece nulo y se usan los tiles reales de OpenStreetMap.
  @visibleForTesting
  static TileProvider Function()? debugTileProviderBuilder;

  const AppMapView({
    super.key,
    this.controllerService,
    this.initialCenter,
    this.initialZoom = MapConfig.defaultZoom,
    this.fitPoints = const [],
    this.markers = const [],
    this.polylines = const [],
    this.showAttribution = true,
    this.onMarkerTap,
    this.onMapTap,
    this.onMapReady,
    this.tileProvider,
  });

  @override
  State<AppMapView> createState() => _AppMapViewState();
}

class _AppMapViewState extends State<AppMapView> {
  MapControllerService? _ownedController;

  MapControllerService get _effectiveController =>
      widget.controllerService ?? (_ownedController ??= MapControllerService());

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final center = widget.initialCenter ?? MapConfig.defaultCenter;
    final validFitPoints =
        widget.fitPoints.where((point) => point.isUsable).toList();
    final fitLatLngs = validFitPoints.map((point) => point.toLatLng()).toList();

    final markersById = <String, AppMapMarker>{};
    for (final marker in widget.markers) {
      if (!marker.point.isUsable) continue;
      markersById[marker.id] = marker;
    }

    final polylinesById = <String, AppRoutePolyline>{};
    for (final polyline in widget.polylines) {
      if (!polyline.hasValidPoints) continue;
      polylinesById[polyline.id] = polyline;
    }

    return FlutterMap(
      mapController: _effectiveController.controller,
      options: MapOptions(
        initialCenter: center.toLatLng(),
        initialZoom: widget.initialZoom,
        minZoom: MapConfig.minZoom,
        maxZoom: MapConfig.maxZoom,
        initialCameraFit: fitLatLngs.length >= 2
            ? CameraFit.bounds(
                bounds: LatLngBounds.fromPoints(fitLatLngs),
                padding: const EdgeInsets.all(32),
                maxZoom: MapConfig.fitMaxZoom,
              )
            : null,
        backgroundColor: const Color(0xFFE8EDF2),
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onTap: widget.onMapTap == null
            ? null
            : (tapPosition, point) =>
                widget.onMapTap!(GeoPoint(point.latitude, point.longitude)),
        onPositionChanged: (camera, hasGesture) =>
            _effectiveController.updateCameraPosition(camera),
        onMapReady: () {
          _effectiveController.markReady();
          widget.onMapReady?.call();
        },
      ),
      children: [
        TileLayer(
          urlTemplate: MapConfig.tileUrlTemplate,
          userAgentPackageName: MapConfig.tileUserAgentPackageName,
          minZoom: MapConfig.minZoom,
          maxZoom: MapConfig.maxZoom,
          maxNativeZoom: 19,
          tileProvider: widget.tileProvider ??
              AppMapView.debugTileProviderBuilder?.call(),
        ),
        if (polylinesById.isNotEmpty)
          PolylineLayer<Object>(
            polylines: polylinesById.values.map(_toPolyline).toList(),
          ),
        if (markersById.isNotEmpty)
          MarkerLayer(
            markers: markersById.values.map(_toMarker).toList(),
          ),
        if (widget.showAttribution)
          SimpleAttributionLayer.singleLink(
            text: MapConfig.tileAttribution,
            backgroundColor: const Color(0xD9FFFFFF),
            foregroundColor: const Color(0xFF1B1B1B),
          ),
      ],
    );
  }

  Polyline<Object> _toPolyline(AppRoutePolyline polyline) {
    return Polyline<Object>(
      points: polyline.points
          .where((point) => point.isUsable)
          .map((point) => point.toLatLng())
          .toList(),
      color: polyline.color,
      strokeWidth: polyline.strokeWidth.clamp(1.5, 12).toDouble(),
      borderColor: const Color(0x66FFFFFF),
      borderStrokeWidth: 1,
      pattern: polyline.isApproximate
          ? StrokePattern.dashed(segments: const [10, 8])
          : const StrokePattern.solid(),
      hitValue: polyline.id,
    );
  }

  Marker _toMarker(AppMapMarker marker) {
    final isUserLocation = marker.kind == AppMapMarkerKind.userLocation;
    final size = isUserLocation ? 28.0 : 40.0;

    return Marker(
      key: ValueKey('marker-${marker.id}'),
      point: marker.point.toLatLng(),
      width: size,
      height: size,
      alignment: isUserLocation ? Alignment.center : Alignment.topCenter,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _handleMarkerTap(marker),
        child: Tooltip(
          message: marker.subtitle == null
              ? marker.label
              : '${marker.label}\n${marker.subtitle}',
          child: _markerChild(marker.kind),
        ),
      ),
    );
  }

  void _handleMarkerTap(AppMapMarker marker) {
    final onMarkerTap = widget.onMarkerTap;
    if (onMarkerTap != null) {
      onMarkerTap(marker);
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(
          marker.subtitle == null
              ? marker.label
              : '${marker.label} · ${marker.subtitle}',
        ),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _markerChild(AppMapMarkerKind kind) {
    final color = _markerColor(kind);
    if (kind == AppMapMarkerKind.userLocation) {
      return Container(
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(color: Color(0x40000000), blurRadius: 4),
          ],
        ),
      );
    }

    return Icon(
      Icons.location_on_rounded,
      color: color,
      size: 40,
      shadows: const [
        Shadow(color: Color(0x66000000), blurRadius: 3, offset: Offset(0, 1)),
      ],
    );
  }

  Color _markerColor(AppMapMarkerKind kind) {
    switch (kind) {
      case AppMapMarkerKind.origin:
        return const Color(0xFF2E7D32);
      case AppMapMarkerKind.destination:
        return const Color(0xFFF57C00);
      case AppMapMarkerKind.touristDestination:
        return const Color(0xFF00ACC1);
      case AppMapMarkerKind.stop:
        return const Color(0xFFD81B60);
      case AppMapMarkerKind.stopPrevious:
        return const Color(0xFF8E24AA);
      case AppMapMarkerKind.stopCurrent:
        return const Color(0xFFF57C00);
      case AppMapMarkerKind.stopNext:
        return const Color(0xFF1E88E5);
      case AppMapMarkerKind.userLocation:
        return const Color(0xFF1E88E5);
    }
  }
}
