import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/workspace/desktop_content_workspace.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';

void main() {
  for (final locale in AppLocale.values) {
    for (final scale in [1.5, 2.0]) {
      testWidgets('localized guide and shell: $locale at ${scale}x', (
        tester,
      ) async {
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
                          title: Text(context.t.desktopGuidePlanning),
                          content: Text(context.t.desktopGuideIntro),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(context.t.desktopCloseGuide),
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
        expect(find.text(strings.desktopGuideIntro), findsOneWidget);
        await tester.tap(find.text(strings.desktopCloseGuide));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.tap(find.byTooltip(strings.desktopOpenGuide));
        await tester.pumpAndSettle();
        expect(find.text(strings.desktopWritingGuide), findsOneWidget);
        await tester.ensureVisible(find.text(strings.desktopGuidePlanning));
        await tester.tap(find.text(strings.desktopGuidePlanning));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(strings.desktopGuideViewExample));
        await tester.tap(find.text(strings.desktopGuideViewExample));
        await tester.pumpAndSettle();
        expect(find.text(strings.desktopGuideOutline), findsOneWidget);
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

  testWidgets('writing guide follows the selected locale', (tester) async {
    await tester.runAsync(() => LocaleSettings.setLocale(AppLocale.fr));
    addTearDown(() => LocaleSettings.setLocaleRawSync('en'));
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
            screens: List.generate(4, (_) => const SizedBox()),
          ),
        ),
      ),
    );
    expect(find.text('Guide de rédaction'), findsOneWidget);
    expect(find.text('Planifier un article'), findsOneWidget);
  });

  testWidgets('guide remains navigable in a short window with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 240);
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
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: DesktopContentWorkspace(
            selected: selected,
            screens: List.generate(4, (_) => const SizedBox()),
          ),
        ),
      ),
    );
    await tester.drag(find.byType(ListView).first, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Open writing guide'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Planning an article'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View example outline'));
    await tester.pumpAndSettle();
    expect(find.text('Introduction · Details · Conclusion'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('desktop destinations retain state while guide navigates', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: DesktopContentWorkspace(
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
    await tester.tap(find.byIcon(Icons.analytics_outlined));
    await tester.pumpAndSettle();
    expect(find.text('analytics fixture'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.article_outlined));
    await tester.pumpAndSettle();
    expect(find.text('retained text'), findsOneWidget);
    await tester.tap(find.text('Planning an article'));
    await tester.pumpAndSettle();
    expect(find.text('retained text'), findsOneWidget);
    expect(
      find.text('Choose a reader, a main point, and supporting details.'),
      findsOneWidget,
    );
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
    await tester.tap(find.byIcon(Icons.analytics_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.article_outlined));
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
