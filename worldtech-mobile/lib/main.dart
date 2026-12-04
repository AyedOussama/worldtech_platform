import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'controllers/session_controller.dart';
import 'data/mobile_api.dart';
import 'data/session_store.dart';
import 'screens/login_screen.dart';
import 'screens/missions_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/technician_profile_screen.dart';
import 'session_scope.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const WorldTechApp());
}

class WorldTechApp extends StatefulWidget {
  const WorldTechApp({super.key, this.session});

  final SessionController? session;

  @override
  State<WorldTechApp> createState() => _WorldTechAppState();
}

class _WorldTechAppState extends State<WorldTechApp> {
  late final SessionController _session =
      widget.session ??
      SessionController(api: MobileApi(), store: SecureSessionStore());

  @override
  void dispose() {
    if (widget.session == null) _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      controller: _session,
      child: MaterialApp(
        title: 'WorldTech',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        initialRoute: SplashScreen.route,
        routes: {
          SplashScreen.route: (_) => const SplashScreen(),
          OnboardingScreen.route: (_) => const OnboardingScreen(),
          LoginScreen.route: (_) => const LoginScreen(),
          SignupScreen.route: (_) => const SignupScreen(),
          MissionsScreen.route: (_) => const MissionsScreen(),
          TechnicianProfileScreen.route: (_) => const TechnicianProfileScreen(),
        },
      ),
    );
  }
}
