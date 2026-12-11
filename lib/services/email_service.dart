import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:intl/intl.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';

/// Ket qua gui email, dung de hien thi thong bao than thien cho nguoi dung.
enum EmailFailure {
  notConfigured,
  network,
  authentication,
  unknown,
}

class EmailSendResult {
  const EmailSendResult.success()
    : ok = true,
      failure = null,
      message = '';

  const EmailSendResult.failure(this.failure, this.message) : ok = false;

  final bool ok;
  final EmailFailure? failure;
  final String message;
}

/// Dich vu gui email qua Gmail SMTP.
///
/// Thong tin dang nhap duoc doc tu `.env` (da khai bao trong `flutter: assets:`)
/// nen khong bi dong goi vao ma nguon. Gmail SMTP dung STARTTLS o port 587.
class EmailService {
  EmailService({
    String? username,
    String? appPassword,
    this.timeout = const Duration(seconds: 25),
  }) : _overrideUsername = username,
       _overridePassword = appPassword;

  final String? _overrideUsername;
  final String? _overridePassword;
  final Duration timeout;

  static const String _host = 'smtp.gmail.com';
  static const int _port = 587;

  /// Gmail yeu cau App Password, thuong duoc user dan kem dau cach.
  String? get username {
    final raw = _overrideUsername ?? _envValue('GMAIL_USERNAME');
    final value = raw?.trim();
    if (value == null || value.isEmpty) return null;
    return value;
  }

  String? get appPassword {
    final raw = _overridePassword ?? _envValue('GMAIL_APP_PASSWORD');
    if (raw == null) return null;
    final value = raw.replaceAll(' ', '').trim();
    if (value.isEmpty) return null;
    return value;
  }

  bool get isConfigured => username != null && appPassword != null;

  /// Dia chi admin nhan canh bao SOS. Mac dinh la chinh tai khoan gui.
  String get adminRecipient {
    final raw = _envValue('SOS_ADMIN_EMAIL');
    final value = raw?.trim();
    if (value != null && value.isNotEmpty) return value;
    return username ?? '';
  }

  String? _envValue(String key) {
    try {
      return dotenv.maybeGet(key);
    } catch (_) {
      // dotenv chua duoc load (vi du trong unit test) -> coi nhu thieu cau hinh.
      return null;
    }
  }

  SmtpServer _buildServer() => SmtpServer(
    _host,
    port: _port,
    username: username,
    password: appPassword,
    ssl: false,
    allowInsecure: false,
  );

  /// Gui ma OTP dat lai mat khau.
  Future<EmailSendResult> sendOtpEmail({
    required String to,
    required String otp,
    required int validMinutes,
  }) {
    final text = '''
Xin chao,

Ma OTP dat lai mat khau he thong Fleet & Motion cua ban la:

    $otp

Ma co hieu luc trong $validMinutes phut va chi su dung duoc mot lan.
Neu ban khong yeu cau dat lai mat khau, hay bo qua email nay.

-- Fleet & Motion Telematics
''';
    return _send(
      to: to,
      subject: '[Fleet & Motion] Ma OTP dat lai mat khau',
      text: text,
    );
  }

  /// Gui canh bao SOS that kem vi tri GPS.
  Future<EmailSendResult> sendSosAlertEmail({
    required String adminEmail,
    required String driverName,
    required double lat,
    required double lng,
    required DateTime timestamp,
    String? licensePlate,
    String? phone,
  }) {
    final mapsLink = mapsUrl(lat, lng);
    final time = DateFormat('HH:mm:ss - dd/MM/yyyy').format(timestamp.toLocal());
    final plate = (licensePlate == null || licensePlate.trim().isEmpty)
        ? 'Chua cap nhat'
        : licensePlate;
    final contact = (phone == null || phone.trim().isEmpty)
        ? 'Chua cap nhat'
        : phone;

    final text = '''
CANH BAO SOS KHAN CAP

Tai xe: $driverName
Bien so xe: $plate
Dien thoai: $contact
Thoi diem: $time
Toa do: ${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}
Ban do: $mapsLink

He thong phat hien va cham manh va khong nhan duoc phan hoi an toan tu tai xe.
De nghi lien he ngay voi tai xe.

-- Fleet & Motion Telematics
''';

    return _send(
      to: adminEmail,
      subject: '[SOS] $driverName - $time',
      text: text,
    );
  }

  static String mapsUrl(double lat, double lng) =>
      'https://maps.google.com/?q=$lat,$lng';

  Future<EmailSendResult> _send({
    required String to,
    required String subject,
    required String text,
  }) async {
    final from = username;
    final password = appPassword;
    if (from == null || password == null) {
      return const EmailSendResult.failure(
        EmailFailure.notConfigured,
        'Chua cau hinh GMAIL_USERNAME / GMAIL_APP_PASSWORD trong file .env',
      );
    }
    if (to.trim().isEmpty) {
      return const EmailSendResult.failure(
        EmailFailure.unknown,
        'Dia chi email nguoi nhan dang trong',
      );
    }

    final message = Message()
      ..from = Address(from, 'Fleet & Motion Telematics')
      ..recipients.add(to.trim())
      ..subject = subject
      ..text = text;

    try {
      await send(message, _buildServer(), timeout: timeout);
      return const EmailSendResult.success();
    } on SocketException catch (error) {
      debugPrint('EmailService socket error: $error');
      return const EmailSendResult.failure(
        EmailFailure.network,
        'Khong co ket noi mang. Vui long kiem tra Wi-Fi va thu lai.',
      );
    } on TimeoutException {
      return const EmailSendResult.failure(
        EmailFailure.network,
        'Ket noi may chu Gmail qua lau. Vui long thu lai.',
      );
    } on SmtpClientAuthenticationException catch (error) {
      debugPrint('EmailService auth error: $error');
      return const EmailSendResult.failure(
        EmailFailure.authentication,
        'Gmail tu choi dang nhap. Kiem tra lai App Password trong file .env.',
      );
    } catch (error) {
      debugPrint('EmailService send error: $error');
      final raw = error.toString();
      final isAuth = raw.contains('535') ||
          raw.toLowerCase().contains('authentication') ||
          raw.toLowerCase().contains('username and password not accepted');
      return EmailSendResult.failure(
        isAuth ? EmailFailure.authentication : EmailFailure.unknown,
        isAuth
            ? 'Gmail tu choi dang nhap. Kiem tra lai App Password trong file .env.'
            : 'Gui email that bai: $raw',
      );
    }
  }
}