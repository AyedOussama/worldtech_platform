import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:worldtech/main.dart';
import 'package:worldtech/screens/splash_screen.dart';
import 'package:worldtech/theme/app_theme.dart';
import 'package:worldtech/widgets/app_logo.dart';

void main() {
  testWidgets('Splash screen shows the WorldTech brand', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const WorldTechApp());

    expect(
      find.byWidgetPredicate(
        (widget) => widget is Image && widget.semanticLabel == 'WorldTech',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Interventions informatiques'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Splash logo fits a small phone', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 568);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const SplashScreen(autoNavigate: false),
      ),
    );
    await tester.pump();

    expect(find.byType(AppLogo), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
