import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/map/location_service.dart';
import '../../../../core/map/map_controller_service.dart';
import '../../../../core/map/map_utils.dart';
import '../../../../core/map/map_view.dart';
import '../../../../core/map/models/app_map_marker.dart';
import '../../../../core/map/models/app_route_polyline.dart';
import '../../../../core/map/models/geo_point.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/demo_data_badge.dart';
import '../../../feedback/presentation/screens/rate_contribute_screen.dart';
import '../../../history/domain/journey_history_service.dart';
import '../../../history/domain/models/journey_record.dart';
import '../../../notifications/data/local_trip_notification_service.dart';
import '../../../notifications/data/system_trip_notification_service.dart';
import '../../../routes/domain/models/route_stop.dart';
import '../../../routes/domain/models/transport_route.dart';
import '../../../sensors/presentation/widgets/sensor_status_card.dart';
import '../../domain/trip_navigation.dart';

/// Pantalla 8 – Viaje en curso.
///
/// No simula la posición de autobuses. La ubicación del usuario solo se usa si
/// autoriza el permiso y la ruta se dibuja con los datos registrados.
class TripInProgressScreen extends StatefulWidget {
  final TransportRoute route;
  final JourneyHistoryService? historyService;
  final LocationService? locationService;

  /// Inyectable en pruebas. Por defecto usa el canal del sistema.
  final SystemTripNotificationService? systemNotificationService;

  const TripInProgressScreen({
    super.key,
    required this.route,
    this.historyService,
    this.locationService,
    this.systemNotificationService,
  });

  @override
  State<TripInProgressScreen> createState() => _TripInProgressScreenState();
}

class _TripInProgressScreenState extends State<TripInProgressScreen> {
  final MapControllerService _mapController = MapControllerService();
  final LocalTripNotificationService _notifications =
      LocalTripNotificationService();

  late final JourneyHistoryService _historyService;
  late final LocationService _locationService;
  late final SystemTripNotificationService _systemNotifications;
  late final TripNavigationService _navigation;
  late JourneyRecord _journey;

  GeoPoint? _userLocation;
  double? _accuracyMeters;
  String? _locationMessage;
  bool _isRequestingLocation = false;
  bool _trackingConsentGiven = false;
  bool _offRouteNotified = false;
  bool? _systemNotificationPermission;
  bool _continuousTracking = false;
  Timer? _trackingTimer;
  StreamSubscription<UserLocationResult>? _positionSubscription;
  TripNavigationUpdate? _navigationUpdate;

  List<RouteStop> get _stops => widget.route.orderedStops;

  int get _currentStopIndex => _navigationUpdate?.currentStopIndex ?? 0;

  @override
  void initState() {
    super.initState();
    _historyService = widget.historyService ?? JourneyHistoryService.instance;
    _locationService =
        widget.locationService ?? const GeolocatorLocationService();
    _systemNotifications =
        widget.systemNotificationService ?? SystemTripNotificationService();
    _systemNotificationPermission = _systemNotifications.permissionGranted;
    _navigation = TripNavigationService(
      stops: _stops,
      routePoints: widget.route.polylinePoints,
    );
    _journey = _historyService.startJourney(
      routeId: widget.route.id,
      routeCode: widget.route.code,
      routeName: widget.route.name,
      origin: widget.route.originName,
      destination: widget.route.destinationName,
      isDemo: widget.route.isDemo,
    );
    // Prepara el canal y descarta avisos de un viaje anterior. No solicita
    // permisos hasta que el usuario acepta el seguimiento.
    unawaited(_systemNotifications.startTrip());
  }

  @override
  void dispose() {
    _trackingTimer?.cancel();
    _positionSubscription?.cancel();
    unawaited(_systemNotifications.endTrip());
    _mapController.dispose();
    super.dispose();
  }

  RouteStop? get _nextStop {
    if (_stops.isEmpty) return null;
    if (_navigationUpdate?.hasArrived ?? false) return null;
    final candidate = _navigation.nextStop ?? _navigation.currentStop;
    return candidate ?? _stops[_currentStopIndex.clamp(0, _stops.length - 1)];
  }

