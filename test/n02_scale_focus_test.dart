import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/workspace/desktop_workspace_shell.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';

void main() {
  testWidgets('simulated display scale preserves overlay focus and Escape', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(700, 800);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => Scaffold(body: TextField(focusNode: focus)),
            companionBuilder: (_) => const Text('synthetic guide'),
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.tap(find.byTooltip('Open writing guide'));
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isFalse);
    tester.view.devicePixelRatio = 2;
    tester.view.physicalSize = const Size(1400, 1600);
    await tester.pumpAndSettle();
    expect(find.text('synthetic guide'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);
  });
}
