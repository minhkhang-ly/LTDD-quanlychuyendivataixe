import 'dart:math';

/// Ma OTP dung mot lan cho luong dat lai / doi mat khau.
class OtpCode {
  const OtpCode({
    required this.email,
    required this.code,
    required this.createdAt,
    required this.expiresAt,
    required this.purpose,
    this.attempts = 0,
    this.consumed = false,
  });

  final String email;
  final String code;
  final DateTime createdAt;
  final DateTime expiresAt;
  final OtpPurpose purpose;
  final int attempts;
  final bool consumed;

  bool isExpired(DateTime now) => !now.isBefore(expiresAt);

  bool get isUsable => !consumed;

  Duration get validity => expiresAt.difference(createdAt);

  OtpCode copyWith({int? attempts, bool? consumed}) => OtpCode(
    email: email,
    code: code,
    createdAt: createdAt,
    expiresAt: expiresAt,
    purpose: purpose,
    attempts: attempts ?? this.attempts,
    consumed: consumed ?? this.consumed,
  );

  static String normalizeEmail(String value) => value.trim().toLowerCase();

  /// True neu [input] trung ma OTP.
  bool matches(String input) => input.trim() == code;
}

enum OtpPurpose {
  resetPassword('dat lai mat khau'),
  changePassword('doi mat khau');

  const OtpPurpose(this.label);
  final String label;
}

/// Sinh ma OTP 6 chu so ngau nhien.
String generateOtpCode([Random? random]) {
  final rng = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 6; i++) {
    buffer.write(rng.nextInt(10));
  }
  return buffer.toString();
}