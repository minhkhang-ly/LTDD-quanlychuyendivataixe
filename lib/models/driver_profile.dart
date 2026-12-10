import 'dart:convert';

class DriverProfile {
  const DriverProfile({required this.name, required this.licensePlate});

  static const DriverProfile defaultDriver = DriverProfile(
    name: 'Nguyễn Văn An',
    licensePlate: '51A-888.99',
  );

  final String name;
  final String licensePlate;

  DriverProfile copyWith({String? name, String? licensePlate}) {
    return DriverProfile(
      name: name ?? this.name,
      licensePlate: licensePlate ?? this.licensePlate,
    );
  }

  Map<String, dynamic> toMap() {
    return {'name': name, 'licensePlate': licensePlate};
  }

  factory DriverProfile.fromMap(Map<String, dynamic> map) {
    return DriverProfile(
      name: (map['name'] as String?)?.trim().isNotEmpty == true
          ? map['name'] as String
          : defaultDriver.name,
      licensePlate: (map['licensePlate'] as String?)?.trim().isNotEmpty == true
          ? map['licensePlate'] as String
          : defaultDriver.licensePlate,
    );
  }

  String toJson() => jsonEncode(toMap());

  factory DriverProfile.fromJson(String source) {
    return DriverProfile.fromMap(jsonDecode(source) as Map<String, dynamic>);
  }
}
