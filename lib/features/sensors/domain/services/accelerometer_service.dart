import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/json_utils.dart';
import '../models/sensor_sample.dart';

/// Fábrica del flujo de eventos del acelerómetro físico.
///
/// Se inyecta en pruebas para poder emitir muestras deterministas sin depender
/// del hardware; en producción usa `accelerometerEventStream` de `sensors_plus`.
typedef AccelerometerStreamFactory = Stream<AccelerometerEvent> Function();

/// Servicio de captura real del acelerómetro y clasificación local de patrones.
///
/// - Requiere consentimiento explícito y revocable ([grantConsent] /
///   [revokeConsent]).
/// - Lee el sensor físico del dispositivo mediante `sensors_plus`.
/// - La clasificación local es **orientativa**: una "posible detención" es solo
///   una candidata y nunca equivale a una parada oficial confirmada.
class AccelerometerService extends ChangeNotifier {
  static final AccelerometerService _instance =
      AccelerometerService._internal();
  factory AccelerometerService() => _instance;

  AccelerometerService._internal() : _streamFactory = _defaultStreamFactory;

  /// Constructor para pruebas: permite inyectar un flujo sintético de muestras.
  @visibleForTesting
  AccelerometerService.forTesting({AccelerometerStreamFactory? streamFactory})
      : _streamFactory = streamFactory ?? _defaultStreamFactory;

  static Stream<AccelerometerEvent> _defaultStreamFactory() =>
      accelerometerEventStream(
        samplingPeriod: const Duration(milliseconds: samplingIntervalMs),
      );

  /// Intervalo nominal de muestreo enviado al modelo ML (5 Hz).
  static const int samplingIntervalMs = 200;

  /// Tamaño máximo de la ventana en memoria.
  static const int maxSamples = 30;

  /// Mínimo de muestras para emitir una clasificación.
  static const int minSamplesForClassification = 5;

  final AccelerometerStreamFactory _streamFactory;
  final ApiClient _apiClient = ApiClient();

  bool _hasConsent = false;
  bool _isActive = false;
  StreamSubscription<AccelerometerEvent>? _subscription;
  DateTime? _lastSampleAt;
  String? _sensorError;
  String? _lastSubmitError;
  String? _viajeId;

  // Buffer circular pequeño de muestras (máximo [maxSamples] en memoria)
  final List<SensorSample> _samplesBuffer = [];
  ClassificationResult _currentResult = const ClassificationResult(
    pattern: MovementPattern.dispositivoEnReposo,
    confidence: 1.0,
    isStopCandidate: false,
    explanation: 'Sensor en espera o reposo inicial',
  );

  bool get hasConsent => _hasConsent;
  bool get isActive => _isActive;

  /// El servicio ya no genera datos sintéticos: siempre lee el sensor físico.
  bool get isSimulated => false;

  /// Error del sensor físico, si no está disponible en el dispositivo.
  String? get sensorError => _sensorError;

  /// Error del último envío de telemetría, si ocurrió.
  String? get lastSubmitError => _lastSubmitError;

  ClassificationResult get currentResult => _currentResult;
  List<SensorSample> get recentSamples => List.unmodifiable(_samplesBuffer);

  /// Otorga el consentimiento expreso y voluntario del usuario.
  void grantConsent() {
    _hasConsent = true;
    notifyListeners();
  }

  /// Revoca el consentimiento y detiene la recolección inmediatamente.
  void revokeConsent() {
    _hasConsent = false;
    stop();
    _samplesBuffer.clear();
    notifyListeners();
  }

  /// Inicia la captura de muestras solo si existe consentimiento previo.
  void start() {
    if (!_hasConsent || _isActive) return;

    _isActive = true;
    _sensorError = null;
    _lastSubmitError = null;
    _lastSampleAt = null;
    _viajeId = 'viaje-auto-${DateTime.now().millisecondsSinceEpoch}';
    _samplesBuffer.clear();

    try {
      _subscription?.cancel();
      _subscription = _streamFactory().listen(
        _onAccelerometerEvent,
        onError: (Object error, StackTrace stackTrace) => _onSensorError(),
        cancelOnError: false,
      );
    } catch (_) {
      _onSensorError();
    }

    notifyListeners();
  }

  /// Detiene la captura del sensor inmediatamente.
  void stop() {
    _subscription?.cancel();
    _subscription = null;
    _isActive = false;
    _lastSampleAt = null;
    notifyListeners();
  }

  /// Procesa un evento real del acelerómetro, aplicando el muestreo a 5 Hz.
  void _onAccelerometerEvent(AccelerometerEvent event) {
    if (!_isActive) return;

    final sampleTime = event.timestamp;
    final previous = _lastSampleAt;
    if (previous != null &&
        sampleTime.difference(previous).inMilliseconds <
            samplingIntervalMs - 10) {
      return;
    }
    _lastSampleAt = sampleTime;

    _samplesBuffer.add(SensorSample(
      x: event.x,
      y: event.y,
      z: event.z,
      timestamp: sampleTime,
    ));
    if (_samplesBuffer.length > maxSamples) {
      _samplesBuffer.removeAt(0);
    }

    _classifyCurrentWindow();
  }

  /// Maneja la ausencia de sensor o un fallo del complemento nativo.
  void _onSensorError() {
    _sensorError =
        'No se pudo acceder al acelerómetro del dispositivo. Verifica que el '
        'sensor esté disponible o vuelve a intentarlo.';
    _subscription?.cancel();
    _subscription = null;
    _isActive = false;
    notifyListeners();
  }

