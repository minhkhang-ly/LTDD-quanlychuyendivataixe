import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Bam mat khau bang SHA-256 voi salt theo tung username.
///
/// Dinh dang luu trong SQLite: `sha256$<salt>$<hash>`.
/// Tien to `sha256$` giup phan biet ban ghi da bam voi ban ghi plaintext cu
/// (vi du `123456`) de phuc vu migration an toan.
class PasswordHasher {
  PasswordHasher._();

  static const String prefix = 'sha256';
  static const String separator = r'$';
  static const String _fallbackSalt = 'fleet-motion-fallback-salt';
  static final Random _random = Random.secure();

  /// Tao salt ngau nhien 16 byte dang hex.
  static String generateSalt([int byteLength = 16]) {
    final bytes = List<int>.generate(byteLength, (_) => _random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  /// Bam mat khau voi salt cho truoc.
  static String hashWithSalt(String password, String salt) {
    final digest = sha256.convert(utf8.encode('$salt:$password'));
    return '$prefix$separator$salt$separator${digest.toString()}';
  }

  /// Bam mat khau moi, tu sinh salt theo username.
  static String hash(String password, {String? saltSeed}) {
    final salt = saltSeed == null || saltSeed.trim().isEmpty
        ? generateSalt()
        : _deriveSalt(saltSeed);
    return hashWithSalt(password, salt);
  }

  /// True neu chuoi da o dinh dang hash cua [PasswordHasher].
  static bool isHashed(String stored) => stored.startsWith('$prefix$separator');

  /// So sanh mat khau nguoi dung nhap voi gia tri luu trong database.
  ///
  /// Ho tro ca ban ghi plaintext cu de khong chan nguoi dung trong qua trinh
  /// migration: neu [stored] chua duoc bam thi so sanh truc tiep.
  static bool verify(String password, String stored) {
    if (!isHashed(stored)) {
      return password == stored;
    }
    final parts = stored.split(separator);
    if (parts.length != 3) return false;
    final salt = parts[1];
    final expected = hashWithSalt(password, salt);
    return _constantTimeEquals(expected, stored);
  }

  /// Salt suy ra tu username: on dinh giua cac lan chay nhung van du rieng
  /// cho tung tai khoan.
  static String _deriveSalt(String seed) {
    final digest = sha256.convert(utf8.encode('$_fallbackSalt:$seed'));
    return digest.toString().substring(0, 32);
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}