import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../models/driver_profile.dart';
import '../models/sensor_settings.dart';
import '../models/trip_record.dart';
import 'alert_service.dart';

enum MotionEventType {
  crash(3, 'VA CHẠM MẠNH'),
  harshBrake(2, 'PHANH GẤP'),
  sharpTurn(1, 'CUA GẮT');

  const MotionEventType(this.priority, this.label);
  final int priority;
  final String label;
}

class MotionAlertItem {
  const MotionAlertItem({
    required this.type,
    required this.message,
    required this.timestamp,
  });

  final MotionEventType type;
  final String message;
  final DateTime timestamp;
}

class MotionSensorService extends ChangeNotifier {
  MotionSensorService({
    required this.alertService,
    SensorSettings initialSettings = SensorSettings.defaults,
    this.enableSosAuto = true,
    this.onCrashDetected,
    this.onEventDetected,
  }) : _settings = initialSettings;

  static const int maxHistoryPoints = 50;
  static const Duration eventDebounce = Duration(milliseconds: 2500);
  static const Duration sustainedBrakeDuration = Duration(milliseconds: 200);
  static const Duration sustainedTurnDuration = Duration(milliseconds: 250);
  static const Duration alertDisplayDuration = Duration(seconds: 6);
  static const double _lowPassAlpha = 0.3;

  final AlertService alertService;
  bool enableSosAuto;
  VoidCallback? onCrashDetected;
  void Function(MotionAlertItem event)? onEventDetected;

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

  // Low-pass filtered sensor components
  double _filteredAccX = 0.0;
  double _filteredAccY = 0.0;
  double _filteredAccZ = 0.0;
  double _filteredGyroX = 0.0;
  double _filteredGyroY = 0.0;
  double _filteredGyroZ = 0.0;

  // Sustained threshold start timestamps for noise rejection
  DateTime? _brakeExceedStart;
  DateTime? _turnExceedStart;

  String? _lastEventMessage;
  String? get lastEventMessage => _lastEventMessage;

  MotionEventType? _lastEventType;
  MotionEventType? get lastEventType => _lastEventType;

