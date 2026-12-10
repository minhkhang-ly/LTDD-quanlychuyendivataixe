import 'package:driver_trip_tracker/models/driver_profile.dart';
import 'package:driver_trip_tracker/models/sensor_settings.dart';
import 'package:driver_trip_tracker/models/trip_record.dart';
import 'package:driver_trip_tracker/screens/home_dashboard_screen.dart';
import 'package:driver_trip_tracker/services/alert_service.dart';
import 'package:driver_trip_tracker/services/motion_sensor_service.dart';
import 'package:driver_trip_tracker/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MotionSensorService', () {
    test('detects harsh brake and sharp turn with 2.5s debounce', () {
      var crashTriggered = false;
      final service = MotionSensorService(
        alertService: AlertService(enableHardware: false),
        initialSettings: SensorSettings.defaults,
        onCrashDetected: () => crashTriggered = true,
      );

      final t0 = DateTime(2026, 12, 10, 10, 0, 0);

      // First harsh brake (> 6.5 and <= 22.0) -> -5 points
      service.processSensorSample(
        accMagnitude: 8.0,
        timestamp: t0,
        pushHistoryImmediately: true,
      );
      expect(service.harshBrakeCount, 1);
      expect(service.safetyScore, 95);

      // Within 2.5s debounce -> ignored
      service.processSensorSample(
        accMagnitude: 9.5,
        timestamp: t0.add(const Duration(milliseconds: 1200)),
        pushHistoryImmediately: true,
      );
      expect(service.harshBrakeCount, 1);
      expect(service.safetyScore, 95);

      // After 2.5s -> counted again (-5 points)
      service.processSensorSample(
        accMagnitude: 7.2,
        timestamp: t0.add(const Duration(milliseconds: 2600)),
        pushHistoryImmediately: true,
      );
      expect(service.harshBrakeCount, 2);
      expect(service.safetyScore, 90);

      // Sharp turn (> 3.0) -> -3 points
      service.processSensorSample(
        gyroMagnitude: 4.1,
        timestamp: t0.add(const Duration(milliseconds: 2700)),
        pushHistoryImmediately: true,
      );
      expect(service.sharpTurnCount, 1);
      expect(service.safetyScore, 87);

      // Crash (> 22.0) -> triggers SOS callback
      service.processSensorSample(
        accMagnitude: 24.5,
        timestamp: t0.add(const Duration(milliseconds: 3000)),
        pushHistoryImmediately: true,
      );
      expect(service.crashCount, 1);
      expect(crashTriggered, isTrue);

      service.dispose();
    });

    test('computes trip ratings accurately', () {
      expect(TripRecord.computeRating(100), 'Xuất sắc');
      expect(TripRecord.computeRating(85), 'Xuất sắc');
      expect(TripRecord.computeRating(84), 'Khá');
      expect(TripRecord.computeRating(65), 'Khá');
      expect(TripRecord.computeRating(64), 'Cần cải thiện');
    });
  });

  testWidgets('HomeDashboardScreen renders driver info and action button', (
    tester,
  ) async {
    final service = MotionSensorService(
      alertService: AlertService(enableHardware: false),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: HomeDashboardScreen(
            sensorService: service,
            driver: DriverProfile.defaultDriver,
            onUpdateDriver: (_) {},
            onToggleTrip: () {},
            onSimulateCrash: () {},
          ),
        ),
      ),
    );

    expect(find.text(DriverProfile.defaultDriver.name), findsOneWidget);
    expect(
      find.text(DriverProfile.defaultDriver.licensePlate),
      findsOneWidget,
    );
    expect(find.text('BẮT ĐẦU CHUYẾN ĐI'), findsOneWidget);
    expect(find.text('Giả lập Va chạm (Test SOS)'), findsOneWidget);

    service.dispose();
  });
}
