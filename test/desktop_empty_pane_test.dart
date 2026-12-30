import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/desktop/workspace/desktop_content_workspace.dart';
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

  for (final locale in AppLocale.values) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('empty side pane fits a very short window: '
          '${locale.name} at ${scale}x', (tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(locale));
        addTearDown(() => LocaleSettings.setLocaleRawSync('en'));
        SharedPreferences.setMockInitialValues({});
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.view.physicalSize = const Size(360, 240);
        final selected = ValueNotifier<int>(1);
        addTearDown(selected.dispose);
        await tester.pumpWidget(
          TranslationProvider(
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: DesktopContentWorkspace(
                selected: selected,
                screens: List.generate(4, (_) => const SizedBox()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(1200, 240);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
