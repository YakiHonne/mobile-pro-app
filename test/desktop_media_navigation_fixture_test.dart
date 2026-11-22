import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/views/widgets/desktop_media_unavailable.dart';

void main() {
  testWidgets('deferred media stays navigable at representative sizes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final size in [
      const Size(360, 640),
      const Size(768, 1024),
      const Size(1200, 800),
    ]) {
      for (final scale in [1.0, 2.0]) {
        tester.view.physicalSize = size;
        await tester.pumpWidget(
          TranslationProvider(
            child: MaterialApp(
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Builder(
                builder: (context) => Scaffold(
                  body: TextButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            const Scaffold(body: DesktopMediaUnavailable()),
                      ),
                    ),
                    child: const Text('Open synthetic media'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open synthetic media'));
        await tester.pumpAndSettle();
        expect(find.text(t.desktop_media_files_unavailable), findsOneWidget);
        await tester.tap(find.text(t.ok));
        await tester.pumpAndSettle();
        expect(find.text('Open synthetic media'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });
}
