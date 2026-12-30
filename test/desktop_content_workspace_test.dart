import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/workspace/desktop_content_workspace.dart';
import 'package:yaki_pro/desktop/workspace/desktop_workspace_shell.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';

void main() {
  for (final locale in AppLocale.values) {
    for (final scale in [1.5, 2.0]) {
      testWidgets('localized shell: $locale at ${scale}x', (tester) async {
        await tester.runAsync(() => LocaleSettings.setLocale(locale));
        addTearDown(() => LocaleSettings.setLocaleRawSync('en'));
        tester.view.physicalSize = const Size(700, 500);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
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
                screens: [
                  const SizedBox(),
                  Builder(
                    builder: (context) => TextButton(
                      onPressed: () => showDialog<void>(
                        context: context,
                        builder: (context) => AlertDialog(
                          scrollable: true,
                          title: Text(context.t.plans_delete_title),
                          content: Text(context.t.plans_delete_desc),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(context.t.plans_delete_confirm),
                            ),
                          ],
                        ),
                      ),
                      child: const Text('Dialog fixture'),
                    ),
                  ),
                  const SizedBox(),
                  const SizedBox(),
                ],
              ),
            ),
          ),
        );
        final strings = LocaleSettings.instance.currentTranslations;
        await tester.tap(find.text('Dialog fixture'));
        await tester.pumpAndSettle();
        expect(find.text(strings.plans_delete_desc), findsOneWidget);
        await tester.tap(find.text(strings.plans_delete_confirm));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        for (final (index, label) in [
          strings.nav_analytics,
          strings.nav_content,
          strings.nav_media,
          strings.nav_plans,
        ].indexed) {
          await tester.ensureVisible(find.byTooltip(label));
          await tester.tap(find.byTooltip(label));
          await tester.pumpAndSettle();
          expect(selected.value, index);
        }
        expect(tester.takeException(), isNull);
        tester.view.physicalSize = const Size(1200, 800);
        await tester.pumpAndSettle();
        expect(
          find.bySemanticsLabel(strings.desktopResizePanes),
          findsOneWidget,
        );
        tester.view.physicalSize = const Size(360, 240);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(strings.desktopOpenMenu));
        await tester.pumpAndSettle();
        expect(find.byTooltip(strings.desktopCloseMenu), findsOneWidget);
        await tester.tap(find.byTooltip(strings.desktopCloseMenu));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('destinations and the side pane keep their state', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final controller = DesktopPaneController();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: DesktopContentWorkspace(
            paneController: controller,
            selected: ValueNotifier<int>(1),
            screens: [
              const Text('analytics fixture'),
              const TextField(
                decoration: InputDecoration(labelText: 'content fixture'),
              ),
              const Text('media fixture'),
              const Text('plans fixture'),
            ],
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), 'retained text');
    await tester.tap(find.byTooltip(t.nav_analytics));
    await tester.pumpAndSettle();
    expect(find.text('analytics fixture'), findsOneWidget);
    await tester.tap(find.byTooltip(t.nav_content));
    await tester.pumpAndSettle();
    expect(find.text('retained text'), findsOneWidget);
    controller.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('side fixture')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('retained text'), findsOneWidget);
    await tester.tap(find.byTooltip(t.nav_media));
    await tester.pumpAndSettle();
    expect(find.text('media fixture'), findsOneWidget);
    expect(find.text('side fixture'), findsOneWidget);
  });
  testWidgets('switching destinations preserves content scroll position', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final selected = ValueNotifier<int>(1);
    addTearDown(selected.dispose);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: DesktopContentWorkspace(
            selected: selected,
            screens: [
              const Text('analytics fixture'),
              ListView.builder(
                itemExtent: 50,
                itemCount: 100,
                itemBuilder: (_, index) => Text('content row $index'),
              ),
              const Text('media fixture'),
              const Text('plans fixture'),
            ],
          ),
        ),
      ),
    );
    final contentList = find.byWidgetPredicate(
      (widget) => widget is ListView && widget.itemExtent == 50,
    );
    await tester.drag(contentList, const Offset(0, -900));
    await tester.pumpAndSettle();
    final offset = tester
        .state<ScrollableState>(
          find
              .descendant(of: contentList, matching: find.byType(Scrollable))
              .first,
        )
        .position
        .pixels;
    expect(offset, greaterThan(0));
    await tester.tap(find.byTooltip(t.nav_analytics));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(t.nav_content));
    await tester.pumpAndSettle();
    final restored = tester
        .state<ScrollableState>(
          find
              .descendant(of: contentList, matching: find.byType(Scrollable))
              .first,
        )
        .position
        .pixels;
    expect(restored, offset);
  });
}
