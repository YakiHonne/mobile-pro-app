import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/views/write_note/widgets/note_app_bar.dart';
import 'package:yaki_pro/views/write_note/widgets/note_toolbar.dart';

void main() {
  testWidgets('desktop note controls follow the reference layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(540, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: Column(
              children: [
                NoteAppBar(
                  scheduled: null,
                  isPosting: false,
                  onClose: () {},
                  onPreview: () {},
                  onPublish: () {},
                ),
                const Spacer(),
                NoteToolbar(
                  scheduled: null,
                  isPremium: false,
                  onMedia: () {},
                  onGif: () {},
                  onSchedule: () {},
                  onPremium: () {},
                  desktopEnergyMapper: const Icon(Icons.menu),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final close = find.byTooltip(t.energy_mapper_close);
    final preview = find.text(t.note_editor_preview);
    final publish = find.text(t.note_editor_publish);
    expect(tester.getTopLeft(close).dx, lessThan(20));
    expect(tester.getTopLeft(preview).dx, greaterThan(250));
    expect(
      tester.getTopLeft(publish).dx,
      greaterThan(tester.getTopLeft(preview).dx),
    );
    expect(find.text(t.note_desktop_paid_note), findsOneWidget);
    expect(find.byType(CupertinoSwitch), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
