import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../widgets/app_logo.dart';
import '../widgets/glass_chip.dart';
import '../widgets/gradient_wave.dart';
import '../widgets/illustrations.dart';
import '../widgets/page_dots.dart';
import '../widgets/primary_button.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, this.initialPage = 0});

  static const String route = '/onboarding';

  final int initialPage;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  late final PageController _controller;
  late int _index;

  static const _pages = <_OnboardingData>[
    _OnboardingData(
      title: 'Interventions rapides,\nprès de vous',
      description: 'Un réseau de techniciens qualifiés intervient chez vous en un temps record, partout en France.',
    ),
    _OnboardingData(
      title: 'Des experts réseaux\n& systèmes',
      description: 'Installation, maintenance et sécurité : nos spécialistes couvrent tous vos besoins informatiques.',
    ),
    _OnboardingData(
      title: 'Vos missions IT,\nau bon endroit',
      description: "Rejoignez WorldTech et accédez à des missions d'intervention informatique près de chez vous.",
    ),
  ];

  @override
  void initState() {
    super.initState();
    _index = widget.initialPage.clamp(0, _pages.length - 1).toInt();
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_index < _pages.length - 1) {
      _controller.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _pages.length - 1;

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: AppColors.pageGradient),
            ),
          ),
          const BackgroundGlow(alignment: Alignment(-1.2, -1.05), size: 300),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: GradientWaves(height: 200),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AppLogo(vertical: false, markSize: 34),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _pages.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) {
                      final page = _pages[i];
                      return SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Stack(
                              children: [
                                OnboardingHero(height: 312),
                                const Positioned(
                                  left: 14,
                                  top: 46,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      GlassChip(
                                        icon: Icons.work_outline_rounded,
                                        label: 'Missions IT',
                                      ),
                                      SizedBox(height: 9),
                                      GlassChip(
                                        icon: Icons.location_on_outlined,
                                        label: 'Proche de vous',
                                      ),
                                      SizedBox(height: 9),
                                      GlassChip(
                                        icon: Icons.wifi_rounded,
                                        label: 'Réseaux & Systèmes',
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 26),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    page.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(fontSize: 29),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    page.description,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontSize: 13.5),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 18),
                  child: Column(
                    children: [
                      PageDots(count: _pages.length, index: _index),
                      const SizedBox(height: 20),
                      if (isLast) ...[
                        PrimaryButton(
                          label: 'Commencer',
                          onPressed: () =>
                              Navigator.of(context)
                                  .pushNamed(SignupScreen.route),
                        ),
                        const SizedBox(height: 12),
                        SecondaryButton(
                          label: "J'ai déjà un compte",
                          onPressed: () =>
                              Navigator.of(context)
                                  .pushNamed(LoginScreen.route),
                        ),
                      ] else
                        PrimaryButton(label: 'Suivant', onPressed: _next),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingData {
  const _OnboardingData({required this.title, required this.description});

  final String title;
  final String description;
}
