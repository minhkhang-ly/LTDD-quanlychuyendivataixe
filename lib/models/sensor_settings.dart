import 'dart:convert';

class SensorSettings {
  const SensorSettings({
    this.harshBrakeThreshold = 6.5,
    this.sharpTurnThreshold = 3.0,
    this.crashThreshold = 22.0,
  });

  static const SensorSettings defaults = SensorSettings();

  final double harshBrakeThreshold;
  final double sharpTurnThreshold;
  final double crashThreshold;

  SensorSettings copyWith({
    double? harshBrakeThreshold,
    double? sharpTurnThreshold,
    double? crashThreshold,
  }) {
    return SensorSettings(
      harshBrakeThreshold: harshBrakeThreshold ?? this.harshBrakeThreshold,
      sharpTurnThreshold: sharpTurnThreshold ?? this.sharpTurnThreshold,
      crashThreshold: crashThreshold ?? this.crashThreshold,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'harshBrakeThreshold': harshBrakeThreshold,
      'sharpTurnThreshold': sharpTurnThreshold,
      'crashThreshold': crashThreshold,
    };
  }

  factory SensorSettings.fromMap(Map<String, dynamic> map) {
    return SensorSettings(
      harshBrakeThreshold:
          (map['harshBrakeThreshold'] as num?)?.toDouble() ?? 6.5,
      sharpTurnThreshold:
          (map['sharpTurnThreshold'] as num?)?.toDouble() ?? 3.0,
      crashThreshold: (map['crashThreshold'] as num?)?.toDouble() ?? 22.0,
    );
  }

  String toJson() => jsonEncode(toMap());

  factory SensorSettings.fromJson(String source) {
    return SensorSettings.fromMap(jsonDecode(source) as Map<String, dynamic>);
  }
}
