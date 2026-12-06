import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/map/location_service.dart';
import '../../../../core/map/map_config.dart';
import '../../../../core/map/map_controller_service.dart';
import '../../../../core/map/map_view.dart';
import '../../../../core/map/models/app_map_marker.dart';
import '../../../../core/map/models/app_route_polyline.dart';
import '../../../../core/map/models/geo_point.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/app_buttons.dart';
import '../../../../core/widgets/app_states.dart';
import '../../../history/domain/journey_history_service.dart';
import '../../../trip/domain/stop_proximity_service.dart';
import '../../../trip/presentation/screens/trip_in_progress_screen.dart';
import '../../data/azure_catalog_remote_data_source.dart';
import '../../data/azure_route_repository.dart';
import '../../data/models/api_models.dart';
import '../../data/static_demo/static_demo_route_repository.dart';
import '../../data/static_demo/uttt_campus_data.dart';
import '../../domain/models/custom_map_route.dart';
import '../../domain/models/route_source.dart';
import '../../domain/models/route_stop.dart';
import '../../domain/models/transport_route.dart';
import '../../domain/repositories/route_repository.dart';
import '../widgets/parada_autocomplete_field.dart';
import '../widgets/route_card.dart';
import '../widgets/stop_detail_sheet.dart';
import 'route_detail_screen.dart';

/// Pantalla 6 – Buscador de rutas / Explorar con mapa interactivo.
class ExploreRoutesScreen extends StatefulWidget {
  final RouteRepository? repository;
  final AzureCatalogRemoteDataSource? catalogSource;
  final JourneyHistoryService? historyService;
  final LocationService? locationService;

  const ExploreRoutesScreen({
    super.key,
    this.repository,
    this.catalogSource,
    this.historyService,
    this.locationService,
  });

  @override
  State<ExploreRoutesScreen> createState() => _ExploreRoutesScreenState();
}

class _ExploreRoutesScreenState extends State<ExploreRoutesScreen> {
  late final RouteRepository _repository;
  late final JourneyHistoryService _historyService;
  late final LocationService _locationService;
  final StaticDemoRouteRepository _staticDemoRepository =
      const StaticDemoRouteRepository();
  final MapControllerService _mapController = MapControllerService();

  final TextEditingController _originController = TextEditingController();
  final TextEditingController _destinationController = TextEditingController();
  ParadaModel? _originParada;
  ParadaModel? _destinationParada;

