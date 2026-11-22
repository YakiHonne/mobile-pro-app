import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/desktop/workspace/desktop_workspace_shell.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';

void main() {
  testWidgets('side pane starts empty and returns to empty after back', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = DesktopPaneController();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: DesktopPaneNavigation(
            controller: controller,
            child: DesktopWorkspaceShell(
              paneController: controller,
              mainBuilder: (_) => const Text('main fixture'),
              companionBuilder: (_) => const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('main fixture'), findsOneWidget);
    expect(find.text('side fixture'), findsNothing);
    controller.push(
      MaterialPageRoute<void>(
        builder: (context) =>
            Scaffold(appBar: AppBar(title: const Text('side fixture'))),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('main fixture'), findsOneWidget);
    expect(find.text('side fixture'), findsOneWidget);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('side fixture'), findsNothing);
    expect(find.text('main fixture'), findsOneWidget);
  });
}
