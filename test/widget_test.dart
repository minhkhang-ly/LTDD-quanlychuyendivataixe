import 'package:driver_trip_tracker/models/trip_record.dart';
import 'package:driver_trip_tracker/services/alert_service.dart';
import 'package:driver_trip_tracker/services/motion_sensor_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'MotionSensorService detects harsh brake and sharp turn with 2.5s debounce',
    () {
      final service = MotionSensorService(
        alertService: AlertService(enableHardware: false),
      );
      final base = DateTime(2026, 1, 1, 8, 0, 0);

      service.processSensorSample(
        accMagnitude: 8.0,
        timestamp: base,
        pushHistoryImmediately: true,
      );
      expect(service.harshBrakeCount, 1);
      expect(service.safetyScore, 95);

      // Within 2.5s debounce window: should not trigger again.
      service.processSensorSample(
        accMagnitude: 8.5,
        timestamp: base.add(const Duration(seconds: 1)),
        pushHistoryImmediately: true,
      );
      expect(service.harshBrakeCount, 1);

      // After 2.5s debounce window: should trigger again.
      service.processSensorSample(
        accMagnitude: 9.0,
        timestamp: base.add(const Duration(seconds: 3)),
        pushHistoryImmediately: true,
      );
      expect(service.harshBrakeCount, 2);
      expect(service.safetyScore, 90);

      service.processSensorSample(
        gyroMagnitude: 3.6,
        timestamp: base.add(const Duration(seconds: 4)),
        pushHistoryImmediately: true,
      );
      expect(service.sharpTurnCount, 1);
      expect(service.safetyScore, 87);

      service.dispose();
    },
  );

  test(
    'MotionSensorService filters brief spikes when requireSustained is true',
    () {
      final service = MotionSensorService(
        alertService: AlertService(enableHardware: false),
      );
      final base = DateTime(2026, 1, 1, 9, 0, 0);

      // Single brief spike (0ms) should not trigger harsh brake
      service.processSensorSample(
        accMagnitude: 8.0,
        timestamp: base,
        pushHistoryImmediately: true,
        requireSustained: true,
      );
      expect(service.harshBrakeCount, 0);

      // Sustained for 250ms (>= 200ms) should trigger harsh brake
      service.processSensorSample(
        accMagnitude: 8.0,
        timestamp: base.add(const Duration(milliseconds: 250)),
        pushHistoryImmediately: true,
        requireSustained: true,
      );
      expect(service.harshBrakeCount, 1);
      expect(service.safetyScore, 95);

      service.dispose();
    },
  );

  test(
    'MotionSensorService deducts score on crash and respects enableSosAuto',
    () {
      var sosTriggered = false;
      final service = MotionSensorService(
        alertService: AlertService(enableHardware: false),
        enableSosAuto: false,
        onCrashDetected: () => sosTriggered = true,
      );
      final base = DateTime(2026, 1, 1, 10, 0, 0);

      service.processSensorSample(
        accMagnitude: 25.0,
        timestamp: base,
        pushHistoryImmediately: true,
      );

      expect(service.crashCount, 1);
      expect(service.safetyScore, 80);
      expect(sosTriggered, isFalse);

      service.dispose();
    },
  );

  test('MotionSensorService computes trip ratings accurately', () {
    expect(TripRecord.computeRating(95), 'Xuất sắc');
    expect(TripRecord.computeRating(75), 'Khá');
    expect(TripRecord.computeRating(50), 'Cần cải thiện');
  });
}
