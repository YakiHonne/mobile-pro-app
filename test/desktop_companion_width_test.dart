import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/desktop/workspace/desktop_workspace_shell.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';

void main() {
  testWidgets('companion remains narrower when restored and resized', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'desktop_workspace_companion_fraction': .9,
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1400, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = DesktopPaneController();
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            paneController: controller,
            mainBuilder: (_) =>
                const SizedBox.expand(key: ValueKey('main-pane')),
            companionBuilder: (_) =>
                const SizedBox.expand(key: ValueKey('right-pane')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    void check() {
      final main = tester
          .getSize(find.byKey(const ValueKey('main-pane')))
          .width;
      final right = tester
          .getSize(find.byKey(const ValueKey('right-pane')))
          .width;
      expect(right, lessThan(main));
      expect(right, lessThanOrEqualTo(600));
    }

    check();
    await tester.drag(
      find.byKey(const ValueKey('workspace-divider')),
      const Offset(-1000, 0),
    );
    await tester.pumpAndSettle();
    check();
    tester.view.physicalSize = const Size(913, 800);
    await tester.pumpAndSettle();
    check();
    tester.view.physicalSize = const Size(2400, 800);
    await tester.pumpAndSettle();
    check();
  });
}
