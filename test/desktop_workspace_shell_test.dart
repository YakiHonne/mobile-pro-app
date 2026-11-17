import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/desktop/workspace/desktop_workspace_shell.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/utils/theme/theme.dart';

Widget pane(String name) => Builder(
  builder: (context) => Scaffold(
    body: Column(
      children: [
        Text('$name base'),
        TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    Text('$name detail'),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text('Back $name'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          child: Text('Open $name'),
        ),
      ],
    ),
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('divider focus contrasts with each product theme', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final base in [
      AppPreferredThemes.dark(),
      AppPreferredThemes.black(),
      AppPreferredThemes.light(),
      AppPreferredThemes.cream(),
    ]) {
      final theme = AppPreferredThemes.toFluid(base);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: theme,
          home: TranslationProvider(
            child: DesktopWorkspaceShell(
              mainBuilder: (_) => pane('main'),
              companionBuilder: (_) => pane('guide'),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('workspace-divider')));
      await tester.pumpAndSettle();
      final box = tester.widget<ColoredBox>(
        find.byKey(const ValueKey('divider-color')),
      );
      final a = box.color.computeLuminance();
      final b = theme.scaffoldBackgroundColor.computeLuminance();
      final ratio = (a > b ? a + .05 : b + .05) / (a > b ? b + .05 : a + .05);
      expect(ratio, greaterThanOrEqualTo(3));
    }
  });
  testWidgets('main and companion navigation retain independent stacks', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => pane('main'),
            companionBuilder: (_) => pane('guide'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open main'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open guide'));
    await tester.pumpAndSettle();
    expect(find.text('main detail'), findsOneWidget);
    expect(find.text('guide detail'), findsOneWidget);
    await tester.tap(find.text('Back guide'));
    await tester.pumpAndSettle();
    expect(find.text('guide base'), findsOneWidget);
    expect(find.text('main detail'), findsOneWidget);
  });

  testWidgets(
    'narrow overlay retains guide navigation when closed and reopened',
    (tester) async {
      tester.view.physicalSize = const Size(700, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: TranslationProvider(
            child: DesktopWorkspaceShell(
              mainBuilder: (_) => pane('main'),
              companionBuilder: (_) => pane('guide'),
            ),
          ),
        ),
      );
      expect(find.text('guide base'), findsNothing);
      await tester.tap(find.byTooltip('Open writing guide'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open guide'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Close writing guide'));
      await tester.pumpAndSettle();
      expect(find.text('main base'), findsOneWidget);
      await tester.tap(find.byTooltip('Open writing guide'));
      await tester.pumpAndSettle();
      expect(find.text('guide detail'), findsOneWidget);
    },
  );
  testWidgets('each pane sees its own width for responsive layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget width(String name) => Builder(
      builder: (context) =>
          Text('$name:${MediaQuery.sizeOf(context).width.toInt()}'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => width('main'),
            companionBuilder: (_) => width('guide'),
          ),
        ),
      ),
    );
    expect(find.text('main:760'), findsOneWidget);
    expect(find.text('guide:360'), findsOneWidget);
  });
  testWidgets('divider resizes, clamps, resets and restores preference', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget app() => MaterialApp(
      home: TranslationProvider(
        child: DesktopWorkspaceShell(
          mainBuilder: (_) => const Text('main'),
          companionBuilder: (_) => Builder(
            builder: (context) =>
                Text('width:${MediaQuery.sizeOf(context).width.toInt()}'),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('workspace-divider')));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(find.text('width:376'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('width:376'), findsOneWidget);
    await tester.drag(
      find.byKey(const ValueKey('workspace-divider')),
      const Offset(-500, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('width:520'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(find.text('width:360'), findsOneWidget);
  });
  testWidgets('Escape dismisses guide dialog before closing overlay', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => pane('main'),
            companionBuilder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  useRootNavigator: false,
                  builder: (_) =>
                      const AlertDialog(title: Text('Guide dialog')),
                ),
                child: const Text('Open dialog'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Open writing guide'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open dialog'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Guide dialog'), findsNothing);
    expect(find.text('Open dialog'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('main base'), findsOneWidget);
  });

  testWidgets('compact workspace exposes its destinations in a drawer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => pane('main'),
            companionBuilder: (_) => pane('guide'),
            railBuilder: (_) => const Text('Destination'),
          ),
        ),
      ),
    );
    expect(find.text('Destination'), findsNothing);
    await tester.tap(find.byTooltip('Open workspace menu'));
    await tester.pumpAndSettle();
    expect(find.text('Destination'), findsOneWidget);
    await tester.tap(find.byTooltip('Close workspace menu'));
    await tester.pumpAndSettle();
    expect(find.text('main base'), findsOneWidget);
  });

  testWidgets('requested width returns after window shrinks and grows', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'desktop_workspace_companion_width': 500.0,
    });
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => const Text('main'),
            companionBuilder: (context) =>
                Text('width:${MediaQuery.sizeOf(context).width.toInt()}'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('width:500'), findsOneWidget);
    tester.view.physicalSize = const Size(900, 800);
    await tester.pumpAndSettle();
    expect(find.text('width:420'), findsOneWidget);
    tester.view.physicalSize = const Size(1200, 800);
    await tester.pumpAndSettle();
    expect(find.text('width:500'), findsOneWidget);
  });
  testWidgets('Back pops only the active pane through nested details', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget nested(int level) => Builder(
      builder: (context) => Scaffold(
        body: Column(
          children: [
            Text('guide level $level'),
            TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => nested(level + 1)),
              ),
              child: const Text('Next level'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => pane('main'),
            companionBuilder: (_) => nested(0),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open main'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next level'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next level'));
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
    await tester.pumpAndSettle();
    expect(find.text('guide level 1'), findsOneWidget);
    expect(find.text('main detail'), findsOneWidget);
  });
  testWidgets('non-dismissible pane dialog blocks Back and preserves overlay', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => pane('main'),
            companionBuilder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  useRootNavigator: false,
                  barrierDismissible: false,
                  builder: (dialogContext) => AlertDialog(
                    title: const Text('Blocking dialog'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const Text('Done'),
                      ),
                    ],
                  ),
                ),
                child: const Text('Open blocking dialog'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Open writing guide'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open blocking dialog'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Blocking dialog'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Open blocking dialog'), findsOneWidget);
  });

  testWidgets('closing guide restores the prior focused control', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => Scaffold(body: TextField(focusNode: node)),
            companionBuilder: (_) => pane('guide'),
          ),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
    expect(node.hasFocus, isTrue);
    await tester.tap(find.byTooltip('Open writing guide'));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(node.hasFocus, isTrue);
  });

  testWidgets('root dialog closes without closing the guide overlay', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => pane('main'),
            companionBuilder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => const AlertDialog(title: Text('Root dialog')),
                ),
                child: const Text('Open root dialog'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Open writing guide'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open root dialog'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Root dialog'), findsNothing);
    expect(find.text('Open root dialog'), findsOneWidget);
  });
  testWidgets('platform Back closes the overlay before its route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => pane('main'),
            companionBuilder: (_) => pane('guide'),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('Open writing guide'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open guide'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('main base'), findsOneWidget);
    await tester.tap(find.byTooltip('Open writing guide'));
    await tester.pumpAndSettle();
    expect(find.text('guide detail'), findsOneWidget);
  });
  testWidgets('divider exposes a value and semantics resize actions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => const Text('main'),
            companionBuilder: (_) => const Text('guide'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final finder = find.bySemanticsLabel('Resize panes');
    expect(finder, findsOneWidget);
    expect(find.bySemanticsLabel('main'), findsOneWidget);
    expect(find.bySemanticsLabel('guide'), findsOneWidget);
    var node = tester.getSemantics(finder);
    expect(node.value, '360 pixels');
    expect(node.getSemanticsData().hasAction(SemanticsAction.increase), isTrue);
    expect(node.getSemanticsData().hasAction(SemanticsAction.decrease), isTrue);
    tester.binding.renderViews.first.owner!.semanticsOwner!.performAction(
      node.id,
      SemanticsAction.increase,
    );
    await tester.pumpAndSettle();
    node = tester.getSemantics(finder);
    expect(node.value, '376 pixels');
    handle.dispose();
  });

  testWidgets('invalid stored width falls back to the default', (tester) async {
    SharedPreferences.setMockInitialValues({
      'desktop_workspace_companion_width': 'invalid',
    });
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (_) => const Text('main'),
            companionBuilder: (context) =>
                Text('width:${MediaQuery.sizeOf(context).width.toInt()}'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('width:360'), findsOneWidget);
  });
  testWidgets('Back dismisses a pane sheet before its underlying route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: TranslationProvider(
          child: DesktopWorkspaceShell(
            mainBuilder: (context) => Scaffold(
              body: Column(
                children: [
                  TextField(focusNode: node),
                  TextButton(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      builder: (_) => const SizedBox(
                        height: 100,
                        child: Text('Pane sheet'),
                      ),
                    ),
                    child: const Text('Open pane sheet'),
                  ),
                ],
              ),
            ),
            companionBuilder: (_) => pane('guide'),
          ),
        ),
      ),
    );
    node.requestFocus();
    await tester.pump();
    await tester.tap(find.text('Open pane sheet'));
    await tester.pumpAndSettle();
    expect(find.text('Pane sheet'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Pane sheet'), findsNothing);
    expect(find.text('Open pane sheet'), findsOneWidget);
    expect(node.hasFocus, isTrue);
  });
  testWidgets('platform Back pops pane before an underlying root route', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TranslationProvider(
                    child: DesktopWorkspaceShell(
                      mainBuilder: (_) => pane('main'),
                      companionBuilder: (_) => pane('guide'),
                    ),
                  ),
                ),
              ),
              child: const Text('Open workspace'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open workspace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open main'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('main base'), findsOneWidget);
    expect(find.text('Open workspace'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Open workspace'), findsOneWidget);
  });
}
