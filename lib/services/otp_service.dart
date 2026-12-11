import 'dart:math';

import '../models/otp_code.dart';
import 'email_service.dart';

/// Ly do mot yeu cau OTP bi tu choi.
enum OtpRejectReason {
  cooldown,
  expired,
  notRequested,
  invalidCode,
  tooManyAttempts,
  alreadyUsed,
}

class OtpVerification {
  const OtpVerification.success() : ok = true, reason = null;

  const OtpVerification.failure(this.reason) : ok = false;

  final bool ok;
  final OtpRejectReason? reason;

  String get message => switch (reason) {
    OtpRejectReason.cooldown => 'Vui long doi het thoi gian cho truoc khi gui lai ma.',
    OtpRejectReason.expired => 'Ma OTP da het han. Hay gui lai ma moi.',
    OtpRejectReason.notRequested => 'Chua co ma OTP cho email nay.',
    OtpRejectReason.invalidCode => 'Ma OTP khong dung. Vui long kiem tra lai.',
    OtpRejectReason.tooManyAttempts =>
      'Nhap sai qua nhieu lan. Hay gui lai ma OTP moi.',
    OtpRejectReason.alreadyUsed => 'Ma OTP nay da duoc su dung.',
    null => '',
  };
}

/// Quan ly vong doi OTP: sinh ma, han 5 phut, cooldown gui lai 60 giay va
/// gioi han so lan nhap sai.
class OtpService {
  OtpService({
    EmailService? emailService,
    this.validity = const Duration(minutes: 5),
    this.cooldown = const Duration(seconds: 60),
    this.maxAttempts = 5,
    Random? random,
    DateTime Function()? clock,
  }) : emailService = emailService ?? EmailService(),
       _random = random ?? Random.secure(),
       _clock = clock ?? DateTime.now;

  final EmailService emailService;
  final Duration validity;
  final Duration cooldown;
  final int maxAttempts;
  final Random _random;
  final DateTime Function() _clock;

  final Map<String, OtpCode> _codes = {};
  final Map<String, DateTime> _lastSentAt = {};

  /// Thoi gian con lai phai cho truoc khi duoc gui lai (0 neu duoc gui ngay).
  Duration cooldownRemaining(String email) {
    final key = OtpCode.normalizeEmail(email);
    final sentAt = _lastSentAt[key];
    if (sentAt == null) return Duration.zero;
    final elapsed = _clock().difference(sentAt);
    final remaining = cooldown - elapsed;
    return remaining.isNegative ? Duration.zero : remaining;
  }

  OtpCode? pendingCode(String email) {
    final code = _codes[OtpCode.normalizeEmail(email)];
    if (code == null || code.consumed) return null;
    return code;
  }

  /// Sinh ma moi va gui qua Gmail. Khong tao ma neu dang trong cooldown.
  Future<OtpDispatchResult> requestOtp({
    required String email,
    required OtpPurpose purpose,
  }) async {
    final key = OtpCode.normalizeEmail(email);
    if (key.isEmpty || !key.contains('@')) {
      return const OtpDispatchResult.rejected(
        OtpRejectReason.notRequested,
        'Email khong hop le.',
      );
    }

    final remaining = cooldownRemaining(key);
    if (remaining > Duration.zero) {
      return OtpDispatchResult.rejected(
        OtpRejectReason.cooldown,
        'Vui long doi ${remaining.inSeconds} giay truoc khi gui lai ma.',
      );
    }

    final now = _clock();
    final code = generateOtpCode(_random);
    final otp = OtpCode(
      email: key,
      code: code,
      createdAt: now,
      expiresAt: now.add(validity),
      purpose: purpose,
    );

    final result = await emailService.sendOtpEmail(
      to: key,
      otp: code,
      validMinutes: validity.inMinutes,
    );
    if (!result.ok) {
      // Khong luu ma neu gui that bai, de nguoi dung gui lai ngay.
      return OtpDispatchResult.failed(result.message);
    }

    _codes[key] = otp;
    _lastSentAt[key] = now;
    return OtpDispatchResult.sent(otp);
  }

  /// Kiem tra ma nguoi dung nhap. Ma dung se bi huy ngay (dung mot lan).
  OtpVerification verifyOtp({
    required String email,
    required String input,
    OtpPurpose? purpose,
  }) {
    final key = OtpCode.normalizeEmail(email);
    final otp = _codes[key];
    if (otp == null) {
      return const OtpVerification.failure(OtpRejectReason.notRequested);
    }
    if (otp.consumed) {
      return const OtpVerification.failure(OtpRejectReason.alreadyUsed);
    }
    if (purpose != null && otp.purpose != purpose) {
      return const OtpVerification.failure(OtpRejectReason.notRequested);
    }
    if (otp.isExpired(_clock())) {
      _codes.remove(key);
      return const OtpVerification.failure(OtpRejectReason.expired);
    }
    if (otp.attempts >= maxAttempts) {
      _codes.remove(key);
      return const OtpVerification.failure(OtpRejectReason.tooManyAttempts);
    }
    if (!otp.matches(input)) {
      _codes[key] = otp.copyWith(attempts: otp.attempts + 1);
      return const OtpVerification.failure(OtpRejectReason.invalidCode);
    }

    _codes[key] = otp.copyWith(consumed: true);
    return const OtpVerification.success();
  }

  void clear(String email) {
    final key = OtpCode.normalizeEmail(email);
    _codes.remove(key);
    _lastSentAt.remove(key);
  }
}

class OtpDispatchResult {
  const OtpDispatchResult.sent(this.otp)
    : ok = true,
      reason = null,
      message = '';

  const OtpDispatchResult.rejected(this.reason, this.message) : ok = false, otp = null;

  const OtpDispatchResult.failed(this.message) : ok = false, otp = null, reason = null;

  final bool ok;
  final OtpCode? otp;
  final OtpRejectReason? reason;
  final String message;
}