  List<TransportRoute> _routes = const [];
  List<DestinoTuristicoModel> _destinos = const [];
  TransportRoute? _selectedRoute;
  TransportMode? _selectedMode;
  String? _detailLoadingId;
  GeoPoint? _userLocation;
  GeoPoint? _mapDestination;
  CustomMapRoute? _customRoute;
  bool _isBuildingCustomRoute = false;
  Timer? _proximityTimer;
  bool _arrivalNotified = false;
  StopProximityService _proximityService =
      StopProximityService(triggerRadiusMeters: 25);
  bool _isLoading = true;
  bool _isSearchExpanded = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? AzureRouteRepository();
    _historyService = widget.historyService ?? JourneyHistoryService.instance;
    _locationService =
        widget.locationService ?? const GeolocatorLocationService();
    // La carga inicial no debe centrar el mapa en una ruta arbitraria:
    // se conserva la vista general de CDMX e Hidalgo.
    _loadRoutes(fitMap: false);
    _loadDestinos();
  }

  Future<void> _loadDestinos() async {
    final catalog = widget.catalogSource ??
        (_repository is AzureRouteRepository
            ? AzureCatalogRemoteDataSource()
            : null);
    if (catalog == null) return;

    try {
      final destinos = await catalog.getDestinos();
      if (!mounted) return;
      setState(() => _destinos = destinos);
    } catch (_) {
      // Los destinos en el mapa son complementarios; no bloquean la carga de rutas.
    }
  }

  @override
  void dispose() {
    _proximityTimer?.cancel();
    _originController.dispose();
    _destinationController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _loadRoutes({
    bool recordSearch = false,
    bool fitMap = true,
  }) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final query = _destinationController.text.trim().isNotEmpty
        ? _destinationController.text
        : _originController.text;

    try {
      // Si el usuario eligió sugerencias de la API para ambas paradas,
      // buscar alternativas reales entre ellas; si no, usar la búsqueda por texto.
      final originId = _originParada?.id;
      final destinationId = _destinationParada?.id;
      final repository = _repository;
      final List<TransportRoute> apiRoutes;
      if (originId != null &&
          destinationId != null &&
          repository is AzureRouteRepository) {
        apiRoutes = await repository.searchAlternatives(
          paradaOrigenId: originId,
          paradaDestinoId: destinationId,
        );
      } else {
        apiRoutes = await repository.getRoutes(
          query: query,
          mode: _selectedMode,
        );
      }

      // Rutas UTTT: catálogo estático solo en memoria. Nunca se consultan ni
      // se envían a la API. Se muestran primero cuando el origen detectado o
      // escrito corresponde al campus.
      final staticRoutes = _resolveStaticDemoAlternatives();
      final routes = _mergeWithStaticDemo(staticRoutes, apiRoutes);
      if (!mounted) return;

      setState(() {
        _routes = routes;
        _selectedRoute = routes.isEmpty ? null : routes.first;
        _isLoading = false;
      });

      // Solo mostrar aviso de respaldo cuando las rutas provienen del
      // repositorio de demostración sin conexión (no de la demo estática).
      if (routes.any((route) => route.source == RouteSource.offlineDemo)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            content:
                Text('Sin conexión con la API. Mostrando datos de ejemplo.'),
          ),
        );
      }

      // El catálogo solo trae el resumen: cargar paradas y geometría reales
      // de la ruta seleccionada antes de dibujarla y de registrar la búsqueda.
      final selected = _selectedRoute;
      if (selected != null) {
        await _loadRouteDetail(selected, fitMap: false);
      }

      if (recordSearch) {
        _historyService.recordSearch(
          origin: _originController.text,
          destination: _destinationController.text,
          routeId: _selectedRoute?.id,
          routeCode: _selectedRoute?.code,
          isDemo: _selectedRoute?.isDemo ?? false,
        );
      }

      if (fitMap) {
        _fitSelectedRoute(
          padding: const EdgeInsets.fromLTRB(48, 96, 48, 160),
        );
      }
    } catch (e) {
      if (!mounted) return;
      final staticRoutes = _resolveStaticDemoAlternatives();
      setState(() {
        _isLoading = false;
        if (staticRoutes.isNotEmpty) {
          _errorMessage = null;
          _routes = staticRoutes;
          _selectedRoute = staticRoutes.first;
        } else {
          _errorMessage =
              'No pudimos cargar las rutas. Verifica tu conexión e inténtalo de nuevo.';
          _routes = const [];
          _selectedRoute = null;
        }
      });
      if (staticRoutes.isNotEmpty && fitMap) {
        _fitSelectedRoute();
      }
    }
  }

  /// Resuelve alternativas estáticas UTTT según el origen/destino escrito o
  /// la última ubicación GPS conocida. No hace peticiones de red.
  List<TransportRoute> _resolveStaticDemoAlternatives() {
    if (_selectedMode != null && _selectedMode != TransportMode.pedestrian) {
      return const [];
    }

    final originText = _originController.text.trim();
    final destinationText = _destinationController.text.trim();

    CampusPoint? origin =
        _staticDemoRepository.matchPointByName(originText)?.point;
    // Texto genérico del campus: se asume la entrada principal publicada.
    if (origin == null && _mentionsCampus(originText)) {
      origin = _staticDemoRepository.matchPointByName('Entrada UTTT')?.point;
    }
    if (origin == null && _userLocation != null) {
      final detected = _staticDemoRepository.matchPointByLocation(
        _userLocation!,
        radiusMeters: 120,
      );
      origin = detected?.point;
    }
    if (origin == null) return const [];

    final destination = destinationText.isEmpty
        ? null
        : _staticDemoRepository.matchPointByName(destinationText)?.point;

    // Si se escribió un destino que no pertenece al campus, no se ofrecen las
    // rutas estáticas UTTT para no mezclar catálogos.
    if (destinationText.isNotEmpty && destination == null) return const [];

    final resolvedOrigin = origin;
    final resolvedDestination = destination;
    final matches = _staticDemoRepository.routes.where((route) {
      if (route.originName != resolvedOrigin.name) return false;
      if (resolvedDestination == null) return true;
      return route.destinationName == resolvedDestination.name;
    }).toList(growable: false);

    return matches;
  }

  bool _mentionsCampus(String text) {
    if (text.isEmpty) return false;
    final normalized = text.toLowerCase();
    return normalized.contains('uttt') ||
        normalized.contains('campus') ||
        normalized.contains('universidad tecnologica');
  }

  List<TransportRoute> _mergeWithStaticDemo(
    List<TransportRoute> staticRoutes,
    List<TransportRoute> apiRoutes,
  ) {
    if (staticRoutes.isEmpty) return apiRoutes;
    final staticIds = staticRoutes.map((route) => route.id).toSet();
    return [
      ...staticRoutes,
      ...apiRoutes.where((route) => !staticIds.contains(route.id)),
    ];
  }

  List<TransportRoute> _staticDemoRoutesForOrigin(CampusPoint origin) {
    return _staticDemoRepository.routes
        .where((route) => route.originName == origin.name)
        .toList(growable: false);
  }

  void _fitSelectedRoute({EdgeInsets? padding}) {
    final route = _selectedRoute;
    if (route == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _mapController.fitPoints(
        route.polylinePoints,
        padding: padding ?? const EdgeInsets.all(48),
      );
    });
  }

  void _selectRoute(TransportRoute route) {
    setState(() => _selectedRoute = route);
    // Si el resumen aún no tiene paradas/geometría, hidratarlas desde la API
    // antes de ajustar la cámara. La ruta seleccionada conserva su id real.
    unawaited(_loadRouteDetail(route));
  }

  /// Carga paradas y geometría de [route] y sustituye el resumen en la lista.
  Future<void> _loadRouteDetail(
    TransportRoute route, {
    bool fitMap = true,
  }) async {
    if (route.isDemo || route.id.isEmpty) {
      if (fitMap) _fitSelectedRoute();
      return;
    }
    if (route.orderedStops.isNotEmpty || route.hasRegisteredGeometry) {
      if (fitMap) _fitSelectedRoute();
      return;
    }

    final id = route.id;
    setState(() => _detailLoadingId = id);

    TransportRoute? detail;
    try {
      detail = await _repository.getRouteById(id);
    } catch (_) {
      detail = null;
    }
    if (!mounted) return;

    final resolved = detail;
    final index = _routes.indexWhere((candidate) => candidate.id == id);
    setState(() {
      if (resolved != null) {
        if (index >= 0) {
          _routes = [..._routes]..[index] = resolved;
        }
        if (_selectedRoute?.id == id) {
          _selectedRoute = resolved;
        }
      }
      if (_detailLoadingId == id) _detailLoadingId = null;
    });

    if (fitMap && resolved != null && _selectedRoute?.id == id) {
      _fitSelectedRoute();
    }
  }

  void _swapLocations() {
    final origin = _originController.text;
    final originParada = _originParada;
    setState(() {
      _originController.text = _destinationController.text;
      _destinationController.text = origin;
      _originParada = _destinationParada;
      _destinationParada = originParada;
    });
  }

  Future<void> _useMyLocationAsOrigin() async {
    final result = await _locationService.requestCurrentPosition();
    if (!mounted) return;

    if (result.isGranted && result.position != null) {
      final position = result.position!;

      // Detección automática del origen en el campus UTTT: si el GPS ubica al
      // usuario dentro del radio de un punto publicado, se ofrecen las rutas
      // peatonales estáticas (solo en memoria) sin consultar la API.
      if (_mapDestination == null) {
        final detected = _staticDemoRepository.matchPointByLocation(
          position,
          radiusMeters: 120,
        );
        if (detected != null) {
          final staticRoutes = _staticDemoRoutesForOrigin(detected.point);
          if (staticRoutes.isNotEmpty) {
            setState(() {
              _userLocation = position;
              _originParada = null;
              _originController.text = detected.point.name;
              _routes = staticRoutes;
              _selectedRoute = staticRoutes.first;
              _errorMessage = null;
              _isLoading = false;
              _isSearchExpanded = false;
            });
            _fitSelectedRoute();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                behavior: SnackBarBehavior.floating,
                content: Text(
                  'Origen detectado: ${detected.point.name}. '
                  '${staticRoutes.length} rutas de demostración estática.',
                ),
              ),
            );
            return;
          }
        }
      }

      setState(() {
        _userLocation = position;
        _originParada = null;
        _arrivalNotified = false;
        _originController.text = 'Mi ubicación';
        if (_mapDestination != null) {
          _customRoute = CustomMapRoute.direct(
            origin: position,
            destination: _mapDestination!,
          );
        }
      });
      _evaluateMapDestinationProximity();
      if (_mapDestination != null) {
        _startProximityMonitoring();
        _fitCustomRoute();
        unawaited(
          _enrichCustomRouteWithBusTrackApi(
            origin: position,
            destination: _mapDestination!,
          ),
        );
      } else if (_selectedRoute == null ||
          _selectedRoute!.polylinePoints.isEmpty) {
        unawaited(_mapController.moveTo(position, zoom: 14.5));
      }
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.offline,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          result.message,
          style: AppTypography.bodyMedium.copyWith(
            color: AppColors.surfaceWhite,
          ),
        ),
      ),
    );
  }

  void _onMapTap(GeoPoint point) {
    final existingOrigin = _userLocation;
    setState(() {
      _mapDestination = point;
      _destinationParada = null;
      _arrivalNotified = false;
      _proximityService = StopProximityService(triggerRadiusMeters: 25);
      _destinationController.text =
          'Destino en mapa (${point.latitude.toStringAsFixed(4)}, ${point.longitude.toStringAsFixed(4)})';
      if (existingOrigin != null) {
        _customRoute = CustomMapRoute.direct(
          origin: existingOrigin,
          destination: point,
        );
      }
    });

    if (existingOrigin != null) {
      _evaluateMapDestinationProximity();
      _startProximityMonitoring();
      _fitCustomRoute();
      unawaited(
        _enrichCustomRouteWithBusTrackApi(
          origin: existingOrigin,
          destination: point,
        ),
      );
    } else {
      unawaited(_acquireLocationAndGenerateCustomRoute(point));
    }
  }

  Future<void> _acquireLocationAndGenerateCustomRoute(
    GeoPoint destination,
  ) async {
    final result = await _locationService.requestCurrentPosition();
    if (!mounted) return;
    if (_mapDestination?.latitude != destination.latitude ||
        _mapDestination?.longitude != destination.longitude) {
      return;
    }

    if (result.isGranted && result.position != null) {
      final position = result.position!;
      setState(() {
        _userLocation = position;
        _originParada = null;
        _arrivalNotified = false;
        _originController.text = 'Mi ubicación';
        _customRoute = CustomMapRoute.direct(
          origin: position,
          destination: destination,
        );
      });
      _evaluateMapDestinationProximity();
      _startProximityMonitoring();
      _fitCustomRoute();
      await _enrichCustomRouteWithBusTrackApi(
        origin: position,
        destination: destination,
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.secondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Text(
          '${result.message} Activa tu ubicación GPS para trazar la ruta personalizada.',
          style: AppTypography.bodySmall.copyWith(
            color: AppColors.surfaceWhite,
          ),
        ),
      ),
    );
  }

  Future<void> _enrichCustomRouteWithBusTrackApi({
    required GeoPoint origin,
    required GeoPoint destination,
  }) async {
    final repository = _repository;
    final catalog = widget.catalogSource ??
        (repository is AzureRouteRepository
            ? AzureCatalogRemoteDataSource()
            : null);
    if (catalog == null) return;

    setState(() => _isBuildingCustomRoute = true);
    try {
      final results = await Future.wait([
        catalog.getParadasCercanas(
          lat: origin.latitude,
          lng: origin.longitude,
          radioKm: 2.0,
        ),
        catalog.getParadasCercanas(
          lat: destination.latitude,
          lng: destination.longitude,
          radioKm: 2.0,
        ),
      ]);
      if (!mounted) return;

      final originStops = results[0];
      final destStops = results[1];
      TransportRoute? matched;
      ParadaModel? originStop;
      ParadaModel? destStop;

      if (originStops.isNotEmpty &&
          destStops.isNotEmpty &&
          originStops.first.id != destStops.first.id &&
          repository is AzureRouteRepository) {
        originStop = originStops.first;
        destStop = destStops.first;
        final alternatives = await repository.searchAlternatives(
          paradaOrigenId: originStop.id,
          paradaDestinoId: destStop.id,
        );
        if (alternatives.isNotEmpty) {
          matched = await repository.getRouteById(alternatives.first.id) ??
              alternatives.first;
        }
      }
      if (!mounted) return;
      if (_userLocation != origin || _mapDestination != destination) {
        setState(() => _isBuildingCustomRoute = false);
        return;
      }

      final direct = CustomMapRoute.direct(
        origin: origin,
        destination: destination,
      );
      setState(() {
        _isBuildingCustomRoute = false;
        if (matched != null && originStop != null && destStop != null) {
          final originStopPoint =
              GeoPoint(originStop.latitud, originStop.longitud);
          final destStopPoint = GeoPoint(destStop.latitud, destStop.longitud);
          _customRoute = CustomMapRoute(
            origin: origin,
            destination: destination,
            directDistanceKm: matched.distanceKm ?? direct.directDistanceKm,
            estimatedWalkingMinutes: matched.estimatedDurationMinutes ??
                direct.estimatedWalkingMinutes,
            matchedRoute: matched,
            originStopName: originStop.nombre,
            destinationStopName: destStop.nombre,
            walkToOriginStop:
                originStopPoint.isUsable ? [origin, originStopPoint] : const [],
            walkFromDestinationStop: destStopPoint.isUsable
                ? [destStopPoint, destination]
                : const [],
          );
          _selectedRoute = matched;
        }
      });
      if (matched != null) _fitCustomRoute();
    } catch (_) {
      if (mounted) setState(() => _isBuildingCustomRoute = false);
    }
  }

  void _fitCustomRoute() {
    final custom = _customRoute;
    if (custom == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _mapController.fitPoints(
        custom.allPoints,
        padding: const EdgeInsets.fromLTRB(48, 96, 48, 220),
      );
    });
  }

  void _clearCustomRoute() {
    _proximityTimer?.cancel();
    _proximityTimer = null;
    setState(() {
      _mapDestination = null;
      _customRoute = null;
      _arrivalNotified = false;
      _isBuildingCustomRoute = false;
      if (_destinationController.text.startsWith('Destino en mapa')) {
        _destinationController.clear();
      }
    });
  }

  void _startProximityMonitoring() {
    _proximityTimer?.cancel();
    if (_mapDestination == null) return;
    _proximityTimer = Timer.periodic(const Duration(seconds: 3), (_) async {
      if (!mounted || _mapDestination == null || _arrivalNotified) {
        _proximityTimer?.cancel();
        return;
      }
      final result = await _locationService.requestCurrentPosition();
      if (!mounted || !result.isGranted || result.position == null) return;
      setState(() => _userLocation = result.position);
      _evaluateMapDestinationProximity();
    });
  }

  void _evaluateMapDestinationProximity() {
    final userLocation = _userLocation;
    final destination = _mapDestination;
    if (userLocation == null || destination == null || _arrivalNotified) {
      return;
    }
    final alert = _proximityService.evaluate(
      userLocation,
      [
        RouteStop(
          id: 'custom-map-destination',
          name: 'Destino marcado',
          location: destination,
          order: 1,
        ),
      ],
    );
    if (alert == null) return;

    _arrivalNotified = true;
    _proximityTimer?.cancel();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.success,
        content: Text(
          'Llegaste a tu destino (${(alert.distanceKm * 1000).round()} m).',
          style: AppTypography.bodyMedium.copyWith(
            color: AppColors.surfaceWhite,
          ),
        ),
      ),
    );
  }

  List<AppMapMarker> _buildMapMarkers(TransportRoute? route) {
    final custom = _customRoute;
    final effectiveRoute = custom != null ? custom.matchedRoute : route;

    final markers = effectiveRoute == null
        ? <AppMapMarker>[]
        : _buildMarkers(effectiveRoute).toList();
    if (effectiveRoute == null && _userLocation != null) {
      markers.add(
        AppMapMarker(
          id: 'user-location',
          point: _userLocation!,
          label: 'Tu ubicación',
          kind: AppMapMarkerKind.userLocation,
        ),
      );
    }
    if (_mapDestination != null) {
      markers.add(
        AppMapMarker(
          id: 'custom-map-destination',
          point: _mapDestination!,
          label: 'Destino marcado',
          kind: AppMapMarkerKind.destination,
        ),
      );
    }
    if (custom == null) {
      for (final destino in _destinos) {
        final point = GeoPoint(destino.latitud, destino.longitud);
        if (!point.isUsable) continue;
        final subtitle = [
          if (destino.categoria.isNotEmpty) destino.categoria,
          if (destino.municipio != null && destino.municipio!.isNotEmpty)
            destino.municipio!,
        ].join(' · ');
        markers.add(
          AppMapMarker(
            id: 'destino-${destino.id}',
            point: point,
            label: destino.nombre,
            subtitle: subtitle.isEmpty ? null : subtitle,
            kind: AppMapMarkerKind.touristDestination,
          ),
        );
      }
    }
    return markers;
  }

  void _showDestinationSheet(DestinoTuristicoModel destino) {
    final point = GeoPoint(destino.latitud, destino.longitud);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.surfaceWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                const SizedBox(height: 14),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.tertiary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.place_rounded,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(destino.nombre,
                              style: AppTypography.titleMedium),
                          if (destino.categoria.isNotEmpty ||
                              (destino.municipio?.isNotEmpty ?? false))
                            Text(
                              [
                                if (destino.categoria.isNotEmpty)
                                  destino.categoria,
                                if (destino.municipio != null &&
                                    destino.municipio!.isNotEmpty)
                                  destino.municipio!,
                              ].join(' · '),
                              style: AppTypography.bodySmall,
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (destino.descripcion != null &&
                    destino.descripcion!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(destino.descripcion!, style: AppTypography.bodySmall),
                ],
                if (destino.horarioVisita != null &&
                    destino.horarioVisita!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Horario: ${destino.horarioVisita!}',
                    style: AppTypography.bodySmall.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                AppPrimaryButton(
                  text: 'Trazar ruta a este destino',
                  icon: Icons.directions_rounded,
                  height: 46,
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    if (point.isUsable) {
                      _onMapTap(point);
                      setState(() {
                        _destinationController.text = destino.nombre;
                      });
                    } else {
                      setState(() {
                        _destinationController.text = destino.nombre;
                      });
                      _loadRoutes(recordSearch: true);
                    }
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<AppRoutePolyline> _buildMapPolylines(TransportRoute? route) {
    final custom = _customRoute;
    if (custom != null) {
      final matched = custom.matchedRoute;
      if (matched != null) {
        return [
          if (custom.walkToOriginStop.length >= 2)
            AppRoutePolyline(
              id: 'custom-walk-origin',
              points: custom.walkToOriginStop,
              color: AppColors.secondary,
              strokeWidth: 4.0,
              isApproximate: true,
            ),
          AppRoutePolyline(
            id: matched.id,
            points: matched.polylinePoints,
            color: AppColors.primary,
            isApproximate: !matched.hasRegisteredGeometry,
          ),
          if (custom.walkFromDestinationStop.length >= 2)
            AppRoutePolyline(
              id: 'custom-walk-destination',
              points: custom.walkFromDestinationStop,
              color: AppColors.secondary,
              strokeWidth: 4.0,
              isApproximate: true,
            ),
        ];
      }
      return [
        AppRoutePolyline(
          id: 'custom-local-route',
          points: [custom.origin, custom.destination],
          color: AppColors.secondary,
          isApproximate: true,
        ),
      ];
    }

    final polylines = <AppRoutePolyline>[
      if (route != null)
        AppRoutePolyline(
          id: route.id,
          points: route.polylinePoints,
          color: AppColors.primary,
          isApproximate: !route.hasRegisteredGeometry,
        ),
      if (_userLocation != null && _mapDestination != null)
        AppRoutePolyline(
          id: 'custom-local-route',
          points: [_userLocation!, _mapDestination!],
          color: AppColors.secondary,
          isApproximate: true,
        ),
    ];
    return polylines;
  }

  void _openRouteDetail(TransportRoute route) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => RouteDetailScreen(
          route: route,
          repository: _repository,
          historyService: _historyService,
          locationService: _locationService,
        ),
      ),
    );
  }

  List<AppMapMarker> _buildMarkers(TransportRoute route) {
    final markers = <AppMapMarker>[];
    final ordered = route.orderedStops;

    if (route.originPoint != null) {
      markers.add(
        AppMapMarker(
          id: '${route.id}-origin',
          point: route.originPoint!,
          label: route.originName,
          kind: AppMapMarkerKind.origin,
        ),
      );
    }
    if (route.destinationPoint != null) {
      markers.add(
        AppMapMarker(
          id: '${route.id}-destination',
          point: route.destinationPoint!,
          label: route.destinationName,
          kind: AppMapMarkerKind.destination,
        ),
      );
    }

    for (final stop in ordered) {
      if (!stop.hasValidCoordinates) continue;
      if (stop.order == ordered.first.order) continue;
      if (stop.order == ordered.last.order) continue;
      markers.add(
        AppMapMarker(
          id: stop.id,
          point: stop.location,
          label: stop.name,
          kind: AppMapMarkerKind.stop,
          subtitle: 'Parada ${stop.order}',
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

  @override
  Widget build(BuildContext context) {
    final selectedRoute = _selectedRoute;

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              Positioned.fill(
                child: AppMapView(
                  controllerService: _mapController,
                  // Vista inicial neutral que abarca CDMX e Hidalgo. No depende
                  // de permisos GPS ni de una parada o ruta arbitraria.
                  fitPoints: MapConfig.coverageBoundsCorners,
                  markers: _buildMapMarkers(selectedRoute),
                  polylines: _buildMapPolylines(selectedRoute),
                  onMapTap: _onMapTap,
                  onMarkerTap: (marker) {
                    if (marker.kind == AppMapMarkerKind.userLocation) return;
                    if (marker.kind == AppMapMarkerKind.touristDestination) {
                      final destino = _destinos
                          .where((d) => 'destino-${d.id}' == marker.id)
                          .firstOrNull;
                      if (destino != null) {
                        _showDestinationSheet(destino);
                        return;
                      }
                    }
                    final route = _selectedRoute;
                    if (route != null) {
                      final stop = route.orderedStops
                          .where((s) =>
                              s.id == marker.id || marker.id.contains(s.id))
                          .firstOrNull;
                      if (stop != null) {
                        showModalBottomSheet<void>(
                          context: context,
                          backgroundColor: Colors.transparent,
                          builder: (_) => StopDetailSheet(
                            stop: stop,
                            routeName: route.name,
                            companyName: route.companyName,
                            fareMxn: route.fareMxn,
                            scheduleText: '05:30 - 23:00',
                            onSetAsOrigin: () {
                              _originController.text = stop.name;
                              Navigator.of(context).pop();
                              _loadRoutes(recordSearch: true);
                            },
                            onSetAsDestination: () {
                              _destinationController.text = stop.name;
                              Navigator.of(context).pop();
                              _loadRoutes(recordSearch: true);
                            },
                          ),
                        );
                        return;
                      }
                    }
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        content: Text(marker.label),
                      ),
                    );
                  },
                ),
              ),
              Positioned(
                right: 12,
                bottom: constraints.maxHeight * 0.22 + 12,
                child: _buildMapControls(),
              ),
              if (_isLoading)
                const Positioned.fill(
                  child: IgnorePointer(
                    ignoring: true,
                    child: Center(child: CircularProgressIndicator()),
                  ),
                ),
              DraggableScrollableSheet(
                initialChildSize: _errorMessage != null ? 0.26 : 0.20,
                minChildSize: 0.12,
                maxChildSize: 0.82,
                builder: (context, scrollController) {
                  return _buildResultsSheet(scrollController);
                },
              ),
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: _isSearchExpanded
                            ? _buildSearchPanel()
                            : _buildCollapsedSearchBar(),
                      ),
                      if (_customRoute != null && !_isSearchExpanded) ...[
                        const SizedBox(height: 8),
                        _buildCustomRouteCard(_customRoute!),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCollapsedSearchBar() {
    final origin = _originController.text.trim();
    final destination = _destinationController.text.trim();
    final hasQuery = origin.isNotEmpty || destination.isNotEmpty;

    return Material(
      key: const ValueKey('collapsed-search-bar'),
      color: AppColors.surfaceWhite,
      elevation: 4,
      shadowColor: const Color(0x22000000),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => setState(() => _isSearchExpanded = true),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.inputBorder),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                color: AppColors.primary,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!hasQuery)
                      Text(
                        '¿A dónde vas? · Buscar ruta',
                        style: AppTypography.bodyMedium.copyWith(
                          color: AppColors.neutralDark.withValues(alpha: 0.72),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      )
                    else ...[
                      if (origin.isNotEmpty)
                        Text(
                          origin,
                          style: AppTypography.bodySmall.copyWith(
                            color: AppColors.secondary,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      if (destination.isNotEmpty)
                        Text(
                          destination,
                          style: AppTypography.bodyMedium.copyWith(
                            color: AppColors.neutralDark,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Usar mi ubicación como origen',
                icon: const Icon(
                  Icons.my_location_rounded,
                  size: 20,
                  color: AppColors.secondary,
                ),
                onPressed: _useMyLocationAsOrigin,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                tooltip: 'Mostrar buscador de rutas',
                icon: const Icon(
                  Icons.tune_rounded,
                  size: 20,
                  color: AppColors.primary,
                ),
                onPressed: () => setState(() => _isSearchExpanded = true),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchPanel() {
    return Container(
      key: const ValueKey('expanded-search-panel'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceWhite,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.inputBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Explorar rutas',
                  style: AppTypography.titleMedium,
                ),
              ),
              IconButton(
                tooltip: 'Minimizar buscador',
                onPressed: () => setState(() => _isSearchExpanded = false),
                icon: const Icon(
                  Icons.keyboard_arrow_up_rounded,
                  color: AppColors.neutralDark,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  children: [
                    ParadaAutocompleteField(
                      controller: _originController,
                      hint: 'Origen',
                      icon: Icons.trip_origin_rounded,
                      iconColor: AppColors.success,
                      onSubmitted: (_) => _loadRoutes(recordSearch: true),
                      onParadaSelected: (parada) =>
                          setState(() => _originParada = parada),
                      trailing: IconButton(
                        tooltip: 'Usar mi ubicación como origen',
                        icon: const Icon(
                          Icons.my_location_rounded,
                          size: 18,
                          color: AppColors.secondary,
                        ),
                        onPressed: _useMyLocationAsOrigin,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ParadaAutocompleteField(
                      controller: _destinationController,
                      hint: 'Destino',
                      icon: Icons.flag_rounded,
                      iconColor: AppColors.primary,
                      onSubmitted: (_) => _loadRoutes(recordSearch: true),
                      onParadaSelected: (parada) =>
                          setState(() => _destinationParada = parada),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                tooltip: 'Intercambiar origen y destino',
                onPressed: _swapLocations,
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.inputBackground,
                  side: const BorderSide(color: AppColors.inputBorder),
                ),
                icon: const Icon(
                  Icons.swap_vert_rounded,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 44,
            child: AppPrimaryButton(
              text: 'Buscar rutas',
              icon: Icons.search_rounded,
              height: 44,
              onPressed: _isLoading
                  ? null
                  : () {
                      setState(() => _isSearchExpanded = false);
                      _loadRoutes(recordSearch: true);
                    },
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _ModeChip(
                  label: 'Todas',
                  selected: _selectedMode == null,
                  onSelected: () {
                    setState(() => _selectedMode = null);
                    _loadRoutes();
                  },
                ),
                for (final mode in TransportMode.values) ...[
                  const SizedBox(width: 6),
                  _ModeChip(
                    label: mode.label,
                    selected: _selectedMode == mode,
                    onSelected: () {
                      setState(() => _selectedMode = mode);
                      _loadRoutes();
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapControls() {
    return Column(
      children: [
        _MapControlButton(
          icon: Icons.add_rounded,
          tooltip: 'Acercar',
          onPressed: _mapController.zoomIn,
        ),
        const SizedBox(height: 8),
        _MapControlButton(
          icon: Icons.remove_rounded,
          tooltip: 'Alejar',
          onPressed: _mapController.zoomOut,
        ),
        const SizedBox(height: 8),
        _MapControlButton(
          icon: Icons.center_focus_strong_rounded,
          tooltip: 'Centrar ruta',
          onPressed: () {
            if (_customRoute != null) {
              _fitCustomRoute();
            } else {
              _fitSelectedRoute();
            }
          },
        ),
      ],
    );
  }

  Widget _buildCustomRouteCard(CustomMapRoute custom) {
    final matched = custom.matchedRoute;
    final badgeText = matched != null
        ? '${matched.code} · ${custom.distanceLabel}'
        : '${custom.distanceLabel} · ~${custom.estimatedWalkingMinutes} min';

    final subtitleText = matched != null
        ? 'GPS → ${custom.originStopName ?? 'Parada'} → '
            '${custom.destinationStopName ?? 'Parada'} → Punto marcado'
        : 'Trazo directo desde GPS al punto marcado en el mapa';

    return Material(
      key: const ValueKey('custom-route-card'),
      color: AppColors.surfaceWhite,
      elevation: 6,
      shadowColor: const Color(0x24000000),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppColors.secondary.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.alt_route_rounded,
                  color: AppColors.secondary,
                  size: 18,
                ),
                const SizedBox(width: 6),
                const Expanded(
                  child: Text(
                    'Ruta personalizada',
                    style: AppTypography.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.tertiary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeText,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 10,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Limpiar ruta personalizada',
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: _clearCustomRoute,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              subtitleText,
              style: AppTypography.bodySmall,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if (_isBuildingCustomRoute) ...[
              const SizedBox(height: 6),
              const LinearProgressIndicator(minHeight: 2),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _fitCustomRoute,
                    icon:
                        const Icon(Icons.center_focus_strong_rounded, size: 16),
                    label: const Text('Centrar'),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TripInProgressScreen(
                            route: custom.toTripRoute(),
                            historyService: _historyService,
                            locationService: _locationService,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.directions_rounded, size: 16),
                    label: const Text('Iniciar viaje'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.surfaceWhite,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsSheet(ScrollController scrollController) {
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
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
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
              const Expanded(
                child: Text(
                  'Rutas encontradas',
                  style: AppTypography.titleMedium,
                ),
              ),
              Text(
                '${_routes.length}',
                style: AppTypography.bodySmall.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Toca una ruta para verla en el mapa.',
            style: AppTypography.bodySmall,
          ),
          const SizedBox(height: 12),
          if (_errorMessage != null)
            OfflineStateWidget(
              message: _errorMessage!,
              onRetry: () => _loadRoutes(),
            )
          else if (!_isLoading && _routes.isEmpty)
            EmptyStateWidget(
              title: 'Sin rutas para esta búsqueda',
              message: 'Prueba con otro destino, cambia el filtro o limpia los '
                  'campos de búsqueda.',
              icon: Icons.route_rounded,
              actionLabel: 'Limpiar filtros',
              onActionPressed: () {
                _originController.clear();
                _destinationController.clear();
                setState(() {
                  _selectedMode = null;
                  _originParada = null;
                  _destinationParada = null;
                });
                _loadRoutes();
              },
            )
          else
            for (final route in _routes) ...[
              AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity:
                    route.id == _selectedRoute?.id || _selectedRoute == null
                        ? 1.0
                        : 0.55,
                child: RouteCard(
                  route: route,
                  isSelected: route.id == _selectedRoute?.id,
                  onSelect: () => _selectRoute(route),
                  onDetail: () => _openRouteDetail(route),
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      labelStyle: AppTypography.bodySmall.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: selected ? AppColors.surfaceWhite : AppColors.neutralDark,
      ),
      selectedColor: AppColors.primary,
      backgroundColor: AppColors.inputBackground,
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.inputBorder,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      showCheckmark: false,
    );
  }
}

class _MapControlButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _MapControlButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceWhite,
      shape: const CircleBorder(),
      elevation: 2,
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, color: AppColors.neutralDark, size: 20),
      ),
    );
  }
}
