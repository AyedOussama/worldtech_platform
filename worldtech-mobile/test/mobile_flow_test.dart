import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:worldtech/controllers/session_controller.dart';
import 'package:worldtech/data/mobile_models.dart';
import 'package:worldtech/screens/login_screen.dart';
import 'package:worldtech/screens/missions_screen.dart';
import 'package:worldtech/screens/signup_screen.dart';
import 'package:worldtech/screens/technician_profile_screen.dart';
import 'package:worldtech/session_scope.dart';
import 'package:worldtech/theme/app_theme.dart';
import 'package:worldtech/widgets/primary_button.dart';

import 'support/fakes.dart';

void main() {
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

  testWidgets('login opens the missions screen with an active technician', (
    tester,
  ) async {
    await withSurface(tester, const Size(390, 844), () async {
      final gateway = FakeGateway();
      final controller = SessionController(
        api: gateway,
        store: MemorySessionStore(),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        SessionScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light,
            initialRoute: LoginScreen.route,
            routes: {
              LoginScreen.route: (_) => const LoginScreen(),
              MissionsScreen.route: (_) => const MissionsScreen(),
            },
          ),
        ),
      );

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'tech@example.test',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'a-long-enough-password',
      );
      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Missions autour de vous'), findsOneWidget);
      expect(find.text('Maintenance réseau démo'), findsOneWidget);
      expect(find.text('230,00 €'), findsOneWidget);
      expect(gateway.loginCalls, 1);
      expect(gateway.nearbyCalls, 1);
    });
  });

  testWidgets(
    'technician registration sends the request and returns to login',
    (tester) async {
      await withSurface(tester, const Size(390, 844), () async {
        final gateway = FakeGateway();
        final controller = SessionController(
          api: gateway,
          store: MemorySessionStore(),
        );
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          SessionScope(
            controller: controller,
            child: MaterialApp(
              theme: AppTheme.light,
              initialRoute: SignupScreen.route,
              routes: {
                LoginScreen.route: (_) => const LoginScreen(),
                SignupScreen.route: (_) => const SignupScreen(),
              },
            ),
          ),
        );

        await tester.enterText(
          find.byType(TextFormField).at(0),
          'new.tech@example.test',
        );
        await tester.enterText(
          find.byType(TextFormField).at(1),
          'a-long-enough-password',
        );
        await tester.enterText(
          find.byType(TextFormField).at(2),
          'a-long-enough-password',
        );
        await tester.ensureVisible(find.byType(PrimaryButton));
        await tester.tap(find.byType(PrimaryButton));
        await tester.pumpAndSettle();

        expect(find.text('Demande enregistrée'), findsOneWidget);
        expect(gateway.registerCalls, 1);

        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Se connecter'),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Connexion'), findsOneWidget);
      });
    },
  );

  testWidgets('a pending technician completes and submits the dossier', (
    tester,
  ) async {
    await withSurface(tester, const Size(390, 844), () async {
      final gateway = FakeGateway(account: pendingTechnician());
      final controller = SessionController(
        api: gateway,
        store: MemorySessionStore(),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        SessionScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light,
            initialRoute: LoginScreen.route,
            routes: {
              LoginScreen.route: (_) => const LoginScreen(),
              MissionsScreen.route: (_) => const MissionsScreen(),
              TechnicianProfileScreen.route: (_) =>
                  const TechnicianProfileScreen(),
            },
          ),
        ),
      );

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'pending@example.test',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        'a-long-enough-password',
      );
      await tester.tap(find.text('Se connecter'));
      await tester.pumpAndSettle();

      expect(find.text('Mon profil technicien'), findsOneWidget);
      expect(find.text('Complétez votre dossier'), findsOneWidget);
      expect(gateway.dossierCalls, 1);

      await tester.drag(find.byType(ListView), const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Soumettre pour validation'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Soumettre pour validation'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Dossier en cours de vérification'), findsOneWidget);
      expect(gateway.saveProfileCalls, 1);
      expect(gateway.submitProfileCalls, 1);
      expect(gateway.meCalls, 2);
    });
  });

  testWidgets('a pending technician sees the approval status', (tester) async {
    await withSurface(tester, const Size(390, 844), () async {
      final gateway = FakeGateway(account: pendingTechnician());
      final controller = SessionController(
        api: gateway,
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

      expect(tester.takeException(), isNull);
      expect(find.text('Missions autour de vous'), findsOneWidget);
      expect(find.text('En attente de validation'), findsOneWidget);
      expect(find.text('Actualiser mon statut'), findsOneWidget);
      expect(gateway.nearbyCalls, 0);
    });
  });

  testWidgets('an expired session sends the technician back to login', (
    tester,
  ) async {
    await withSurface(tester, const Size(390, 844), () async {
      final gateway = FakeGateway()
        ..nearbyError = const ApiException(statusCode: 401, message: 'expired')
        ..nearbyFailuresRemaining = 1
        ..refreshError = const ApiException(
          statusCode: 401,
          message: 'expired',
        );
      final controller = SessionController(
        api: gateway,
        store: MemorySessionStore(testTokens()),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        SessionScope(
          controller: controller,
          child: MaterialApp(
            theme: AppTheme.light,
            initialRoute: MissionsScreen.route,
            routes: {
              LoginScreen.route: (_) => const LoginScreen(),
              MissionsScreen.route: (_) => const MissionsScreen(),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Connexion'), findsOneWidget);
      expect(controller.hasSession, isFalse);
    });
  });
}
