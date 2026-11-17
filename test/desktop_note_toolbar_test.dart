import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/views/write_note/widgets/note_toolbar.dart';

void main() {
  testWidgets('note toolbar remains usable in a narrow desktop pane', (
    tester,
  ) async {
    var media = 0;
    var schedule = 0;
    var premium = 0;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: MediaQuery(
                  data: const MediaQueryData(
                    textScaler: TextScaler.linear(1.5),
                  ),
                  child: NoteToolbar(
                    scheduled: null,
                    isPremium: false,
                    onMedia: () => media++,
                    onGif: () {},
                    onSchedule: () => schedule++,
                    onPremium: () => premium++,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip(t.note_editor_media));
    await tester.tap(find.byTooltip(t.note_editor_schedule));
    await tester.ensureVisible(find.text(t.note_editor_premium_content));
    await tester.tap(find.text(t.note_editor_premium_content));
    expect((media, schedule, premium), (1, 1, 1));
    expect(tester.takeException(), isNull);
  });
}
