import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../models/driver_profile.dart';
import '../models/sensor_settings.dart';
import '../models/trip_record.dart';
import 'alert_service.dart';

enum MotionEventType { crash, harshBrake, sharpTurn }

class MotionSensorService extends ChangeNotifier {
  MotionSensorService({
    required this.alertService,
    SensorSettings initialSettings = SensorSettings.defaults,
    this.onCrashDetected,
  }) : _settings = initialSettings;

  static const int maxHistoryPoints = 50;
  static const Duration eventDebounce = Duration(milliseconds: 2500);
  static const Duration chartSampleInterval = Duration(milliseconds: 100);

  final AlertService alertService;
  VoidCallback? onCrashDetected;

  SensorSettings _settings;
  SensorSettings get settings => _settings;

  bool _isTracking = false;
  bool get isTracking => _isTracking;

  bool _isSosActive = false;
  bool get isSosActive => _isSosActive;

  DateTime? _tripStartTime;
  int _elapsedSeconds = 0;
  int get elapsedSeconds => _elapsedSeconds;

  int _safetyScore = 100;
  int get safetyScore => _safetyScore;

  int _harshBrakeCount = 0;
  int get harshBrakeCount => _harshBrakeCount;

  int _sharpTurnCount = 0;
  int get sharpTurnCount => _sharpTurnCount;

  int _crashCount = 0;
  int get crashCount => _crashCount;

  double _currentAccMagnitude = 0.0;
  double get currentAccMagnitude => _currentAccMagnitude;

  double _currentGyroMagnitude = 0.0;
  double get currentGyroMagnitude => _currentGyroMagnitude;

  String? _lastEventMessage;
  String? get lastEventMessage => _lastEventMessage;

  MotionEventType? _lastEventType;
  MotionEventType? get lastEventType => _lastEventType;

  final List<double> _accHistory = List<double>.filled(
    maxHistoryPoints,
    0.0,
    growable: true,
  );
  final List<double> _gyroHistory = List<double>.filled(
    maxHistoryPoints,
    0.0,
    growable: true,
  );

  List<double> get accHistory => List<double>.unmodifiable(_accHistory);
  List<double> get gyroHistory => List<double>.unmodifiable(_gyroHistory);

  StreamSubscription<UserAccelerometerEvent>? _accSubscription;
  StreamSubscription<GyroscopeEvent>? _gyroSubscription;
  Timer? _tripTimer;
  Timer? _chartTimer;

  DateTime? _lastCrashTime;
  DateTime? _lastHarshBrakeTime;
  DateTime? _lastSharpTurnTime;