  /// Procesa la ventana actual de muestras para clasificar el patrón.
  void _classifyCurrentWindow() {
    if (_samplesBuffer.length < minSamplesForClassification) return;

    // Calcular desviación estándar de la magnitud
    final magnitudes = _samplesBuffer.map((s) => s.magnitude).toList();
    final mean = magnitudes.reduce((a, b) => a + b) / magnitudes.length;
    final variance =
        magnitudes.map((m) => math.pow(m - mean, 2)).reduce((a, b) => a + b) /
            magnitudes.length;
    final stdDev = math.sqrt(variance);

    final MovementPattern pattern;
    final double confidence;
    final bool isStop;
    final String explanation;

    if (stdDev < 0.25) {
      pattern = MovementPattern.dispositivoEnReposo;
      confidence = 0.94;
      isStop = true;
      explanation =
          'Varianza mínima en la ventana: el dispositivo está prácticamente '
          'inmóvil. Posible parada candidata, no confirmada oficialmente.';
    } else if (stdDev < 0.65) {
      pattern = MovementPattern.movimientoContinuo;
      confidence = 0.88;
      isStop = false;
      explanation =
          'Aceleración estable compatible con un desplazamiento continuo.';
    } else if (stdDev < 1.4) {
      pattern = MovementPattern.cambioDeMovimiento;
      confidence = 0.82;
      isStop = false;
      explanation =
          'Variaciones compatibles con maniobras, frenados suaves o curvas.';
    } else {
      pattern = MovementPattern.posibleDetencion;
      confidence = 0.86;
      isStop = true;
      explanation =
          'Desaceleración marcada: posible detención en aproximación. Es una '
          'candidata del modelo, no una parada oficial confirmada.';
    }

    _currentResult = ClassificationResult(
      pattern: pattern,
      confidence: confidence,
      isStopCandidate: isStop,
      explanation: explanation,
    );

    notifyListeners();
  }

  /// Envía un lote de telemetría inercial real a la API (EP-ML-01..07).
  ///
  /// Opcionalmente adjunta la referencia de ubicación del teléfono para que el
  /// backend pueda proponer una parada candidata. Devuelve `true` si la API
  /// procesó el lote.
  Future<bool> submitBatchIfAuthorized(
    String routeId, {
    String? viajeId,
    double? latitudReferencia,
    double? longitudReferencia,
    String? nombreParadaSugerido,
  }) async {
    if (!_hasConsent || _samplesBuffer.isEmpty) return false;

    try {
      final firstTimestamp = _samplesBuffer.first.timestamp;
      final muestras = _samplesBuffer.map((s) {
        final relativeMs =
            s.timestamp.difference(firstTimestamp).inMilliseconds;
        return {
          'TimestampRelativoMs': relativeMs < 0 ? 0 : relativeMs,
          'AccelX': s.x,
          'AccelY': s.y,
          'AccelZ': s.z,
        };
      }).toList();

      final payload = <String, dynamic>{
        'ViajeId': viajeId ??
            _viajeId ??
            'viaje-auto-${DateTime.now().millisecondsSinceEpoch}',
        'RutaId': routeId,
        'IntervaloMuestreoMs': samplingIntervalMs,
        'Muestras': muestras,
      };
      if (latitudReferencia != null && longitudReferencia != null) {
        payload['LatitudReferencia'] = latitudReferencia;
        payload['LongitudReferencia'] = longitudReferencia;
      }
      if (nombreParadaSugerido != null && nombreParadaSugerido.isNotEmpty) {
        payload['NombreParadaSugerido'] = nombreParadaSugerido;
      }

      // El endpoint devuelve la inferencia del servicio ML. Se refleja en el
      // estado para no descartar la clasificación del servidor.
      final response = await _apiClient.post(
        ApiConfig.sensoresLotes,
        data: payload,
      );
      _lastSubmitError = null;
      final data = asJsonMap(response.data);
      if (data != null) {
        final clasificacion = jsonString(data, 'clasificacionPrincipal') ??
            jsonString(data, 'clasificacion') ??
            'DESCONOCIDA';
        final confianza = jsonDouble(data, 'confianzaGlobal') ??
            jsonDouble(data, 'confianza') ??
            0.0;
        final severidad =
            jsonInt(data, 'severidadMaxima') ?? jsonInt(data, 'severidad') ?? 0;
        final esParada = clasificacion.toUpperCase().contains('PARADA');
        _currentResult = ClassificationResult(
          pattern: esParada
              ? MovementPattern.posibleDetencion
              : MovementPattern.movimientoContinuo,
          confidence: confianza,
          isStopCandidate: esParada,
          explanation: 'Clasificación del servicio ML: $clasificacion '
              '(confianza ${(confianza * 100).toStringAsFixed(0)}%, '
              'severidad $severidad). '
              '${esParada ? 'Parada candidata, no confirmada oficialmente.' : ''}',
        );
        notifyListeners();
      }
      return true;
    } catch (error) {
      // Tolerancia: si la API no está disponible o el lote no pudo procesarse,
      // no interrumpe la navegación del usuario, pero se expone el error.
      _lastSubmitError =
          'No se pudo enviar la telemetría: ${error.runtimeType}';
      notifyListeners();
      return false;
    }
  }
}
