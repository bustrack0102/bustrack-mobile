import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/map/location_service.dart';
import '../../../../core/map/map_config.dart';
import '../../../../core/map/map_controller_service.dart';
import '../../../../core/map/map_utils.dart';
import '../../../../core/map/map_view.dart';
import '../../../../core/map/models/app_map_marker.dart';
import '../../../../core/map/models/app_route_polyline.dart';
import '../../../../core/map/models/geo_point.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../routes/domain/models/route_stop.dart';
import '../../domain/stop_proximity_service.dart';

/// Pantalla de Prueba Local de Proximidad (GPS Inicio -> Destino).
///
/// Permite demostrar la detección de llegada en un trayecto corto (por ejemplo,
/// de la entrada de la escuela a un salón) sin requerir un viaje en autobús.
class LocalProximityTestScreen extends StatefulWidget {
  final LocationService? locationService;

  const LocalProximityTestScreen({
    super.key,
    this.locationService,
  });

  @override
  State<LocalProximityTestScreen> createState() =>
      _LocalProximityTestScreenState();
}

class _LocalProximityTestScreenState extends State<LocalProximityTestScreen> {
  late final LocationService _locationService;
  final MapControllerService _mapController = MapControllerService();

  GeoPoint? _startPoint;
  GeoPoint? _destinationPoint;
  GeoPoint? _currentPoint;
  double _triggerRadiusMeters = 25;
  bool _isMonitoring = false;
  bool _arrived = false;
  bool _isLoadingGps = false;
  String? _statusMessage;
  Timer? _gpsTimer;
  StopProximityService _proximityService =
      StopProximityService(triggerRadiusMeters: 25);

  @override
  void initState() {
    super.initState();
    _locationService =
        widget.locationService ?? const GeolocatorLocationService();
  }

  @override
  void dispose() {
    _gpsTimer?.cancel();
    super.dispose();
  }

  Future<void> _registerStartFromGps() async {
    setState(() {
      _isLoadingGps = true;
      _statusMessage = null;
    });

    final result = await _locationService.requestCurrentPosition();
    if (!mounted) return;

    final point = result.isGranted
        ? result.position!
        : const GeoPoint(
            20.0680, -99.3540); // Respaldo UTTT si GPS no disponible

    setState(() {
      _isLoadingGps = false;
      _startPoint = point;
      _currentPoint = point;
      _arrived = false;
      _proximityService =
          StopProximityService(triggerRadiusMeters: _triggerRadiusMeters);
      _statusMessage = result.isGranted
          ? 'Punto de partida registrado con tu GPS actual.'
          : 'GPS no disponible (${result.message}). Se usó ubicación base UTTT.';
    });

    _mapController.moveTo(point, zoom: 17);
  }

  void _setDestination(GeoPoint point, String message) {
    setState(() {
      _destinationPoint = point;
      _arrived = false;
      _proximityService =
          StopProximityService(triggerRadiusMeters: _triggerRadiusMeters);
      _statusMessage = message;
    });
    _evaluateProximity();
  }

  void _setNearbyDestination() {
    final origin =
        _startPoint ?? _currentPoint ?? const GeoPoint(20.0680, -99.3540);
    // ~35 metros hacia el norte
    final dest = GeoPoint(origin.latitude + 0.00032, origin.longitude);
    _setDestination(dest, 'Destino marcado a ~35 metros del punto de partida.');
  }

