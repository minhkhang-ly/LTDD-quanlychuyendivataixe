import 'package:material_ui/material_ui.dart';

import '../../models/fleet_models.dart';
import '../../models/otp_code.dart';
import '../../services/database_service.dart';
import '../../services/otp_service.dart';
import '../../theme/app_theme.dart';
import '../widgets/auth_layout.dart';

/// Doi mat khau cho tai khoan dang dang nhap.
///
/// Xac thuc 2 buoc: mat khau hien tai -> OTP qua Gmail -> mat khau moi.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.user});

  final FleetUser user;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final OtpService otp = OtpService();
  final currentPassword = TextEditingController();
  final otpInput = TextEditingController();
  final newPassword = TextEditingController();
  final confirmPassword = TextEditingController();

  bool busy = false;
  bool obscure = true;
  bool otpSent = false;
  String? error;

  @override
  void dispose() {
    currentPassword.dispose();
    otpInput.dispose();
    newPassword.dispose();
    confirmPassword.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final verified = await DatabaseService.instance.verifyPassword(
        widget.user.email,
        currentPassword.text,
      );
      if (!mounted) return;
      if (!verified) {
        setState(() => error = 'Mật khẩu hiện tại không đúng.');
        return;
      }
      final result = await otp.requestOtp(
        email: widget.user.email,
        purpose: OtpPurpose.changePassword,
      );
      if (!mounted) return;
      if (!result.ok) {
        setState(() => error = result.message);
        return;
      }
      setState(() {
        otpSent = true;
        otpInput.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã gửi mã OTP tới ${widget.user.email}')),
      );
    } catch (e) {
      if (mounted) setState(() => error = 'Không gửi được OTP: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _submit() async {
    if (busy || !otpSent) return;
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
      busy = true;
      error = null;
    });
    try {
      final verification = otp.verifyOtp(
        email: widget.user.email,
        input: otpInput.text,
        purpose: OtpPurpose.changePassword,
      );
      if (!mounted) return;
      if (!verification.ok) {
        setState(() => error = verification.message);
        return;
      }
      final ok = await DatabaseService.instance.changePassword(
        userId: widget.user.id,
        currentPassword: currentPassword.text,
        newPassword: pass,
      );
      if (!mounted) return;
      if (!ok) {
        setState(() => error = 'Không cập nhật được mật khẩu. Thử lại sau.');
        return;
      }
      otp.clear(widget.user.email);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = 'Lỗi khi đổi mật khẩu: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Đổi mật khẩu')),
    body: AuthLayout(
      children: [
        const Icon(Icons.security, size: 36, color: AppTheme.cyan),
        const SizedBox(height: 12),
        Text(
          'Tài khoản: ${widget.user.email}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: currentPassword,
          obscureText: obscure,
          enabled: !busy,
          decoration: InputDecoration(
            labelText: 'Mật khẩu hiện tại',
            suffixIcon: IconButton(
              onPressed: () => setState(() => obscure = !obscure),
              icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (!otpSent)
          FilledButton(
            onPressed: busy ? null : _sendOtp,
            child: Text(busy ? 'Đang gửi OTP…' : 'Gửi mã OTP xác nhận'),
          )
        else ...[
          TextField(
            controller: otpInput,
            keyboardType: TextInputType.number,
            maxLength: 6,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, letterSpacing: 6),
            decoration: const InputDecoration(
              labelText: 'Mã OTP (hiệu lực 5 phút)',
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: newPassword,
            obscureText: obscure,
            decoration: const InputDecoration(labelText: 'Mật khẩu mới'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: confirmPassword,
            obscureText: obscure,
            decoration: const InputDecoration(labelText: 'Nhập lại mật khẩu mới'),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: busy ? null : _submit,
            child: Text(busy ? 'Đang cập nhật…' : 'Xác nhận đổi mật khẩu'),
          ),
        ],
        if (error != null) ...[
          const SizedBox(height: 12),
          Text(
            error!,
            style: const TextStyle(color: AppTheme.dangerRed, fontSize: 12.5),
          ),
        ],
      ],
    ),
  );
}