  final List<MotionAlertItem> _activeAlerts = [];
  List<MotionAlertItem> get activeAlerts => List<MotionAlertItem>.unmodifiable(_activeAlerts);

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
    _filteredAccX = 0.0;
    _filteredAccY = 0.0;
    _filteredAccZ = 0.0;
    _filteredGyroX = 0.0;
    _filteredGyroY = 0.0;
    _filteredGyroZ = 0.0;
    _brakeExceedStart = null;
    _turnExceedStart = null;
    _lastEventMessage = null;
    _lastEventType = null;
    _activeAlerts.clear();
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
      _pruneExpiredAlerts(DateTime.now());
      _pushChartPoint(_currentAccMagnitude, _currentGyroMagnitude);
      notifyListeners();
    });

    _accSubscription?.cancel();
    _accSubscription =
        userAccelerometerEventStream(
          samplingPeriod: SensorInterval.gameInterval,
        ).listen(
          (event) {
            _filteredAccX =
                _filteredAccX + _lowPassAlpha * (event.x - _filteredAccX);
            _filteredAccY =
                _filteredAccY + _lowPassAlpha * (event.y - _filteredAccY);
            _filteredAccZ =
                _filteredAccZ + _lowPassAlpha * (event.z - _filteredAccZ);

            // Total 3D acceleration for crash detection
            final totalAcc = sqrt(
              _filteredAccX * _filteredAccX +
                  _filteredAccY * _filteredAccY +
                  _filteredAccZ * _filteredAccZ,
            );
            // Horizontal (X-Y plane) acceleration for harsh braking, ignoring vertical Z bumps
            final horizontalAcc = sqrt(
              _filteredAccX * _filteredAccX + _filteredAccY * _filteredAccY,
            );

            processSensorSample(
              accMagnitude: horizontalAcc,
              crashAccMagnitude: totalAcc,
              requireSustained: true,
            );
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
                _filteredGyroX =
                    _filteredGyroX + _lowPassAlpha * (event.x - _filteredGyroX);
                _filteredGyroY =
                    _filteredGyroY + _lowPassAlpha * (event.y - _filteredGyroY);
                _filteredGyroZ =
                    _filteredGyroZ + _lowPassAlpha * (event.z - _filteredGyroZ);

                // Dominant yaw/turning axis (Y when upright on dash, Z when flat)
                final turnRate = max(
                  _filteredGyroY.abs(),
                  _filteredGyroZ.abs(),
                );
                processSensorSample(
                  gyroMagnitude: turnRate,
                  requireSustained: true,
                );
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

  void onSosClosed() {
    _isSosActive = false;
    notifyListeners();
  }

  @visibleForTesting
  void processSensorSample({
    double? accMagnitude,
    double? crashAccMagnitude,
    double? gyroMagnitude,
    DateTime? timestamp,
    bool pushHistoryImmediately = false,
    bool requireSustained = false,
  }) {
    final now = timestamp ?? DateTime.now();
    var changed = false;

    final effectiveCrashAcc = crashAccMagnitude ?? accMagnitude;

    if (accMagnitude != null) {
      _currentAccMagnitude = accMagnitude;
      if (_isTracking || pushHistoryImmediately) {
        if (effectiveCrashAcc != null &&
            effectiveCrashAcc > _settings.crashThreshold) {
          _brakeExceedStart = null;
          if (_canTrigger(_lastCrashTime, now) && !_isSosActive) {
            _lastCrashTime = now;
            _crashCount += 1;
            _safetyScore = max(0, _safetyScore - 20);
            _lastEventType = MotionEventType.crash;
            _lastEventMessage =
                'Phát hiện va chạm mạnh (${effectiveCrashAcc.toStringAsFixed(1)} m/s²) -20đ';
            _upsertAlert(MotionEventType.crash, _lastEventMessage!, now);
            onEventDetected?.call(
              MotionAlertItem(
                type: MotionEventType.crash,
                message: _lastEventMessage!,
                timestamp: now,
              ),
            );
            changed = true;
            if (enableSosAuto) {
              _isSosActive = true;
              onCrashDetected?.call();
            }
          }
        } else if (accMagnitude > _settings.harshBrakeThreshold &&
            accMagnitude <= _settings.crashThreshold) {
          _brakeExceedStart ??= now;
          final sustained = !requireSustained ||
              now.difference(_brakeExceedStart!) >= sustainedBrakeDuration;
          if (sustained && _canTrigger(_lastHarshBrakeTime, now)) {
            _lastHarshBrakeTime = now;
            _brakeExceedStart = null;
            _harshBrakeCount += 1;
            _safetyScore = max(0, _safetyScore - 5);
            _lastEventType = MotionEventType.harshBrake;
            _lastEventMessage =
                'Phanh gấp (${accMagnitude.toStringAsFixed(1)} m/s²) -5đ';
            _upsertAlert(MotionEventType.harshBrake, _lastEventMessage!, now);
            onEventDetected?.call(
              MotionAlertItem(
                type: MotionEventType.harshBrake,
                message: _lastEventMessage!,
                timestamp: now,
              ),
            );
            changed = true;
            unawaited(alertService.alertHarshBrake());
          }
        } else {
          _brakeExceedStart = null;
        }
      }
    }

    if (gyroMagnitude != null) {
      _currentGyroMagnitude = gyroMagnitude;
      if (_isTracking || pushHistoryImmediately) {
        if (gyroMagnitude > _settings.sharpTurnThreshold) {
          _turnExceedStart ??= now;
          final sustained = !requireSustained ||
              now.difference(_turnExceedStart!) >= sustainedTurnDuration;
          if (sustained && _canTrigger(_lastSharpTurnTime, now)) {
            _lastSharpTurnTime = now;
            _turnExceedStart = null;
            _sharpTurnCount += 1;
            _safetyScore = max(0, _safetyScore - 3);
            _lastEventType = MotionEventType.sharpTurn;
            _lastEventMessage =
                'Cua gắt (${gyroMagnitude.toStringAsFixed(1)} rad/s) -3đ';
            _upsertAlert(MotionEventType.sharpTurn, _lastEventMessage!, now);
            onEventDetected?.call(
              MotionAlertItem(
                type: MotionEventType.sharpTurn,
                message: _lastEventMessage!,
                timestamp: now,
              ),
            );
            changed = true;
            unawaited(alertService.alertSharpTurn());
          }
        } else {
          _turnExceedStart = null;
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

  void _upsertAlert(MotionEventType type, String message, DateTime now) {
    _activeAlerts.removeWhere((a) => a.type == type);
    _activeAlerts.add(
      MotionAlertItem(type: type, message: message, timestamp: now),
    );
    _activeAlerts.sort((a, b) {
      final p = b.type.priority.compareTo(a.type.priority);
      return p != 0 ? p : b.timestamp.compareTo(a.timestamp);
    });
  }

  void _pruneExpiredAlerts(DateTime now) {
    _activeAlerts.removeWhere(
      (a) => now.difference(a.timestamp) >= alertDisplayDuration,
    );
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
