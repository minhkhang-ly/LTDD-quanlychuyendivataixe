import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

/// Ket qua mot lan xac thuc sinh trac hoc.
enum BiometricOutcome {
  success,
  failed,
  canceled,
  unavailable,
  noCredentials,
  lockout,
  error,
}

class BiometricResult {
  const BiometricResult(this.outcome, {this.message});

  final BiometricOutcome outcome;
  final String? message;

  bool get isSuccess => outcome == BiometricOutcome.success;

  /// Chi cac ket qua nay moi can fallback bang mat khau.
  bool get shouldOfferPasswordFallback => switch (outcome) {
    BiometricOutcome.canceled ||
    BiometricOutcome.unavailable ||
    BiometricOutcome.noCredentials ||
    BiometricOutcome.lockout ||
    BiometricOutcome.error => true,
    BiometricOutcome.success || BiometricOutcome.failed => false,
  };
}

/// Boc `local_auth` de kiem tra phan cung, xac thuc van tay/khuon mat va luu
/// co da bat sinh trac hoc cho tung tai khoan.
class BiometricService {
  BiometricService({
    LocalAuthentication? authentication,
    FlutterSecureStorage? storage,
  }) : _auth = authentication ?? LocalAuthentication(),
       _storage = storage ?? const FlutterSecureStorage();

  static const String _enabledKeyPrefix = 'biometric_enabled_';
  static const String _emailKeyPrefix = 'biometric_email_';

  final LocalAuthentication _auth;
  final FlutterSecureStorage _storage;

  /// Thiet bi co phan cung van tay/khuon mat va da cai dat chua.
  Future<bool> isAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return false;
      final enrolled = await _auth.getAvailableBiometrics();
      return enrolled.isNotEmpty;
    } catch (error) {
      debugPrint('BiometricService.isAvailable error: $error');
      return false;
    }
  }

  Future<BiometricResult> authenticate({
    required String reason,
  }) async {
    try {
      final ok = await _auth.authenticate(
        localizedReason: reason,
        // Cho phep ca PIN/mat khau thiet bi -> tuong thich tot hon tren tablet.
        biometricOnly: false,
        // stickyAuth: giu phien xac thuc khi app bi day xuong nen roi quay lai,
        // rat hay gap khi xac thuc tren tablet man hinh lon.
        persistAcrossBackgrounding: true,
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'Xac thuc sinh trac hoc',
            signInHint: 'Dat van tay hoac nhap ma khoa thiet bi',
            cancelButton: 'Huy',
          ),
        ],
      );
      return ok
          ? const BiometricResult(BiometricOutcome.success)
          : const BiometricResult(BiometricOutcome.failed);
    } on LocalAuthException catch (error) {
      debugPrint('BiometricService.authenticate error: ${error.code}');
      final outcome = switch (error.code) {
        LocalAuthExceptionCode.noCredentialsSet ||
        LocalAuthExceptionCode.noBiometricsEnrolled ||
        LocalAuthExceptionCode.noBiometricHardware ||
        LocalAuthExceptionCode.biometricHardwareTemporarilyUnavailable =>
          BiometricOutcome.unavailable,
        LocalAuthExceptionCode.userCanceled ||
        LocalAuthExceptionCode.systemCanceled => BiometricOutcome.canceled,
        LocalAuthExceptionCode.temporaryLockout ||
        LocalAuthExceptionCode.biometricLockout => BiometricOutcome.lockout,
        LocalAuthExceptionCode.userRequestedFallback =>
          BiometricOutcome.canceled,
        _ => BiometricOutcome.error,
      };
      return BiometricResult(
        outcome,
        message: error.description ?? error.code.name,
      );
    } catch (error) {
      debugPrint('BiometricService.authenticate unexpected: $error');
      return BiometricResult(BiometricOutcome.error, message: '$error');
    }
  }

  Future<void> setEnabled(String email, bool enabled) async {
    final key = _normalize(email);
    try {
      if (enabled) {
        await _storage.write(key: '$_enabledKeyPrefix$key', value: '1');
        await _storage.write(key: _emailKeyPrefix, value: key);
      } else {
        await _storage.delete(key: '$_enabledKeyPrefix$key');
        await _storage.delete(key: _emailKeyPrefix);
      }
    } catch (error) {
      debugPrint('BiometricService.setEnabled error: $error');
    }
  }

  Future<bool> isEnabled(String email) async {
    try {
      final value = await _storage.read(
        key: '$_enabledKeyPrefix${_normalize(email)}',
      );
      return value == '1';
    } catch (error) {
      debugPrint('BiometricService.isEnabled error: $error');
      return false;
    }
  }

  /// Email da bat dang nhap nhanh tren thiet bi nay (neu co).
  Future<String?> enabledEmail() async {
    try {
      return await _storage.read(key: _emailKeyPrefix);
    } catch (error) {
      debugPrint('BiometricService.enabledEmail error: $error');
      return null;
    }
  }

  Future<void> clearAll() async {
    try {
      await _storage.deleteAll();
    } catch (error) {
      debugPrint('BiometricService.clearAll error: $error');
    }
  }

  String _normalize(String email) => email.trim().toLowerCase();
}