import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'map_config.dart';
import 'map_controller_service.dart';
import 'models/app_map_marker.dart';
import 'models/app_route_polyline.dart';
import 'models/geo_point.dart';

/// Componente reutilizable de mapa interactivo con Google Maps SDK.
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
  });

  @override
  State<AppMapView> createState() => _AppMapViewState();
}

class _AppMapViewState extends State<AppMapView> {
  MapControllerService? _ownedController;
  late Set<Marker> _googleMarkers;
  late Set<Polyline> _googlePolylines;

  MapControllerService get _effectiveController =>
      widget.controllerService ?? (_ownedController ??= MapControllerService());

  @override
  void initState() {
    super.initState();
    _syncMapOverlays();
  }

  @override
  void didUpdateWidget(covariant AppMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.markers, widget.markers) ||
        !identical(oldWidget.polylines, widget.polylines) ||
        oldWidget.onMarkerTap != widget.onMarkerTap) {
      _syncMapOverlays();
    }
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    super.dispose();
  }

  void _syncMapOverlays() {
    final markersById = <String, Marker>{};
    for (final marker in widget.markers) {
      if (!marker.point.isUsable) continue;
      markersById[marker.id] = Marker(
        markerId: MarkerId(marker.id),
        position: marker.point.toLatLng(),
        icon: _markerDescriptor(marker.kind),
        infoWindow: InfoWindow(
          title: marker.label,
          snippet: marker.subtitle,
        ),
        onTap: widget.onMarkerTap == null
            ? null
            : () => widget.onMarkerTap!(marker),
      );
    }
    _googleMarkers = markersById.values.toSet();

    final polylinesById = <String, Polyline>{};
    for (final polyline in widget.polylines) {
      if (!polyline.hasValidPoints) continue;
      polylinesById[polyline.id] = Polyline(
        polylineId: PolylineId(polyline.id),
        points: polyline.points
            .where((point) => point.isUsable)
            .map((point) => point.toLatLng())
            .toList(),
        color: polyline.color,
        width: polyline.strokeWidth.round().clamp(2, 12),
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
      );
    }
    _googlePolylines = polylinesById.values.toSet();
  }

  BitmapDescriptor _markerDescriptor(AppMapMarkerKind kind) {
    switch (kind) {
      case AppMapMarkerKind.origin:
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen);
      case AppMapMarkerKind.destination:
        return BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange);
      case AppMapMarkerKind.touristDestination:
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueCyan);
      case AppMapMarkerKind.stopCurrent:
        return BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueOrange);
      case AppMapMarkerKind.stopNext:
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure);
      case AppMapMarkerKind.stopPrevious:
        return BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueViolet);
      case AppMapMarkerKind.userLocation:
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueBlue);
      case AppMapMarkerKind.stop:
        return BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRose);
    }
  }

  @override
  Widget build(BuildContext context) {
    final center = widget.initialCenter ?? MapConfig.defaultCenter;
    final validFitPoints =
        widget.fitPoints.where((point) => point.isUsable).toList();

    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: center.toLatLng(),
        zoom: widget.initialZoom,
      ),
      mapType: MapType.normal,
      minMaxZoomPreference: const MinMaxZoomPreference(
        MapConfig.minZoom,
        MapConfig.maxZoom,
      ),
      markers: _googleMarkers,
      polylines: _googlePolylines,
      compassEnabled: true,
      rotateGesturesEnabled: false,
      tiltGesturesEnabled: false,
      zoomControlsEnabled: false,
      zoomGesturesEnabled: true,
      scrollGesturesEnabled: true,
      myLocationEnabled: false,
      myLocationButtonEnabled: false,
      mapToolbarEnabled: false,
      gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
      },
      onTap: widget.onMapTap == null
          ? null
          : (latLng) =>
              widget.onMapTap!(GeoPoint(latLng.latitude, latLng.longitude)),
      onCameraMove: _effectiveController.updateCameraPosition,
      onMapCreated: (controller) {
        final service = _effectiveController;
        service.attach(controller);
        if (validFitPoints.length >= 2) {
          unawaited(service.fitPoints(validFitPoints));
        }
        widget.onMapReady?.call();
      },
    );
  }
}
