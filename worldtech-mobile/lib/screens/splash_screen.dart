import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../session_scope.dart';
import '../theme/app_colors.dart';
import '../widgets/app_logo.dart';
import '../widgets/gradient_wave.dart';
import '../widgets/illustrations.dart';
import 'missions_screen.dart';
import 'onboarding_screen.dart';
import 'technician_profile_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, this.autoNavigate = true});

  static const String route = '/';

  final bool autoNavigate;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  // Durée minimale d'affichage de la marque. La vérification de session
  // (stockage sécurisé + /me) démarre immédiatement et tourne en parallèle,
  // au lieu d'attendre la fin de l'animation comme auparavant (1,9 s + réseau).
  static const Duration _minimumDisplay = Duration(milliseconds: 1100);

  late final AnimationController _progress;
  Timer? _timer;
  Future<void>? _bootstrap;

  @override
  void initState() {
    super.initState();
    _progress = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..forward();
    if (widget.autoNavigate) {
      _timer = Timer(_minimumDisplay, _goToNext);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.autoNavigate || _bootstrap != null) return;
    final session = context
        .getInheritedWidgetOfExactType<SessionScope>()
        ?.notifier;
    if (session == null) return;
    _bootstrap = session.bootstrap().catchError((Object _) {});
  }

  Future<void> _goToNext() async {
    final session = SessionScope.read(context);
    await (_bootstrap ??= session.bootstrap().catchError((Object _) {}));
    if (!mounted) return;
    final route = session.hasSession
        ? session.canDiscover
              ? MissionsScreen.route
              : TechnicianProfileScreen.route
        : OnboardingScreen.route;
    Navigator.of(context).pushReplacementNamed(route);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.pageGradient),
            ),
          ),
          const BackgroundGlow(alignment: Alignment(1.15, -1.1), size: 360),
          const Positioned(
            left: 0,
            right: 0,
            bottom: -10,
            child: SplashGlobe(height: 360),
          ),
          SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const AppLogo(
                    vertical: true,
                    markSize: 112,
                    showTagline: true,
                  ),
                  const SizedBox(height: 54),
                  _ProgressBar(animation: _progress),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 156,
      height: 6,
      decoration: BoxDecoration(
        color: AppColors.softBlue,
        borderRadius: BorderRadius.circular(6),
      ),
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          return Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: animation.value,
              child: Container(
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.blue.withValues(alpha: 0.35),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
