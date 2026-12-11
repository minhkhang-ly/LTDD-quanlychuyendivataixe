import 'dart:math';

import 'package:driver_trip_tracker/models/otp_code.dart';
import 'package:driver_trip_tracker/services/email_service.dart';
import 'package:driver_trip_tracker/services/otp_service.dart';
import 'package:driver_trip_tracker/services/password_hasher.dart';
import 'package:flutter_test/flutter_test.dart';

/// EmailService gia: khong cham mang, ghi lai ma OTP da "gui".
class _FakeEmailService extends EmailService {
  _FakeEmailService({this.shouldFail = false}) : super(username: 'a@b.c', appPassword: 'x');

  final bool shouldFail;
  final List<String> sentOtpCodes = [];

  @override
  Future<EmailSendResult> sendOtpEmail({
    required String to,
    required String otp,
    required int validMinutes,
  }) async {
    if (shouldFail) {
      return const EmailSendResult.failure(
        EmailFailure.network,
        'Khong co ket noi mang.',
      );
    }
    sentOtpCodes.add(otp);
    return const EmailSendResult.success();
  }
}

void main() {
  group('PasswordHasher', () {
    test('bam mat khau thanh chuoi SHA-256 co salt', () {
      final hashed = PasswordHasher.hash('123456', saltSeed: 'admin@fleet.vn');
      expect(PasswordHasher.isHashed(hashed), isTrue);
      expect(hashed.contains('123456'), isFalse);

      final parts = hashed.split(r'$');
      expect(parts.length, 3);
      expect(parts.first, 'sha256');
      expect(parts[2].length, 64); // SHA-256 hex digest
    });

    test('cung mat khau + cung salt cho ra cung hash', () {
      final a = PasswordHasher.hash('abc123', saltSeed: 'user@fleet.vn');
      final b = PasswordHasher.hash('abc123', saltSeed: 'user@fleet.vn');
      expect(a, b);
    });

    test('salt khac nhau cho ra hash khac nhau', () {
      final a = PasswordHasher.hash('abc123', saltSeed: 'user1@fleet.vn');
      final b = PasswordHasher.hash('abc123', saltSeed: 'user2@fleet.vn');
      expect(a, isNot(b));
    });

    test('verify dung voi mat khau goc', () {
      final hashed = PasswordHasher.hash('123456', saltSeed: 'admin@fleet.vn');
      expect(PasswordHasher.verify('123456', hashed), isTrue);
    });

    test('verify sai khi mat khau khong khop', () {
      final hashed = PasswordHasher.hash('123456', saltSeed: 'admin@fleet.vn');
      expect(PasswordHasher.verify('123457', hashed), isFalse);
      expect(PasswordHasher.verify('', hashed), isFalse);
    });

    test('verify van chap nhan ban ghi plaintext cu de migration khong loi', () {
      expect(PasswordHasher.isHashed('123456'), isFalse);
      expect(PasswordHasher.verify('123456', '123456'), isTrue);
      expect(PasswordHasher.verify('sai', '123456'), isFalse);
    });

    test('verify tu choi chuoi hash bi sua doi', () {
      final hashed = PasswordHasher.hash('123456', saltSeed: 'admin@fleet.vn');
      final tampered = '${hashed.substring(0, hashed.length - 2)}ff';
      expect(PasswordHasher.verify('123456', tampered), isFalse);
    });
  });

  group('generateOtpCode', () {
    test('luon la 6 chu so', () {
      for (var i = 0; i < 50; i++) {
        final code = generateOtpCode(Random(i));
        expect(code.length, 6);
        expect(RegExp(r'^\d{6}$').hasMatch(code), isTrue);
      }
    });
  });

  group('OtpService', () {
    late DateTime now;
    DateTime clock() => now;

    setUp(() => now = DateTime(2026, 6, 1, 8));

    test('OTP dung va con han duoc chap nhan', () async {
      final email = _FakeEmailService();
      final service = OtpService(
        emailService: email,
        random: Random(7),
        clock: clock,
      );

      final dispatch = await service.requestOtp(
        email: 'lan08126@gmail.com',
        purpose: OtpPurpose.resetPassword,
      );
      expect(dispatch.ok, isTrue);
      expect(email.sentOtpCodes.single.length, 6);

      final result = service.verifyOtp(
        email: 'lan08126@gmail.com',
        input: email.sentOtpCodes.single,
        purpose: OtpPurpose.resetPassword,
      );
      expect(result.ok, isTrue);
    });

    test('OTP het han sau 5 phut', () async {
      final email = _FakeEmailService();
      final service = OtpService(
        emailService: email,
        random: Random(11),
        clock: clock,
      );
      await service.requestOtp(
        email: 'a@fleet.vn',
        purpose: OtpPurpose.resetPassword,
      );

      now = now.add(const Duration(minutes: 4, seconds: 59));
      expect(
        service
            .verifyOtp(
              email: 'a@fleet.vn',
              input: email.sentOtpCodes.single,
              purpose: OtpPurpose.resetPassword,
            )
            .ok,
        isTrue,
      );
    });

    test('OTP qua 5 phut bi tu choi voi ly do expired', () async {
      final email = _FakeEmailService();
      final service = OtpService(
        emailService: email,
        random: Random(3),
        clock: clock,
      );
      await service.requestOtp(
        email: 'b@fleet.vn',
        purpose: OtpPurpose.resetPassword,
      );
      final code = email.sentOtpCodes.single;

      now = now.add(const Duration(minutes: 5, seconds: 1));
      final result = service.verifyOtp(email: 'b@fleet.vn', input: code);
      expect(result.ok, isFalse);
      expect(result.reason, OtpRejectReason.expired);
    });

    test('sai ma OTP bi tu choi va ma dung sau do van dung duoc', () async {
      final email = _FakeEmailService();
      final service = OtpService(
        emailService: email,
        random: Random(5),
        clock: clock,
      );
      await service.requestOtp(
        email: 'c@fleet.vn',
        purpose: OtpPurpose.resetPassword,
      );
      final code = email.sentOtpCodes.single;

      final wrong = service.verifyOtp(email: 'c@fleet.vn', input: '000000');
      expect(wrong.ok, isFalse);
      expect(wrong.reason, OtpRejectReason.invalidCode);

      final right = service.verifyOtp(email: 'c@fleet.vn', input: code);
      expect(right.ok, isTrue);
    });

    test('OTP chi dung duoc mot lan', () async {
      final email = _FakeEmailService();
      final service = OtpService(
        emailService: email,
        random: Random(13),
        clock: clock,
      );
      await service.requestOtp(
        email: 'd@fleet.vn',
        purpose: OtpPurpose.resetPassword,
      );
      final code = email.sentOtpCodes.single;

      expect(service.verifyOtp(email: 'd@fleet.vn', input: code).ok, isTrue);
      final again = service.verifyOtp(email: 'd@fleet.vn', input: code);
      expect(again.ok, isFalse);
      expect(again.reason, OtpRejectReason.alreadyUsed);
    });

    test('cooldown 60 giay chan gui lai ma', () async {
      final email = _FakeEmailService();
      final service = OtpService(
        emailService: email,
        random: Random(17),
        clock: clock,
      );
      await service.requestOtp(
        email: 'e@fleet.vn',
        purpose: OtpPurpose.resetPassword,
      );

      final blocked = await service.requestOtp(
        email: 'e@fleet.vn',
        purpose: OtpPurpose.resetPassword,
      );
      expect(blocked.ok, isFalse);
      expect(blocked.reason, OtpRejectReason.cooldown);
      expect(service.cooldownRemaining('e@fleet.vn').inSeconds, 60);

      now = now.add(const Duration(seconds: 61));
      expect(service.cooldownRemaining('e@fleet.vn'), Duration.zero);
      final allowed = await service.requestOtp(
        email: 'e@fleet.vn',
        purpose: OtpPurpose.resetPassword,
      );
      expect(allowed.ok, isTrue);
    });

    test('gui email that bai thi khong luu ma va khong chan gui lai', () async {
      final email = _FakeEmailService(shouldFail: true);
      final service = OtpService(
        emailService: email,
        random: Random(19),
        clock: clock,
      );
      final dispatch = await service.requestOtp(
        email: 'f@fleet.vn',
        purpose: OtpPurpose.resetPassword,
      );
      expect(dispatch.ok, isFalse);
      expect(dispatch.otp, isNull);
      expect(service.pendingCode('f@fleet.vn'), isNull);
      expect(service.cooldownRemaining('f@fleet.vn'), Duration.zero);
    });

    test('OTP cua muc dich khac khong dung duoc', () async {
      final email = _FakeEmailService();
      final service = OtpService(
        emailService: email,
        random: Random(23),
        clock: clock,
      );
      await service.requestOtp(
        email: 'g@fleet.vn',
        purpose: OtpPurpose.changePassword,
      );
      final result = service.verifyOtp(
        email: 'g@fleet.vn',
        input: email.sentOtpCodes.single,
        purpose: OtpPurpose.resetPassword,
      );
      expect(result.ok, isFalse);
      expect(result.reason, OtpRejectReason.notRequested);
    });

    test('nhap sai qua so lan cho phep thi huy ma', () async {
      final email = _FakeEmailService();
      final service = OtpService(
        emailService: email,
        random: Random(29),
        clock: clock,
        maxAttempts: 3,
      );
      await service.requestOtp(
        email: 'h@fleet.vn',
        purpose: OtpPurpose.resetPassword,
      );
      for (var i = 0; i < 3; i++) {
        service.verifyOtp(email: 'h@fleet.vn', input: '000000');
      }
      final result = service.verifyOtp(email: 'h@fleet.vn', input: '000000');
      expect(result.ok, isFalse);
      expect(result.reason, OtpRejectReason.tooManyAttempts);
      expect(service.pendingCode('h@fleet.vn'), isNull);
    });
  });

  group('EmailService', () {
    test('mapsUrl tao link Google Maps dung dinh dang', () {
      expect(
        EmailService.mapsUrl(10.8505, 106.7719),
        'https://maps.google.com/?q=10.8505,106.7719',
      );
    });

    test('thieu cau hinh thi bao notConfigured thay vi crash', () async {
      final service = EmailService(username: '', appPassword: '');
      final result = await service.sendOtpEmail(
        to: 'x@fleet.vn',
        otp: '123456',
        validMinutes: 5,
      );
      expect(result.ok, isFalse);
      expect(result.failure, EmailFailure.notConfigured);
      expect(service.isConfigured, isFalse);
    });

    test('app password duoc chuan hoa bo dau cach', () {
      final service = EmailService(
        username: ' ljrui999@gmail.com ',
        appPassword: 'mugu xprv bbvn xwda',
      );
      expect(service.username, 'ljrui999@gmail.com');
      expect(service.appPassword, 'muguxprvbbvnxwda');
      expect(service.isConfigured, isTrue);
    });
  });
}