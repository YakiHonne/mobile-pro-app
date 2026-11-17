import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/views/write_note/widgets/note_app_bar.dart';
import 'package:yaki_pro/views/widgets/desktop_editor_viewport.dart';
import 'package:yaki_pro/views/write_note/widgets/energy_mapper_banner.dart';
import 'package:yaki_pro/views/write_note/widgets/scheduled_chip.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/views/write_note/widgets/note_toolbar.dart';

void main() {
  for (final locale in AppLocale.values) {
    for (final scale in [1.5, 2.0]) {
      testWidgets('note controls resize at $locale and ${scale}x', (
        tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(locale));
        addTearDown(() => LocaleSettings.setLocaleRawSync('en'));
        subscriptionCubit = SubscriptionCubit();
        addTearDown(subscriptionCubit.close);
        var width = 360.0;
        late StateSetter resize;
        await tester.pumpWidget(
          TranslationProvider(
            child: MaterialApp(
              home: Scaffold(
                body: Center(
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      resize = setState;
                      return SizedBox(
                        width: width,
                        height: 240,
                        child: MediaQuery(
                          data: MediaQuery.of(
                            context,
                          ).copyWith(textScaler: TextScaler.linear(scale)),
                          child: DesktopEditorViewport(
                            builder: (editorHeight) => Column(
                              children: [
                                NoteAppBar(
                                  scheduled: null,
                                  isPosting: false,
                                  onClose: () {},
                                  onPreview: () {},
                                  onPublish: () {},
                                ),
                                NoteScheduledChip(
                                  scheduled: DateTime(2027),
                                  onEdit: () {},
                                  onClear: () {},
                                ),
                                SizedBox(height: editorHeight),
                                NoteEnergyMapperBanner(onTap: () {}),
                                NoteToolbar(
                                  scheduled: null,
                                  isPremium: false,
                                  onMedia: () {},
                                  onGif: () {},
                                  onSchedule: () {},
                                  onPremium: () {},
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text(t.note_editor_preview), findsOneWidget);
        expect(find.text(t.note_editor_publish), findsOneWidget);
        expect(find.byTooltip(t.note_editor_schedule), findsOneWidget);
        resize(() => width = 700);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        resize(() => width = 320);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(find.byTooltip(t.note_editor_schedule));
        await tester.tap(find.byTooltip(t.note_editor_schedule));
        await tester.ensureVisible(find.text(t.note_editor_premium_content));
        await tester.tap(find.text(t.note_editor_premium_content));
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('desktop note actions respond to keyboard activation', (
    tester,
  ) async {
    var close = 0, preview = 0, publish = 0, media = 0, premium = 0;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                NoteAppBar(
                  scheduled: null,
                  isPosting: false,
                  onClose: () => close++,
                  onPreview: () => preview++,
                  onPublish: () => publish++,
                ),
                NoteToolbar(
                  scheduled: null,
                  isPremium: false,
                  onMedia: () => media++,
                  onGif: () {},
                  onSchedule: () {},
                  onPremium: () => premium++,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Traverse the actual focus order and activate each target when focused.
    for (
      var i = 0;
      i < 15 &&
          (close == 0 ||
              preview == 0 ||
              publish == 0 ||
              media == 0 ||
              premium == 0);
      i++
    ) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
    }
    expect((close, preview, publish, media, premium), (1, 1, 1, 1, 1));
    expect(tester.takeException(), isNull);
  });
}
