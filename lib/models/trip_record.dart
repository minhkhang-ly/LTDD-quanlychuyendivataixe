class TripRecord {
  const TripRecord({
    this.id,
    required this.driverName,
    required this.licensePlate,
    required this.startTime,
    required this.endTime,
    required this.durationSeconds,
    required this.harshBrakeCount,
    required this.sharpTurnCount,
    required this.crashCount,
    required this.safetyScore,
    required this.rating,
  });

  final int? id;
  final String driverName;
  final String licensePlate;
  final DateTime startTime;
  final DateTime endTime;
  final int durationSeconds;
  final int harshBrakeCount;
  final int sharpTurnCount;
  final int crashCount;
  final int safetyScore;
  final String rating;

  static String computeRating(int score) {
    if (score >= 85) return 'Xuất sắc';
    if (score >= 65) return 'Khá';
    return 'Cần cải thiện';
  }

  String get formattedDuration {
    final hours = durationSeconds ~/ 3600;
    final minutes = (durationSeconds % 3600) ~/ 60;
    final seconds = durationSeconds % 60;
    return '${hours.toString().padLeft(2, '0')}:'
        '${minutes.toString().padLeft(2, '0')}:'
        '${seconds.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'driver_name': driverName,
      'license_plate': licensePlate,
      'start_time': startTime.millisecondsSinceEpoch,
      'end_time': endTime.millisecondsSinceEpoch,
      'duration_seconds': durationSeconds,
      'harsh_brake_count': harshBrakeCount,
      'sharp_turn_count': sharpTurnCount,
      'crash_count': crashCount,
      'safety_score': safetyScore,
      'rating': rating,
    };
  }

  factory TripRecord.fromMap(Map<String, dynamic> map) {
    final score = (map['safety_score'] as num?)?.toInt() ?? 100;
    return TripRecord(
      id: (map['id'] as num?)?.toInt(),
      driverName: map['driver_name'] as String? ?? 'Không rõ',
      licensePlate: map['license_plate'] as String? ?? '---',
      startTime: DateTime.fromMillisecondsSinceEpoch(
        (map['start_time'] as num).toInt(),
      ),
      endTime: DateTime.fromMillisecondsSinceEpoch(
        (map['end_time'] as num).toInt(),
      ),
      durationSeconds: (map['duration_seconds'] as num?)?.toInt() ?? 0,
      harshBrakeCount: (map['harsh_brake_count'] as num?)?.toInt() ?? 0,
      sharpTurnCount: (map['sharp_turn_count'] as num?)?.toInt() ?? 0,
      crashCount: (map['crash_count'] as num?)?.toInt() ?? 0,
      safetyScore: score,
      rating: map['rating'] as String? ?? computeRating(score),
    );
  }
}
