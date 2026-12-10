import 'package:material_ui/material_ui.dart';

import 'screens/login_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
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
