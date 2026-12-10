import 'package:material_ui/material_ui.dart';

import '../services/database_service.dart';
import '../theme/app_theme.dart';
import 'admin/admin_home_screen.dart';
import 'driver/driver_home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool driverLogin = false;

  Future<void> signIn() async {
    setState(() => busy = true);
    final user = await DatabaseService.instance.login(
      driverLogin ? email.text : 'admin@fleet.vn',
      password.text,
    );
    if (!mounted) return;
    setState(() => busy = false);
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Email hoặc mật khẩu không đúng')),
      );
      return;
    }
    await Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => user.isAdmin
            ? const AdminHomeScreen()
            : DriverHomeScreen(currentUser: user),
      ),
    );
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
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
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
