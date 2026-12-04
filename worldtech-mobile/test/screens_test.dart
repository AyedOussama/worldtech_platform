import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:worldtech/screens/login_screen.dart';
import 'package:worldtech/screens/onboarding_screen.dart';
import 'package:worldtech/screens/signup_screen.dart';
import 'package:worldtech/screens/splash_screen.dart';
import 'package:worldtech/theme/app_theme.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
    await tester.pump(const Duration(milliseconds: 350));
  }

  Future<void> withSurface(
    WidgetTester tester,
    Size size,
    Future<void> Function() body,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await body();
  }

  testWidgets('Login screen lays out on a small phone', (tester) async {
    await withSurface(tester, const Size(360, 740), () async {
      await pumpScreen(tester, const LoginScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Connexion'), findsOneWidget);
      expect(find.text('Continuer avec Google'), findsOneWidget);
    });
  });

  testWidgets('Signup screen lays out on a small phone', (tester) async {
    await withSurface(tester, const Size(360, 740), () async {
      await pumpScreen(tester, const SignupScreen());
      expect(tester.takeException(), isNull);
      expect(find.text('Créer mon compte'), findsWidgets);
    });
  });

  testWidgets('Onboarding screen lays out and reaches the last page', (
    tester,
  ) async {
    await withSurface(tester, const Size(360, 740), () async {
      await pumpScreen(tester, const OnboardingScreen());
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Suivant'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Suivant'));
      await tester.pumpAndSettle();

      expect(find.text('Commencer'), findsOneWidget);
      expect(find.text("J'ai déjà un compte"), findsOneWidget);
    });
  });

  testWidgets('Splash screen renders without overflow', (tester) async {
    await withSurface(tester, const Size(360, 740), () async {
      await pumpScreen(tester, const SplashScreen());
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