  void _toggleMonitoring() {
    if (_isMonitoring) {
      _gpsTimer?.cancel();
      setState(() {
        _isMonitoring = false;
        _statusMessage = 'Monitoreo en vivo pausado.';
      });
      return;
    }

    if (_startPoint == null || _destinationPoint == null) {
      setState(() {
        _statusMessage =
            'Primero registra tu punto de partida y marca un destino.';
      });
      return;
    }

    setState(() {
      _isMonitoring = true;
      _statusMessage = 'Monitoreando tu recorrido en vivo por GPS…';
    });

    _gpsTimer?.cancel();
    _gpsTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      final res = await _locationService.requestCurrentPosition();
      if (!mounted || !res.isGranted || res.position == null) return;
      setState(() {
        _currentPoint = res.position;
      });
      _evaluateProximity();
    });
  }

  void _simulateStepTowardDestination() {
    final current = _currentPoint ?? _startPoint;
    final dest = _destinationPoint;
    if (current == null || dest == null) {
      setState(() {
        _statusMessage =
            'Registra el punto de partida y marca el destino primero.';
      });
      return;
    }

    final nextLat =
        current.latitude + (dest.latitude - current.latitude) * 0.45;
    final nextLon =
        current.longitude + (dest.longitude - current.longitude) * 0.45;
    setState(() {
      _currentPoint = GeoPoint(nextLat, nextLon);
    });
    _evaluateProximity();
  }

  void _evaluateProximity() {
    final current = _currentPoint;
    final dest = _destinationPoint;
    if (current == null || dest == null) return;

    final targetStop = RouteStop(
      id: 'local-dest',
      name: 'Destino de prueba',
      location: dest,
      order: 1,
    );

    final alert = _proximityService.evaluate(current, [targetStop]);
    if (alert != null && mounted) {
      _gpsTimer?.cancel();
      setState(() {
        _isMonitoring = false;
        _arrived = true;
        _statusMessage =
            '¡Llegaste al destino! (${alert.distanceLabel} de distancia).';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.success,
          content: Text(
            'Alerta de proximidad: llegaste a tu destino (${alert.distanceLabel}).',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700),
          ),
        ),
      );
    }
  }

  double? get _distanceMeters {
    if (_currentPoint == null || _destinationPoint == null) return null;
    return MapUtils.distanceKm(_currentPoint!, _destinationPoint!) * 1000.0;
  }

  @override
  Widget build(BuildContext context) {
    final markers = <AppMapMarker>[
      if (_startPoint != null)
        AppMapMarker(
          id: 'start',
          point: _startPoint!,
          label: 'Inicio',
          kind: AppMapMarkerKind.origin,
        ),
      if (_destinationPoint != null)
        AppMapMarker(
          id: 'dest',
          point: _destinationPoint!,
          label: 'Destino',
          kind: AppMapMarkerKind.destination,
        ),
      if (_currentPoint != null)
        AppMapMarker(
          id: 'user',
          point: _currentPoint!,
          label: 'Tu ubicación',
          kind: AppMapMarkerKind.userLocation,
        ),
    ];

    final polylines = <AppRoutePolyline>[
      if (_startPoint != null && _destinationPoint != null)
        AppRoutePolyline(
          id: 'local-path',
          points: [_startPoint!, _destinationPoint!],
          color: _arrived ? AppColors.success : AppColors.primary,
        ),
    ];

    final distM = _distanceMeters;

    return Scaffold(
      backgroundColor: AppColors.inputBackground,
      appBar: AppBar(
        title: const Text('Prueba local de proximidad'),
      ),
      body: Column(
        children: [
          Expanded(
            flex: 5,
            child: Stack(
              children: [
                AppMapView(
                  controllerService: _mapController,
                  initialCenter:
                      _currentPoint ?? _startPoint ?? MapConfig.defaultCenter,
                  initialZoom: 16,
                  markers: markers,
                  polylines: polylines,
                  onMapTap: (point) => _setDestination(
                    point,
                    'Destino marcado manualmente en el mapa.',
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceWhite.withValues(alpha: 0.94),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.inputBorder),
                    ),
                    child: Text(
                      _destinationPoint == null
                          ? 'Toca el mapa para marcar el destino o usa el botón de destino cercano.'
                          : _arrived
                              ? 'Estado: ¡Llegada detectada!'
                              : 'Distancia al destino: ${distM != null ? "${distM.toStringAsFixed(0)} m" : "—"} (radio ${_triggerRadiusMeters.toInt()} m)',
                      style: AppTypography.bodySmall.copyWith(
                        fontWeight: FontWeight.w700,
                        color: _arrived
                            ? AppColors.success
                            : AppColors.neutralDark,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            flex: 5,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_statusMessage != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _arrived
                            ? AppColors.success.withValues(alpha: 0.12)
                            : AppColors.tertiary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _statusMessage!,
                        style: AppTypography.bodySmall.copyWith(
                          fontWeight: FontWeight.w600,
                          color: _arrived
                              ? AppColors.success
                              : AppColors.neutralDark,
                        ),
                      ),
                    ),
                  ElevatedButton.icon(
                    onPressed: _isLoadingGps ? null : _registerStartFromGps,
                    icon: const Icon(Icons.my_location_rounded),
                    label: Text(
                      _isLoadingGps
                          ? 'Obteniendo GPS…'
                          : '1. Registrar mi ubicación (Inicio)',
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _setNearbyDestination,
                    icon: const Icon(Icons.flag_rounded),
                    label: const Text('2. Marcar destino cercano (~35 m)'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text('Radio alerta: ',
                          style: AppTypography.bodySmall),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('15 m'),
                        selected: _triggerRadiusMeters == 15,
                        onSelected: (_) => setState(() {
                          _triggerRadiusMeters = 15;
                          _proximityService =
                              StopProximityService(triggerRadiusMeters: 15);
                        }),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: const Text('25 m'),
                        selected: _triggerRadiusMeters == 25,
                        onSelected: (_) => setState(() {
                          _triggerRadiusMeters = 25;
                          _proximityService =
                              StopProximityService(triggerRadiusMeters: 25);
                        }),
                      ),
                      const SizedBox(width: 6),
                      ChoiceChip(
                        label: const Text('50 m'),
                        selected: _triggerRadiusMeters == 50,
                        onSelected: (_) => setState(() {
                          _triggerRadiusMeters = 50;
                          _proximityService =
                              StopProximityService(triggerRadiusMeters: 50);
                        }),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _toggleMonitoring,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isMonitoring
                                ? AppColors.secondary
                                : AppColors.primary,
                          ),
                          icon: Icon(
                            _isMonitoring
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                          ),
                          label: Text(
                            _isMonitoring
                                ? 'Pausar GPS'
                                : '3. Iniciar prueba GPS',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _simulateStepTowardDestination,
                          icon: const Icon(Icons.directions_walk_rounded),
                          label: const Text('Simular paso'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
