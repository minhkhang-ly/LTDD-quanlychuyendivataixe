import 'package:material_ui/material_ui.dart';

import '../models/fleet_models.dart';
import '../services/biometric_service.dart';
import '../services/database_service.dart';
import '../theme/app_theme.dart';
import 'admin/admin_home_screen.dart';
import 'auth/reset_password_screen.dart';
import 'driver/driver_home_screen.dart';
import 'widgets/auth_layout.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final BiometricService biometric = BiometricService();

  bool busy = false;
  bool driverLogin = false;
  bool checkingBiometric = true;
  bool biometricAvailable = false;
  String? quickEmail;

  @override
  void initState() {
    super.initState();
    _loadBiometricState();
  }

  Future<void> _loadBiometricState() async {
    final available = await biometric.isAvailable();
    final storedEmail = await biometric.enabledEmail();
    final enabled = storedEmail != null && await biometric.isEnabled(storedEmail);
    if (!mounted) return;
    setState(() {
      biometricAvailable = available;
      quickEmail = enabled ? storedEmail : null;
      checkingBiometric = false;
      if (quickEmail != null) {
        driverLogin = true;
        email.text = quickEmail!;
      }
    });
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openHome(FleetUser user) async {
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => user.isAdmin
            ? AdminHomeScreen(currentUser: user)
            : DriverHomeScreen(currentUser: user),
      ),
    );
  }

  Future<void> signIn() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final user = await DatabaseService.instance.login(
        driverLogin ? email.text : DatabaseService.adminEmail,
        password.text,
      );
      if (!mounted) return;
      if (user == null) {
        _snack('Email hoặc mật khẩu không đúng');
        return;
      }
      password.clear();
      await _offerBiometricEnrollment(user);
      if (!mounted) return;
      await _openHome(user);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  /// Sau lan dang nhap thanh cong dau tien, hoi nguoi dung co bat dang nhap
  /// nhanh bang van tay / khuon mat khong.
  Future<void> _offerBiometricEnrollment(FleetUser user) async {
    if (!biometricAvailable) return;
    if (await biometric.isEnabled(user.email)) return;
    if (!mounted) return;

    final enable = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Bật đăng nhập sinh trắc học?'),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Text(
              'Lần sau bạn có thể mở ứng dụng bằng vân tay hoặc khuôn mặt '
              'thay vì nhập lại mật khẩu cho tài khoản ${user.email}.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Để sau'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Bật ngay'),
          ),
        ],
      ),
    );
    if (enable != true) return;

    final result = await biometric.authenticate(
      reason: 'Xác nhận vân tay để bật đăng nhập nhanh',
    );
    if (result.isSuccess) {
      await biometric.setEnabled(user.email, true);
      await DatabaseService.instance.setBiometricEnabled(user.id, true);
      if (mounted) setState(() => quickEmail = user.email.trim().toLowerCase());
      _snack('Đã bật đăng nhập sinh trắc học cho ${user.email}');
    } else {
      _snack('Chưa bật được sinh trắc học: ${_biometricReason(result)}');
    }
  }

  String _biometricReason(BiometricResult result) => switch (result.outcome) {
    BiometricOutcome.canceled => 'bạn đã huỷ xác thực',
    BiometricOutcome.unavailable => 'thiết bị chưa cài vân tay hoặc mã khoá',
    BiometricOutcome.lockout => 'cảm biến tạm khoá, thử lại sau',
    BiometricOutcome.failed => 'xác thực không khớp',
    _ => result.message ?? 'lỗi không xác định',
  };

  /// Dang nhap nhanh bang sinh trac hoc cho tai khoan da bat.
  Future<void> signInWithBiometric() async {
    final targetEmail = quickEmail;
    if (busy || targetEmail == null) return;
    setState(() => busy = true);
    try {
      final result = await biometric.authenticate(
        reason: 'Đăng nhập vào Hệ thống điều phối & giám sát hành trình',
      );
      if (!mounted) return;
      if (!result.isSuccess) {
        _snack('Xác thực không thành công: ${_biometricReason(result)}');
        return;
      }
      final user = await DatabaseService.instance.findUserByEmail(targetEmail);
      if (!mounted) return;
      if (user == null) {
        await biometric.setEnabled(targetEmail, false);
        setState(() => quickEmail = null);
        _snack('Tài khoản không còn tồn tại. Hãy đăng nhập bằng mật khẩu.');
        return;
      }
      await _openHome(user);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _openResetFlow() async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ResetPasswordScreen(initialEmail: email.text),
      ),
    );
    if (done == true && mounted) {
      _snack('Đã đặt lại mật khẩu. Hãy đăng nhập bằng mật khẩu mới.');
    }
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AuthLayout(
      children: [
        const Icon(
          Icons.local_shipping_outlined,
          size: 42,
          color: AppTheme.cyan,
        ),
        const SizedBox(height: 16),
        const Text(
          'HỆ THỐNG ĐIỀU PHỐI & GIÁM SÁT HÀNH TRÌNH',
          textAlign: TextAlign.center,
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
        ),
        const SizedBox(height: 24),
        if (driverLogin) ...[
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: password,
          obscureText: true,
          decoration: const InputDecoration(labelText: 'Mật khẩu'),
          onSubmitted: (_) => signIn(),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: busy ? null : signIn,
          child: Text(busy ? 'Đang xác thực…' : 'Đăng nhập'),
        ),
        if (!checkingBiometric && quickEmail != null) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: busy ? null : signInWithBiometric,
            icon: const Icon(Icons.fingerprint),
            label: Text('Đăng nhập bằng sinh trắc học ($quickEmail)'),
          ),
        ],
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      driverLogin = !driverLogin;
                      password.clear();
                    }),
              child: Text(
                driverLogin ? 'Đăng nhập Admin' : 'Đăng nhập tài xế',
              ),
            ),
            TextButton(
              onPressed: busy ? null : _openResetFlow,
              child: const Text('Quên mật khẩu?'),
            ),
          ],
        ),
      ],
    ),
  );
}