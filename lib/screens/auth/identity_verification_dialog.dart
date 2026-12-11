import 'package:material_ui/material_ui.dart';

import '../../models/fleet_models.dart';
import '../../services/biometric_service.dart';
import '../../services/database_service.dart';
import '../../theme/app_theme.dart';
import '../widgets/auth_layout.dart';

/// Xac thuc danh tinh truoc thao tac quan trong (vi du: bat dau chuyen di).
///
/// Thu tu xu ly:
/// 1. Sinh trac hoc (van tay / khuon mat / ma khoa thiet bi).
/// 2. Neu that bai hoac thiet bi khong ho tro -> fallback nhap mat khau tai khoan.
/// 3. Neu ca hai deu that bai -> tra ve false, khong chan cung nguoi dung.
Future<bool> verifyDriverIdentity({
  required BuildContext context,
  required FleetUser user,
  String reason = 'Xác nhận danh tính tài xế trước khi bắt đầu chuyến',
  BiometricService? biometricService,
}) async {
  final biometric = biometricService ?? BiometricService();
  final available = await biometric.isAvailable();

  if (!context.mounted) return false;

  if (available) {
    final result = await biometric.authenticate(reason: reason);
    if (result.isSuccess) return true;
    if (!context.mounted) return false;
    if (!result.shouldOfferPasswordFallback) {
      return false;
    }
  }

  if (!context.mounted) return false;
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _PasswordFallbackDialog(
          user: user,
          biometricUnavailable: !available,
        ),
      ) ??
      false;
}

class _PasswordFallbackDialog extends StatefulWidget {
  const _PasswordFallbackDialog({
    required this.user,
    required this.biometricUnavailable,
  });

  final FleetUser user;
  final bool biometricUnavailable;

  @override
  State<_PasswordFallbackDialog> createState() => _PasswordFallbackDialogState();
}

class _PasswordFallbackDialogState extends State<_PasswordFallbackDialog> {
  final password = TextEditingController();
  bool busy = false;
  bool obscure = true;
  String? error;

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final ok = await DatabaseService.instance.verifyPassword(
        widget.user.email,
        password.text,
      );
      if (!mounted) return;
      if (!ok) {
        setState(() => error = 'Mật khẩu không đúng. Vui lòng thử lại.');
        return;
      }
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = 'Không kiểm tra được mật khẩu: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Xác thực tài xế'),
    content: AuthLayout(
      padding: EdgeInsets.zero,
      children: [
        Icon(
          widget.biometricUnavailable
              ? Icons.password_rounded
              : Icons.fingerprint,
          size: 34,
          color: AppTheme.cyan,
        ),
        const SizedBox(height: 10),
        Text(
          widget.biometricUnavailable
              ? 'Thiết bị chưa cài vân tay hoặc mã khoá. Nhập mật khẩu tài khoản '
                    '${widget.user.email} để xác nhận.'
              : 'Sinh trắc học chưa xác nhận được. Nhập mật khẩu tài khoản '
                    '${widget.user.email} để tiếp tục.',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: AppTheme.textSecondary),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: password,
          obscureText: obscure,
          autofocus: true,
          enabled: !busy,
          decoration: InputDecoration(
            labelText: 'Mật khẩu tài khoản',
            suffixIcon: IconButton(
              onPressed: () => setState(() => obscure = !obscure),
              icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
            ),
          ),
          onSubmitted: (_) => _confirm(),
        ),
        if (error != null) ...[
          const SizedBox(height: 10),
          Text(
            error!,
            style: const TextStyle(color: AppTheme.dangerRed, fontSize: 12.5),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context, false),
        child: const Text('Huỷ'),
      ),
      FilledButton(
        onPressed: busy ? null : _confirm,
        child: Text(busy ? 'Đang kiểm tra…' : 'Xác nhận'),
      ),
    ],
  );
}