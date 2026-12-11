import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/otp_code.dart';
import '../../services/database_service.dart';
import '../../services/otp_service.dart';
import '../../theme/app_theme.dart';
import '../widgets/auth_layout.dart';

/// Luong 3 buoc: nhap email -> nhap OTP -> dat mat khau moi.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, this.initialEmail = ''});

  final String initialEmail;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  static const int _resendCooldownSeconds = 60;

  final OtpService otp = OtpService();
  final email = TextEditingController();
  final otpInput = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();

  Timer? _cooldownTimer;
  int cooldownSeconds = 0;
  int step = 0;
  bool sending = false;
  bool submitting = false;
  bool obscure = true;
  String? error;

  @override
  void initState() {
    super.initState();
    email.text = widget.initialEmail;
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    email.dispose();
    otpInput.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => cooldownSeconds = _resendCooldownSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (cooldownSeconds <= 1) {
        timer.cancel();
        setState(() => cooldownSeconds = 0);
      } else {
        setState(() => cooldownSeconds -= 1);
      }
    });
  }

  Future<void> _sendOtp() async {
    if (sending) return;
    final target = email.text.trim();
    if (!target.contains('@')) {
      setState(() => error = 'Hãy nhập đúng địa chỉ email tài khoản.');
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    try {
      final user = await DatabaseService.instance.findUserByEmail(target);
      if (!mounted) return;
      if (user == null) {
        setState(() => error = 'Email này không có trong hệ thống.');
        return;
      }
      final result = await otp.requestOtp(
        email: target,
        purpose: OtpPurpose.resetPassword,
      );
      if (!mounted) return;
      if (!result.ok) {
        setState(() => error = result.message);
        return;
      }
      setState(() {
        step = 1;
        otpInput.clear();
      });
      _startCooldown();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã gửi mã OTP tới $target')),
      );
    } catch (e) {
      if (mounted) setState(() => error = 'Không gửi được OTP: $e');
    } finally {
      if (mounted) setState(() => sending = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (submitting) return;
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      final target = email.text.trim();
      final verification = otp.verifyOtp(
        email: target,
        input: otpInput.text,
        purpose: OtpPurpose.resetPassword,
      );
      if (!mounted) return;
      if (!verification.ok) {
        setState(() => error = verification.message);
        return;
      }
      setState(() => step = 2);
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  Future<void> _savePassword() async {
    if (submitting) return;
    final pass = newPassword.text;
    if (pass.length < 6) {
      setState(() => error = 'Mật khẩu mới cần ít nhất 6 ký tự.');
      return;
    }
    if (pass != confirmPassword.text) {
      setState(() => error = 'Mật khẩu nhập lại không khớp.');
      return;
    }
    setState(() {
      submitting = true;
      error = null;
    });
    try {
      final ok = await DatabaseService.instance.resetPassword(
        email: email.text.trim(),
        newPassword: pass,
      );
      if (!mounted) return;
      if (!ok) {
        setState(() => error = 'Không tìm thấy tài khoản để cập nhật.');
        return;
      }
      otp.clear(email.text.trim());
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = 'Lỗi khi lưu mật khẩu: $e');
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Đặt lại mật khẩu')),
    body: AuthLayout(
      children: [
        const Icon(Icons.lock_reset, size: 38, color: AppTheme.cyan),
        const SizedBox(height: 12),
        Text(
          _stepTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 6),
        Text(
          _stepHint,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12.5),
        ),
        const SizedBox(height: 20),
        ...switch (step) {
          0 => _emailStep(),
          1 => _otpStep(),
          _ => _passwordStep(),
        },
        if (error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.dangerRed.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppTheme.dangerRed.withValues(alpha: 0.35),
              ),
            ),
            child: Text(
              error!,
              style: const TextStyle(color: AppTheme.dangerRed, fontSize: 12.5),
            ),
          ),
        ],
      ],
    ),
  );

  String get _stepTitle => switch (step) {
    0 => 'BƯỚC 1 · XÁC NHẬN EMAIL',
    1 => 'BƯỚC 2 · NHẬP MÃ OTP',
    _ => 'BƯỚC 3 · ĐẶT MẬT KHẨU MỚI',
  };

  String get _stepHint => switch (step) {
    0 => 'Mã OTP 6 số sẽ được gửi từ hộp thư Gmail của hệ thống.',
    1 => 'Mã có hiệu lực 5 phút. Kiểm tra cả mục Thư rác.',
    _ => 'Mật khẩu mới được lưu dưới dạng SHA-256 trong SQLite.',
  };

  List<Widget> _emailStep() => [
    TextField(
      controller: email,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.done,
      enabled: !sending,
      decoration: const InputDecoration(labelText: 'Email tài khoản'),
      onSubmitted: (_) => _sendOtp(),
    ),
    const SizedBox(height: 18),
    FilledButton(
      onPressed: sending ? null : _sendOtp,
      child: sending
          ? const _ButtonLoading(label: 'Đang gửi OTP…')
          : const Text('Gửi mã OTP'),
    ),
  ];

  List<Widget> _otpStep() => [
    TextField(
      controller: otpInput,
      keyboardType: TextInputType.number,
      maxLength: 6,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 24, letterSpacing: 8),
      decoration: const InputDecoration(
        labelText: 'Mã OTP',
        counterText: '',
      ),
      onSubmitted: (_) => _verifyOtp(),
    ),
    const SizedBox(height: 10),
    FilledButton(
      onPressed: submitting ? null : _verifyOtp,
      child: submitting
          ? const _ButtonLoading(label: 'Đang kiểm tra…')
          : const Text('Xác nhận OTP'),
    ),
    const SizedBox(height: 6),
    Wrap(
      alignment: WrapAlignment.spaceBetween,
      children: [
        TextButton(
          onPressed: () => setState(() {
            step = 0;
            error = null;
            otpInput.clear();
          }),
          child: const Text('Đổi email'),
        ),
        TextButton(
          onPressed: sending || cooldownSeconds > 0 ? null : _sendOtp,
          child: Text(
            cooldownSeconds > 0
                ? 'Gửi lại sau ${cooldownSeconds}s'
                : 'Gửi lại mã OTP',
          ),
        ),
      ],
    ),
  ];

  List<Widget> _passwordStep() => [
    TextField(
      controller: newPassword,
      obscureText: obscure,
      decoration: InputDecoration(
        labelText: 'Mật khẩu mới',
        suffixIcon: IconButton(
          onPressed: () => setState(() => obscure = !obscure),
          icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
        ),
      ),
    ),
    const SizedBox(height: 12),
    TextField(
      controller: confirmPassword,
      obscureText: obscure,
      decoration: const InputDecoration(labelText: 'Nhập lại mật khẩu mới'),
      onSubmitted: (_) => _savePassword(),
    ),
    const SizedBox(height: 18),
    FilledButton(
      onPressed: submitting ? null : _savePassword,
      child: submitting
          ? const _ButtonLoading(label: 'Đang lưu…')
          : const Text('Lưu mật khẩu mới'),
    ),
  ];
}

class _ButtonLoading extends StatelessWidget {
  const _ButtonLoading({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    mainAxisSize: MainAxisSize.min,
    children: [
      const SizedBox(
        width: 16,
        height: 16,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
      const SizedBox(width: 10),
      Text(label),
    ],
  );
}