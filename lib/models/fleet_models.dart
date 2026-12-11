class FleetUser {
  const FleetUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    this.licensePlate = '',
    this.phone = '',
    this.biometricEnabled = false,
  });
  final int id;
  final String email;
  final String name;
  final String role;
  final String licensePlate;
  final String phone;
  final bool biometricEnabled;
  bool get isAdmin => role == 'ADMIN';
  factory FleetUser.fromMap(Map<String, Object?> row) => FleetUser(
    id: row['id'] as int,
    email: row['email'] as String,
    name: row['name'] as String,
    role: row['role'] as String,
    licensePlate: row['license_plate'] as String? ?? '',
    phone: row['phone'] as String? ?? '',
    biometricEnabled: (row['biometric_enabled'] as int? ?? 0) == 1,
  );
  FleetUser copyWith({
    String? email,
    String? name,
    String? licensePlate,
    String? phone,
    bool? biometricEnabled,
  }) => FleetUser(
    id: id,
    email: email ?? this.email,
    name: name ?? this.name,
    role: role,
    licensePlate: licensePlate ?? this.licensePlate,
    phone: phone ?? this.phone,
    biometricEnabled: biometricEnabled ?? this.biometricEnabled,
  );
}

class SensorConfig {
  const SensorConfig({
    required this.driverId,
    this.harshBrakeThreshold = 6.5,
    this.sharpTurnThreshold = 3,
    this.crashThreshold = 22,
    this.enableVoiceAlert = true,
    this.enableSosAuto = true,
  });
  final int driverId;
  final double harshBrakeThreshold, sharpTurnThreshold, crashThreshold;
  final bool enableVoiceAlert, enableSosAuto;
  factory SensorConfig.fromMap(Map<String, Object?> row) => SensorConfig(
    driverId: row['driver_id'] as int,
    harshBrakeThreshold: (row['harsh_brake_threshold'] as num).toDouble(),
    sharpTurnThreshold: (row['sharp_turn_threshold'] as num).toDouble(),
    crashThreshold: (row['crash_threshold'] as num).toDouble(),
    enableVoiceAlert: row['enable_voice_alert'] == 1,
    enableSosAuto: row['enable_sos_auto'] == 1,
  );
  Map<String, Object?> toMap() => {
    'driver_id': driverId,
    'harsh_brake_threshold': harshBrakeThreshold,
    'sharp_turn_threshold': sharpTurnThreshold,
    'crash_threshold': crashThreshold,
    'enable_voice_alert': enableVoiceAlert ? 1 : 0,
    'enable_sos_auto': enableSosAuto ? 1 : 0,
  };
  SensorConfig copyWith({
    double? harshBrakeThreshold,
    double? sharpTurnThreshold,
    double? crashThreshold,
    bool? enableVoiceAlert,
    bool? enableSosAuto,
  }) => SensorConfig(
    driverId: driverId,
    harshBrakeThreshold: harshBrakeThreshold ?? this.harshBrakeThreshold,
    sharpTurnThreshold: sharpTurnThreshold ?? this.sharpTurnThreshold,
    crashThreshold: crashThreshold ?? this.crashThreshold,
    enableVoiceAlert: enableVoiceAlert ?? this.enableVoiceAlert,
    enableSosAuto: enableSosAuto ?? this.enableSosAuto,
  );
}

class ScheduledTrip {
  const ScheduledTrip({
    required this.id,
    required this.tripCode,
    required this.driverId,
    required this.originName,
    required this.originLat,
    required this.originLng,
    required this.destName,
    required this.destLat,
    required this.destLng,
    required this.scheduledStartTime,
    required this.status,
    this.actualStartTime,
    this.endTime,
    this.harshBrakeCount = 0,
    this.sharpTurnCount = 0,
    this.crashCount = 0,
    this.safetyScore = 100,
    this.driverName = '',
    this.driverEmail = '',
  });
  final int id, driverId;
  final String tripCode, originName, destName, status, driverName, driverEmail;
  final double originLat, originLng, destLat, destLng;
  final DateTime scheduledStartTime;
  final DateTime? actualStartTime, endTime;
  final int harshBrakeCount, sharpTurnCount, crashCount, safetyScore;
  factory ScheduledTrip.fromMap(Map<String, Object?> r) => ScheduledTrip(
    id: r['id'] as int,
    tripCode: r['trip_code'] as String,
    driverId: r['driver_id'] as int,
    originName: r['origin_name'] as String,
    originLat: (r['origin_lat'] as num).toDouble(),
    originLng: (r['origin_lng'] as num).toDouble(),
    destName: r['dest_name'] as String,
    destLat: (r['dest_lat'] as num).toDouble(),
    destLng: (r['dest_lng'] as num).toDouble(),
    scheduledStartTime: DateTime.parse(r['scheduled_start_time'] as String),
    actualStartTime: r['actual_start_time'] == null
        ? null
        : DateTime.parse(r['actual_start_time'] as String),
    endTime: r['end_time'] == null
        ? null
        : DateTime.parse(r['end_time'] as String),
    status: r['status'] as String,
    harshBrakeCount: r['harsh_brake_count'] as int,
    sharpTurnCount: r['sharp_turn_count'] as int,
    crashCount: r['crash_count'] as int? ?? 0,
    safetyScore: r['safety_score'] as int,
    driverName: r['driver_name'] as String? ?? '',
    driverEmail: r['driver_email'] as String? ?? '',
  );
}