  List<AppMapMarker> _buildMarkers() {
    final markers = <AppMapMarker>[];
    final update = _navigationUpdate;

    for (var index = 0; index < _stops.length; index++) {
      final stop = _stops[index];
      if (!stop.hasValidCoordinates) continue;

      final state = update?.stops[index].state ??
          (index < _currentStopIndex
              ? StopNavigationState.completed
              : index == _currentStopIndex
                  ? StopNavigationState.next
                  : StopNavigationState.pending);

      final AppMapMarkerKind kind = switch (state) {
        StopNavigationState.completed => AppMapMarkerKind.stopPrevious,
        StopNavigationState.atStop => AppMapMarkerKind.stopCurrent,
        StopNavigationState.approaching ||
        StopNavigationState.next =>
          AppMapMarkerKind.stopNext,
        StopNavigationState.pending => AppMapMarkerKind.stop,
      };

      markers.add(
        AppMapMarker(
          id: stop.id,
          point: stop.location,
          label: stop.name,
          subtitle: 'Parada ${stop.order} · ${state.label}',
          kind: kind,
        ),
      );
    }

    if (_userLocation != null) {
      markers.add(
        AppMapMarker(
          id: 'user-location',
          point: _userLocation!,
          label: 'Tu ubicación',
          kind: AppMapMarkerKind.userLocation,
        ),
      );
    }
    return markers;
  }

  List<AppRoutePolyline> _buildPolylines() {
    final polylines = <AppRoutePolyline>[
      AppRoutePolyline(
        id: '${widget.route.id}-full',
        points: widget.route.polylinePoints,
        color: AppColors.primary,
        isApproximate: !widget.route.hasRegisteredGeometry,
      ),
    ];

    if (!widget.route.hasRegisteredGeometry) {
      final traveled = _stops
          .take(_currentStopIndex + 1)
          .where((stop) => stop.hasValidCoordinates)
          .map((stop) => stop.location)
          .toList();
      if (traveled.length >= 2) {
        polylines.add(
          AppRoutePolyline(
            id: '${widget.route.id}-traveled',
            points: traveled,
            color: AppColors.secondary,
            strokeWidth: 4,
            isApproximate: true,
          ),
        );
      }
    }

    return polylines;
  }

