import 'package:material_ui/material_ui.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

import 'screens/login_screen.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // `.env` duoc khai bao trong muc assets cua pubspec.yaml. Neu thieu file
  // (vi du clone repo ma chua tao .env), app van chay o che do mo phong.
  await dotenv.load(fileName: '.env', isOptional: true);
  runApp(const FleetMotionApp());
}

class FleetMotionApp extends StatelessWidget {
  const FleetMotionApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Fleet & Motion Telematics',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.darkTheme,
    home: const LoginScreen(),
  );
}
