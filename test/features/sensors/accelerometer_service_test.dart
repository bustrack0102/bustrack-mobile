import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:bustrack_mobile/features/sensors/domain/models/sensor_sample.dart';
import 'package:bustrack_mobile/features/sensors/domain/services/accelerometer_service.dart';
import 'package:sensors_plus/sensors_plus.dart';

AccelerometerService _idleService() => AccelerometerService.forTesting(
      streamFactory: () => const Stream<AccelerometerEvent>.empty(),
    );

void main() {
  group('AccelerometerService Tests', () {
    late AccelerometerService service;

    setUp(() {
      service = _idleService();
      service.revokeConsent();
    });

    tearDown(() => service.dispose());

    test('1. Inicialmente no tiene consentimiento ni está activo', () {
      expect(service.hasConsent, isFalse);
      expect(service.isActive, isFalse);
      expect(service.isSimulated, isFalse);
    });

    test('2. No inicia captura si no se ha otorgado consentimiento', () {
      service.start();
      expect(service.isActive, isFalse);
    });

    test('3. Otorga consentimiento e inicia captura', () {
      service.grantConsent();
      expect(service.hasConsent, isTrue);

      service.start();
      expect(service.isActive, isTrue);

      service.stop();
      expect(service.isActive, isFalse);
    });

    test('4. Revocar consentimiento detiene captura y limpia estado', () {
      service.grantConsent();
      service.start();
      expect(service.isActive, isTrue);

      service.revokeConsent();
      expect(service.hasConsent, isFalse);
      expect(service.isActive, isFalse);
      expect(service.recentSamples, isEmpty);
    });

    test('5. SensorSample calcula magnitud euclidiana correctamente', () {
      final sample = SensorSample(
        x: 3.0,
        y: 4.0,
        z: 0.0,
        timestamp: DateTime.now(),
      );
      expect(sample.magnitude, closeTo(5.0, 0.001));
    });

    test('6. Captura muestras reales del flujo del sensor', () async {
      final controller = StreamController<AccelerometerEvent>();
      final realService = AccelerometerService.forTesting(
        streamFactory: () => controller.stream,
      );
      addTearDown(() async {
        realService.dispose();
        await controller.close();
      });

      realService.grantConsent();
      realService.start();

      final base = DateTime(2026, 1, 1, 8);
      for (var i = 0; i < 10; i++) {
        controller.add(AccelerometerEvent(
          0.01 * (i.isEven ? 1 : -1),
          0.01,
          9.8,
          base.add(Duration(milliseconds: 200 * i)),
        ));
      }
      await Future<void>.delayed(Duration.zero);

      expect(realService.isActive, isTrue);
      expect(realService.recentSamples.length, 10);
      expect(realService.recentSamples.first.x, closeTo(0.01, 0.0001));
      expect(realService.currentResult.pattern,
          MovementPattern.dispositivoEnReposo);
      expect(realService.currentResult.explanation, isNot(contains('Simul')));
    });

    test('7. Ventana con alta variación clasifica posible detención', () async {
      final controller = StreamController<AccelerometerEvent>();
      final realService = AccelerometerService.forTesting(
        streamFactory: () => controller.stream,
      );
      addTearDown(() async {
        realService.dispose();
        await controller.close();
      });

      realService.grantConsent();
      realService.start();

      final base = DateTime(2026, 1, 1, 9);
      for (var i = 0; i < 8; i++) {
        controller.add(AccelerometerEvent(
          0,
          0,
          i.isEven ? 9.8 : 1.0,
          base.add(Duration(milliseconds: 200 * i)),
        ));
      }
      await Future<void>.delayed(Duration.zero);

      expect(
          realService.currentResult.pattern, MovementPattern.posibleDetencion);
      expect(realService.currentResult.isStopCandidate, isTrue);
      expect(realService.currentResult.explanation,
          contains('no una parada oficial confirmada'));
    });

    test('8. Aplica muestreo de 5 Hz descartando eventos muy seguidos',
        () async {
      final controller = StreamController<AccelerometerEvent>();
      final realService = AccelerometerService.forTesting(
        streamFactory: () => controller.stream,
      );
      addTearDown(() async {
        realService.dispose();
        await controller.close();
      });

      realService.grantConsent();
      realService.start();

      final base = DateTime(2026, 1, 1, 10);
      for (var i = 0; i < 10; i++) {
        controller.add(AccelerometerEvent(0, 0, 9.8, base));
      }
      await Future<void>.delayed(Duration.zero);

      expect(realService.recentSamples.length, 1);
    });

    test('9. Sensor no disponible detiene captura y expone el error', () async {
      final serviceWithError = AccelerometerService.forTesting(
        streamFactory: () => Stream<AccelerometerEvent>.error(
          StateError('sin sensor'),
        ),
      );
      addTearDown(serviceWithError.dispose);

      serviceWithError.grantConsent();
      serviceWithError.start();
      await Future<void>.delayed(Duration.zero);

      expect(serviceWithError.isActive, isFalse);
      expect(serviceWithError.sensorError, isNotNull);
    });
  });
}