  void _fitRoute({double bottomPadding = 280}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final points = [
        ...widget.route.polylinePoints,
        if (_userLocation != null) _userLocation!,
      ];
      _mapController.fitPoints(
        points,
        padding: EdgeInsets.fromLTRB(48, 64, 48, bottomPadding),
      );
    });
  }

  /// Solicita consentimiento explícito antes de activar el seguimiento GPS.
  Future<bool> _ensureTrackingConsent() async {
    if (_trackingConsentGiven) return true;

    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Activar seguimiento GPS'),
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'El seguimiento usa la ubicación de tu teléfono mientras el '
                'viaje está activo. Puedes cambiar de aplicación o apagar la '
                'pantalla y el recorrido seguirá actualizándose.',
                style: AppTypography.bodySmall,
              ),
              SizedBox(height: 10),
              Text(
                '• Calcula tu avance y las paradas próximas.\n'
                '• Muestra notificaciones de proximidad en la bandeja del '
                'sistema.\n'
                '• No envía tu ubicación a la API ni a la base de datos.\n'
                '• Puedes detenerlo con "Finalizar viaje".',
                style: AppTypography.bodySmall,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Permitir'),
            ),
          ],
        );
      },
    );

    if (accepted != true) return false;

    _trackingConsentGiven = true;
    final notificationsGranted = await _systemNotifications.requestPermission();
    if (mounted) {
      setState(() => _systemNotificationPermission = notificationsGranted);
    }
    return true;
  }

  Future<void> _requestLocation({bool startTracking = true}) async {
    final consented = await _ensureTrackingConsent();
    if (!consented || !mounted) return;

    setState(() {
      _isRequestingLocation = true;
      _locationMessage = null;
    });

    final result = await _locationService.requestCurrentPosition();
    if (!mounted) return;

    setState(() => _isRequestingLocation = false);

    if (result.isGranted && result.position != null) {
      _applyLocation(result.position!, result.accuracyMeters);
      if (startTracking && !_navigation.hasArrived) _startTracking();
    } else {
      setState(() => _locationMessage = result.message);
    }
  }

  void _applyLocation(GeoPoint position, double? accuracyMeters) {
    final update = _navigation.update(
      location: position,
      accuracyMeters: accuracyMeters,
    );
    setState(() {
      _userLocation = position;
      _accuracyMeters = accuracyMeters;
      _locationMessage = null;
      _navigationUpdate = update;
    });
    _publishAnnouncements(update);
    if (update.hasArrived) {
      _stopTracking();
    }
  }

  void _publishAnnouncements(TripNavigationUpdate update) {
    for (final announcement in update.announcements) {
      if (!_notifications.publish(announcement)) continue;
      _showLocalNotification(announcement);
      unawaited(_publishSystemNotification(announcement));
    }

    if (update.isOffRoute && !_offRouteNotified) {
      _offRouteNotified = true;
      _showLocalNotification(
        const TripAnnouncement(
          key: 'offroute',
          message: 'Te alejaste del trazado de la ruta. Puedes volver a él o '
              'continuar; la ruta no cambia automáticamente.',
          kind: TripAnnouncementKind.approaching,
        ),
      );
    } else if (!update.isOffRoute) {
      _offRouteNotified = false;
    }
  }

  /// Publica el aviso en la bandeja del sistema sin bloquear la UI.
  Future<void> _publishSystemNotification(TripAnnouncement announcement) async {
    try {
      await _systemNotifications.publish(announcement);
    } catch (_) {
      // Si el sistema rechaza la notificación, el SnackBar sigue informando.
    }
  }

  void _showLocalNotification(TripAnnouncement announcement) {
    if (!mounted) return;
    final isDestination = announcement.kind == TripAnnouncementKind.destination;
    final isOffRoute = announcement.key == 'offroute';
    final color = isDestination
        ? AppColors.success
        : isOffRoute
            ? AppColors.warning
            : AppColors.primary;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
        backgroundColor: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        content: Text(
          announcement.message,
          style: AppTypography.bodyMedium.copyWith(
            color: AppColors.surfaceWhite,
          ),
        ),
      ),
    );
  }

  /// Inicia la vigilancia de proximidad basada en la ubicación del teléfono.
  ///
  /// Si la plataforma soporta seguimiento continuo se usa un flujo con
  /// servicio en primer plano (Android). En caso contrario se conserva el
  /// sondeo cada 15 s como respaldo.
  void _startTracking() {
    _trackingTimer?.cancel();
    _trackingTimer = null;

    final service = _locationService;
    if (service is ContinuousLocationService) {
      final continuous = service as ContinuousLocationService;
      _positionSubscription?.cancel();
      _continuousTracking = true;
      _positionSubscription = continuous.watchPosition().listen(
        (result) {
          if (!mounted) return;
          if (result.isGranted && result.position != null) {
            _applyLocation(result.position!, result.accuracyMeters);
            if (_navigation.hasArrived) _stopTracking();
          } else if (result.status == LocationAccessStatus.denied ||
              result.status == LocationAccessStatus.deniedForever) {
            setState(() => _locationMessage = result.message);
            _stopTracking();
          }
        },
        onError: (_) {
          if (mounted) {
            setState(
              () => _locationMessage =
                  'El seguimiento continuo se interrumpió. Puedes actualizar '
                      'la ubicación manualmente.',
            );
          }
        },
        cancelOnError: false,
      );
      return;
    }

    _continuousTracking = false;
    _trackingTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (!mounted) return;
      final result = await _locationService.requestCurrentPosition();
      if (!mounted || !result.isGranted || result.position == null) return;
      _applyLocation(result.position!, result.accuracyMeters);
      if (_navigation.hasArrived) _stopTracking();
    });
  }

  void _stopTracking() {
    _trackingTimer?.cancel();
    _trackingTimer = null;
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _continuousTracking = false;
  }

  Future<void> _finishTrip() async {
    final confirmed = await AppDialogs.showConfirmation(
      context: context,
      title: 'Finalizar viaje',
      message:
          '¿Deseas finalizar este viaje? Se detendrá el seguimiento GPS, se '
          'cancelarán las notificaciones y se guardará en el historial local '
          'de esta sesión.',
      confirmLabel: 'Finalizar',
      cancelLabel: 'Continuar',
      isDestructive: true,
    );

    if (confirmed != true || !mounted) return;

    _historyService.completeJourney(_journey.id);
    _stopTracking();
    _notifications.reset();
    _navigation.reset();
    await _systemNotifications.endTrip();
    if (!mounted) return;
    setState(() {
      _navigationUpdate = null;
      _offRouteNotified = false;
      _locationMessage = null;
      _userLocation = null;
      _accuracyMeters = null;
    });
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    final canRate = widget.route.requiresRating && !widget.route.isDemo;
    var openedRating = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text('Viaje finalizado'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.route.code} · ${widget.route.name}',
                style: AppTypography.bodyMedium.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${widget.route.originName} → '
                '${widget.route.destinationName}',
                style: AppTypography.bodySmall,
              ),
              const SizedBox(height: 12),
              const Text(
                'El seguimiento GPS se detuvo y las notificaciones locales se '
                'cancelaron. El viaje se guardó en el historial local de esta '
                'sesión.',
                style: AppTypography.bodySmall,
              ),
              if (!canRate) ...[
                const SizedBox(height: 8),
                const Text(
                  'Esta ruta de demostración estática no admite calificación.',
                  style: AppTypography.bodySmall,
                ),
              ],
            ],
          ),
          actions: [
            if (canRate)
              TextButton(
                onPressed: () {
                  openedRating = true;
                  Navigator.of(dialogContext).pop();
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute<void>(
                      builder: (_) => RateContributeScreen(
                        route: widget.route,
                      ),
                    ),
                  );
                },
                child: const Text('Calificar ruta'),
              ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Entendido'),
            ),
          ],
        );
      },
    );

    if (!mounted || openedRating) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final nextStop = _nextStop;
    final update = _navigationUpdate;
    final arrived = update?.hasArrived ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Viaje en curso'),
        actions: [
          if (widget.route.isDemo)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: DemoDataBadge(
                  label: widget.route.isStaticDemo
                      ? 'DEMO ESTÁTICA'
                      : 'DATOS DEMO',
                  tooltip: widget.route.sourceLabel,
                ),
              ),
            ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: AppMapView(
              controllerService: _mapController,
              fitPoints: [
                ...widget.route.polylinePoints,
                if (_userLocation != null) _userLocation!,
              ],
              markers: _buildMarkers(),
              polylines: _buildPolylines(),
              onMapReady: () => _fitRoute(),
              onMarkerTap: (marker) {
                if (marker.kind == AppMapMarkerKind.userLocation) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    content: Text(
                      marker.subtitle == null
                          ? marker.label
                          : '${marker.label} · ${marker.subtitle}',
                    ),
                  ),
                );
              },
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: 0.48,
            minChildSize: 0.2,
            maxChildSize: 0.88,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: AppColors.surfaceWhite,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x1F000000),
                      blurRadius: 20,
                      offset: Offset(0, -4),
                    ),
                  ],
                ),
                child: ListView(
                  controller: scrollController,
                  padding: EdgeInsets.fromLTRB(
                    20,
                    8,
                    20,
                    24 + MediaQuery.paddingOf(context).bottom,
                  ),
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.inputBorder,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            arrived
                                ? 'Destino alcanzado'
                                : nextStop == null
                                    ? 'Sin paradas registradas'
                                    : 'Siguiente: ${nextStop.name}',
                            style: AppTypography.titleMedium,
                          ),
                        ),
                        if (nextStop != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.tertiary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Parada ${nextStop.order}/${_stops.length}',
                              style: AppTypography.caption.copyWith(
                                color: AppColors.primary,
                                fontSize: 9,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.route.code} · ${widget.route.name}',
                      style: AppTypography.bodySmall,
                    ),
                    if (widget.route.isStaticDemo) ...[
                      const SizedBox(height: 6),
                      Text(
                        '${widget.route.sourceLabel}. El trazado es aproximado: '
                        'une las paradas en línea recta porque no hay geometría '
                        'peatonal verificada disponible.',
                        style: AppTypography.bodySmall.copyWith(fontSize: 10),
                      ),
                    ],
                    const SizedBox(height: 14),
                    _TripInfoTile(
                      icon: Icons.my_location_rounded,
                      title: 'Ubicación del usuario',
                      detail: _locationMessage ??
                          (_userLocation == null
                              ? 'Seguimiento no activado. La ruta puede '
                                  'consultarse sin ubicación.'
                              : _accuracyMeters == null
                                  ? _trackingMessage()
                                  : '${_trackingMessage()} (precisión ±'
                                      '${_accuracyMeters!.round()} m).'),
                      action: _userLocation == null
                          ? TextButton(
                              onPressed: _isRequestingLocation
                                  ? null
                                  : () => _requestLocation(),
                              child: Text(
                                _isRequestingLocation
                                    ? 'Solicitando…'
                                    : 'Activar',
                              ),
                            )
                          : TextButton(
                              onPressed: _isRequestingLocation
                                  ? null
                                  : () => _requestLocation(
                                        startTracking: false,
                                      ),
                              child: Text(
                                _isRequestingLocation
                                    ? 'Actualizando…'
                                    : 'Actualizar',
                              ),
                            ),
                    ),
                    if (_trackingConsentGiven) ...[
                      const SizedBox(height: 10),
                      _TripInfoTile(
                        icon: Icons.notifications_active_outlined,
                        title: 'Notificaciones del sistema',
                        detail: _systemNotificationPermission == null
                            ? 'Solicitando permiso de notificaciones…'
                            : _systemNotificationPermission!
                                ? 'Los avisos de proximidad se muestran en la '
                                    'bandeja del sistema, además del aviso '
                                    'dentro de la app.'
                                : 'Permiso de notificaciones no concedido: los '
                                    'avisos se muestran solo dentro de la app.',
                      ),
                    ],
                    if (update != null) ...[
                      const SizedBox(height: 10),
                      _TripInfoTile(
                        icon: Icons.route_rounded,
                        title: 'Progreso del viaje',
                        detail: '${(update.progress * 100).round()}% del '
                            'trazado · '
                            '${MapUtils.formatDistance(update.remainingMeters / 1000)} '
                            'restantes.',
                      ),
                      const SizedBox(height: 10),
                      _TripInfoTile(
                        icon: Icons.straighten_rounded,
                        title: 'Distancia a la siguiente parada',
                        detail: _distanceLabel(nextStop),
                      ),
                      const SizedBox(height: 10),
                      _TripInfoTile(
                        icon: update.isOffRoute
                            ? Icons.warning_amber_rounded
                            : Icons.check_circle_outline_rounded,
                        title: 'Estado del recorrido',
                        detail: update.isOffRoute
                            ? 'Desvío detectado respecto al trazado. La ruta '
                                'no se modifica automáticamente.'
                            : 'Sigues sobre el trazado registrado.',
                      ),
                    ] else ...[
                      const SizedBox(height: 10),
                      _TripInfoTile(
                        icon: Icons.straighten_rounded,
                        title: 'Distancia a la siguiente parada',
                        detail: _distanceLabel(nextStop),
                      ),
                    ],
                    const SizedBox(height: 10),
                    _TripInfoTile(
                      icon: Icons.schedule_rounded,
                      title: 'Tiempo estimado de llegada',
                      detail: widget.route.nextArrivalMinutes == null
                          ? 'No disponible: no hay datos en tiempo real de la '
                              'unidad.'
                          : 'Llegada programada aproximada: '
                              '${widget.route.nextArrivalMinutes} min.',
                    ),
                    const SizedBox(height: 10),
                    SensorStatusCard(routeId: widget.route.id),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _SummaryChip(
                          icon: Icons.payments_outlined,
                          label: widget.route.fareLabel,
                        ),
                        if (widget.route.frequencyMinutes != null)
                          _SummaryChip(
                            icon: Icons.repeat_rounded,
                            label: 'Cada ${widget.route.frequencyMinutes} min',
                          ),
                        if (widget.route.status != null)
                          _SummaryChip(
                            icon: Icons.info_outline_rounded,
                            label: widget.route.status!.label,
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Estado de las paradas',
                      style: AppTypography.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    if (_stops.isEmpty)
                      const Text(
                        'La API no devolvió paradas para esta ruta.',
                        style: AppTypography.bodySmall,
                      )
                    else
                      for (var index = 0; index < _stops.length; index++)
                        _UpcomingStopTile(
                          stop: _stops[index],
                          state: update?.stops[index].state ??
                              (index == 0
                                  ? StopNavigationState.next
                                  : StopNavigationState.pending),
                          distanceMeters: update?.stops[index].distanceMeters,
                        ),
                    const SizedBox(height: 18),
                    AppPrimaryButton(
                      text: 'Finalizar viaje',
                      icon: Icons.stop_circle_outlined,
                      onPressed: _finishTrip,
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  String _trackingMessage() {
    if (_continuousTracking) {
      return 'Seguimiento activo, incluso con la app en segundo plano, '
          'mientras el viaje esté en curso.';
    }
    return 'Seguimiento activo mientras el viaje esté en curso.';
  }

  String _distanceLabel(RouteStop? nextStop) {
    if (_userLocation == null) {
      return 'Activa tu ubicación para calcular la distancia en línea recta.';
    }
    final navigationDistance = _navigationUpdate?.nextStopDistanceMeters;
    if (navigationDistance != null) {
      return '${MapUtils.formatDistance(navigationDistance / 1000)} '
          'hasta la siguiente parada (estimación por GPS).';
    }
    if (nextStop == null || !nextStop.hasValidCoordinates) {
      return 'No hay coordenadas de la siguiente parada.';
    }
    final distance = MapUtils.distanceKm(_userLocation!, nextStop.location);
    return '${MapUtils.formatDistance(distance)} en línea recta (estimación).';
  }
}

class _TripInfoTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final Widget? action;

  const _TripInfoTile({
    required this.icon,
    required this.title,
    required this.detail,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.inputBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.inputBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.bodyMedium.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  style: AppTypography.bodySmall.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _SummaryChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.tertiary.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppColors.tertiary),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.primary),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppTypography.bodySmall.copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _UpcomingStopTile extends StatelessWidget {
  final RouteStop stop;
  final StopNavigationState state;
  final double? distanceMeters;

  const _UpcomingStopTile({
    required this.stop,
    required this.state,
    this.distanceMeters,
  });

  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      StopNavigationState.completed => AppColors.secondary,
      StopNavigationState.atStop => AppColors.primary,
      StopNavigationState.approaching => AppColors.warning,
      StopNavigationState.next => AppColors.warning,
      StopNavigationState.pending => AppColors.neutralDark,
    };
    final isCurrent = state == StopNavigationState.atStop;
    final distanceLabel = distanceMeters == null
        ? null
        : MapUtils.formatDistance(distanceMeters! / 1000);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: color.withValues(alpha: 0.4)),
            ),
            child: Icon(
              state == StopNavigationState.completed
                  ? Icons.check_rounded
                  : Icons.place_rounded,
              size: 14,
              color: color,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stop.name,
                  style: AppTypography.bodyMedium.copyWith(
                    fontSize: 12,
                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.w500,
                  ),
                ),
                Text(
                  distanceLabel == null
                      ? state.label
                      : '${state.label} · $distanceLabel',
                  style: AppTypography.bodySmall.copyWith(fontSize: 10),
                ),
              ],
            ),
          ),
          if (stop.isAccessible)
            const Icon(
              Icons.accessible_rounded,
              size: 16,
              color: AppColors.secondary,
            ),
        ],
      ),
    );
  }
}
