import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:worldtech/controllers/session_controller.dart';
import 'package:worldtech/screens/login_screen.dart';
import 'package:worldtech/screens/missions_screen.dart';
import 'package:worldtech/screens/signup_screen.dart';
import 'package:worldtech/session_scope.dart';
import 'package:worldtech/theme/app_theme.dart';

import 'support/fakes.dart';

void main() {
  const sizes = [
    Size(320, 568),
    Size(390, 844),
    Size(768, 1024),
    Size(1020, 800),
    Size(1440, 1000),
  ];

  testWidgets('auth and missions layouts do not overflow', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final size in sizes) {
      tester.view.physicalSize = size;

      for (final screen in <Widget>[
        const LoginScreen(),
        const SignupScreen(),
      ]) {
        final controller = SessionController(
          api: FakeGateway(),
          store: MemorySessionStore(),
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          SessionScope(
            controller: controller,
            child: MaterialApp(theme: AppTheme.light, home: screen),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: '${screen.runtimeType} overflowed at $size',
        );
      }

      final controller = SessionController(
        api: FakeGateway(),
        store: MemorySessionStore(testTokens()),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        SessionScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const MissionsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester.takeException(),
        isNull,
        reason: 'MissionsScreen overflowed at $size',
      );
    }
  });

  testWidgets('search card expands when moving to desktop width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = SessionController(
      api: FakeGateway(),
      store: MemorySessionStore(testTokens()),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      SessionScope(
        controller: controller,
        child: MaterialApp(theme: AppTheme.light, home: const MissionsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Rechercher'), findsNothing);

    tester.view.physicalSize = const Size(1440, 1000);
    await tester.pumpAndSettle();

    expect(find.text('Rechercher'), findsOneWidget);
  });
}