  String get formattedDuration {
    final hours = _elapsedSeconds ~/ 3600;
    final minutes = (_elapsedSeconds % 3600) ~/ 60;
    final seconds = _elapsedSeconds % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  void updateSettings(SensorSettings newSettings) {
    _settings = newSettings;
    notifyListeners();
  }

  void startTrip() {
    if (_isTracking) return;

    _isTracking = true;
    _isSosActive = false;
    _tripStartTime = DateTime.now();
    _elapsedSeconds = 0;
    _safetyScore = 100;
    _harshBrakeCount = 0;
    _sharpTurnCount = 0;
    _crashCount = 0;
    _currentAccMagnitude = 0.0;
    _currentGyroMagnitude = 0.0;
    _lastEventMessage = null;
    _lastEventType = null;
    _lastCrashTime = null;
    _lastHarshBrakeTime = null;
    _lastSharpTurnTime = null;

    _accHistory
      ..clear()
      ..addAll(List<double>.filled(maxHistoryPoints, 0.0));
    _gyroHistory
      ..clear()
      ..addAll(List<double>.filled(maxHistoryPoints, 0.0));

    _tripTimer?.cancel();
    _tripTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_isTracking) return;
      _elapsedSeconds += 1;
      notifyListeners();
    });

    _chartTimer?.cancel();
    _chartTimer = Timer.periodic(chartSampleInterval, (_) {
      if (!_isTracking) return;
      _pushChartPoint(_currentAccMagnitude, _currentGyroMagnitude);
      notifyListeners();
    });

    _accSubscription?.cancel();
    _accSubscription =
        userAccelerometerEventStream(
          samplingPeriod: SensorInterval.gameInterval,
        ).listen(
          (event) {
            final mag = sqrt(
              event.x * event.x + event.y * event.y + event.z * event.z,
            );
            processSensorSample(accMagnitude: mag);
          },
          onError: (Object error) {
            debugPrint('Accelerometer stream error: $error');
          },
        );

    _gyroSubscription?.cancel();
    _gyroSubscription =
        gyroscopeEventStream(samplingPeriod: SensorInterval.gameInterval)
            .listen(
              (event) {
                final mag = sqrt(
                  event.x * event.x + event.y * event.y + event.z * event.z,
                );
                processSensorSample(gyroMagnitude: mag);
              },
              onError: (Object error) {
                debugPrint('Gyroscope stream error: $error');
              },
            );

    notifyListeners();
  }

  TripRecord stopTrip(DriverProfile driver) {
    final endTime = DateTime.now();
    final startTime = _tripStartTime ?? endTime;
    final duration = max(
      _elapsedSeconds,
      endTime.difference(startTime).inSeconds,
    );

    final record = TripRecord(
      driverName: driver.name,
      licensePlate: driver.licensePlate,
      startTime: startTime,
      endTime: endTime,
      durationSeconds: duration,
      harshBrakeCount: _harshBrakeCount,
      sharpTurnCount: _sharpTurnCount,
      crashCount: _crashCount,
      safetyScore: _safetyScore,
      rating: TripRecord.computeRating(_safetyScore),
    );

    _stopStreams();
    _isTracking = false;
    _isSosActive = false;
    notifyListeners();
    return record;
  }

  void triggerSimulatedCrash() {
    if (_isSosActive) return;
    _crashCount += 1;
    _isSosActive = true;
    _lastEventType = MotionEventType.crash;
    _lastEventMessage = 'Phát hiện va chạm mạnh! Đang kích hoạt SOS...';
    _lastCrashTime = DateTime.now();
    notifyListeners();
    onCrashDetected?.call();
  }

  void onSosClosed() {
    _isSosActive = false;
    notifyListeners();
  }

  @visibleForTesting
  void processSensorSample({
    double? accMagnitude,
    double? gyroMagnitude,
    DateTime? timestamp,
    bool pushHistoryImmediately = false,
  }) {
    final now = timestamp ?? DateTime.now();
    var changed = false;

    if (accMagnitude != null) {
      _currentAccMagnitude = accMagnitude;
      if (_isTracking || pushHistoryImmediately) {
        if (accMagnitude > _settings.crashThreshold) {
          if (_canTrigger(_lastCrashTime, now) && !_isSosActive) {
            _lastCrashTime = now;
            _crashCount += 1;
            _isSosActive = true;
            _lastEventType = MotionEventType.crash;
            _lastEventMessage =
                'Phát hiện va chạm mạnh (${accMagnitude.toStringAsFixed(1)} m/s²)';
            changed = true;
            onCrashDetected?.call();
          }
        } else if (accMagnitude > _settings.harshBrakeThreshold &&
            accMagnitude <= _settings.crashThreshold) {
          if (_canTrigger(_lastHarshBrakeTime, now)) {
            _lastHarshBrakeTime = now;
            _harshBrakeCount += 1;
            _safetyScore = max(0, _safetyScore - 5);
            _lastEventType = MotionEventType.harshBrake;
            _lastEventMessage =
                'Phanh gấp (${accMagnitude.toStringAsFixed(1)} m/s²) -5đ';
            changed = true;
            unawaited(alertService.alertHarshBrake());
          }
        }
      }
    }

    if (gyroMagnitude != null) {
      _currentGyroMagnitude = gyroMagnitude;
      if (_isTracking || pushHistoryImmediately) {
        if (gyroMagnitude > _settings.sharpTurnThreshold) {
          if (_canTrigger(_lastSharpTurnTime, now)) {
            _lastSharpTurnTime = now;
            _sharpTurnCount += 1;
            _safetyScore = max(0, _safetyScore - 3);
            _lastEventType = MotionEventType.sharpTurn;
            _lastEventMessage =
                'Cua gắt (${gyroMagnitude.toStringAsFixed(1)} rad/s) -3đ';
            changed = true;
            unawaited(alertService.alertSharpTurn());
          }
        }
      }
    }

    if (pushHistoryImmediately) {
      _pushChartPoint(_currentAccMagnitude, _currentGyroMagnitude);
      changed = true;
    }

    if (changed) {
      notifyListeners();
    }
  }

  bool _canTrigger(DateTime? lastTime, DateTime now) {
    if (lastTime == null) return true;
    return now.difference(lastTime) >= eventDebounce;
  }

  void _pushChartPoint(double acc, double gyro) {
    if (_accHistory.length >= maxHistoryPoints) {
      _accHistory.removeAt(0);
    }
    _accHistory.add(acc);

    if (_gyroHistory.length >= maxHistoryPoints) {
      _gyroHistory.removeAt(0);
    }
    _gyroHistory.add(gyro);
  }

  void _stopStreams() {
    _tripTimer?.cancel();
    _tripTimer = null;
    _chartTimer?.cancel();
    _chartTimer = null;
    _accSubscription?.cancel();
    _accSubscription = null;
    _gyroSubscription?.cancel();
    _gyroSubscription = null;
  }

  @override
  void dispose() {
    _stopStreams();
    super.dispose();
  }
}
