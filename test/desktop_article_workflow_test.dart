import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/views/write_article/article_editor_screen.dart';
import 'package:yaki_pro/views/write_article/article_publish_sheet.dart';
import 'package:yaki_pro/views/widgets/common_thumbnail.dart';
import 'package:yaki_pro/views/write_article/widgets/article_preview_sheet.dart';
import 'desktop_article_editor_integration_test.dart'
    show
        FixtureDraftRepository,
        FixtureSigner,
        OfflineMetadataCubit,
        enterArticleTitle;

void main() {
  setUp(() => metadataCubit = OfflineMetadataCubit());
  testWidgets('article editing and preview survive pane resizing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    themeCubit = ThemeCubit();
    addTearDown(themeCubit.close);
    currentSigner = FixtureSigner();
    nostrRepository = FixtureDraftRepository();
    addTearDown(() => currentSigner = null);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const Scaffold(body: ArticleEditorScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final controller = tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller;
    controller.replaceText(
      0,
      0,
      'Synthetic body',
      const TextSelection(baseOffset: 0, extentOffset: 9),
    );
    await tester.pump();
    await enterArticleTitle(tester, 'Synthetic pane title');
    controller.updateSelection(
      const TextSelection(baseOffset: 0, extentOffset: 9),
      ChangeSource.local,
    );
    for (final size in [
      const Size(360, 240),
      const Size(1200, 800),
      const Size(700, 500),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(controller.document.toPlainText(), contains('Synthetic body'));
      expect(
        controller.selection,
        const TextSelection(baseOffset: 0, extentOffset: 9),
      );
    }
    await tester.tap(find.byType(QuillEditor));
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'Edited body\n',
        selection: TextSelection.collapsed(offset: 11),
      ),
    );
    await tester.pump();
    expect(controller.document.toPlainText(), contains('Edited body'));
    await tester.tap(find.byTooltip(t.note_editor_preview));
    await tester.pumpAndSettle();
    expect(find.byType(ArticlePreviewSheet), findsOneWidget);
    expect(find.text('Synthetic pane title'), findsWidgets);
    tester.view.physicalSize = const Size(360, 240);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ArticlePreviewSheet), findsNothing);
    expect(controller.document.toPlainText(), contains('Edited body'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });
  testWidgets('synthetic image cancellation and insertion preserve the draft', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentSigner = FixtureSigner();
    nostrRepository = FixtureDraftRepository();
    addTearDown(() => currentSigner = null);
    var calls = 0;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: Sizer(
            builder: (context, orientation, screenType) => Scaffold(
              body: ArticleEditorScreen(
                pickAndUploadImage: () async {
                  calls++;
                  return calls == 1
                      ? null
                      : {
                          'url': 'https://example.invalid/fixture.png',
                          'm': 'image/png',
                        };
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final editor = tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller;
    editor.replaceText(
      0,
      0,
      'Before',
      const TextSelection.collapsed(offset: 6),
    );
    await tester.pump();
    final imageButton = find.byTooltip(t.article_editor_image);
    await tester.ensureVisible(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(QuillSimpleToolbar));
    await tester.pumpAndSettle();
    await tester.ensureVisible(imageButton);
    await tester.pumpAndSettle();
    await tester.tap(imageButton);
    await tester.pump();
    expect(editor.document.toPlainText(), 'Before\n');
    await tester.tap(imageButton);
    await tester.pump();
    expect(calls, 2);
    expect(nostrRepository.userDrafts!.articleDraft, contains('fixture.png'));
    tester.view.physicalSize = const Size(360, 500);
    await tester.pumpAndSettle();
    final thumbnail = tester.widget<CommonThumbnail>(
      find.byType(CommonThumbnail).first,
    );
    expect(thumbnail.height, lessThan(200));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: Sizer(
            builder: (_, _, _) => const Scaffold(body: ArticleEditorScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final reopened = tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller;
    expect(
      reopened.document.toDelta().toJson().toString(),
      contains('fixture.png'),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });
  testWidgets(
    'publish preparation can be edited and canceled in a short pane',
    (tester) async {
      tester.view.physicalSize = const Size(360, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      currentSigner = FixtureSigner();
      nostrRepository = FixtureDraftRepository();
      addTearDown(() => currentSigner = null);
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            localizationsDelegates: const [FlutterQuillLocalizations.delegate],
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const Scaffold(body: ArticleEditorScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final editor = tester
          .widget<QuillEditor>(find.byType(QuillEditor))
          .controller;
      editor.replaceText(
        0,
        0,
        'Synthetic body',
        const TextSelection.collapsed(offset: 14),
      );
      await tester.pumpAndSettle();
      final next = find.text(t.article_editor_next);
      await tester.ensureVisible(next);
      await tester.pumpAndSettle();
      await tester.tap(next);
      await tester.pumpAndSettle();
      expect(find.byType(ArticlePublishSheet), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Synthetic title');
      expect(tester.takeException(), isNull);
      final summary = find.widgetWithText(
        TextField,
        t.publish_modal_summary_placeholder,
      );
      await tester.ensureVisible(summary);
      await tester.enterText(summary, 'Synthetic summary');
      await tester.pump();
      expect(
        nostrRepository.userDrafts!.articleDraft,
        allOf(contains('Synthetic title'), contains('Synthetic summary')),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(ArticlePublishSheet), findsNothing);
      expect(editor.document.toPlainText(), contains('Synthetic body'));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
  testWidgets('late article attachment is ignored after identity changes', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentSigner = FixtureSigner();
    nostrRepository = FixtureDraftRepository();
    addTearDown(() => currentSigner = null);
    final pending = Completer<Map<String, String>?>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: Scaffold(
            body: ArticleEditorScreen(pickAndUploadImage: () => pending.future),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final controller = tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller;
    controller.replaceText(
      0,
      0,
      'Original',
      const TextSelection.collapsed(offset: 8),
    );
    await tester.pump();
    await tester.ensureVisible(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byType(QuillSimpleToolbar));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip(t.article_editor_image));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(t.article_editor_image));
    await tester.pump();
    currentSigner = FixtureSigner('other-account');
    pending.complete({'url': 'https://example.invalid/stale.png'});
    await tester.pumpAndSettle();
    expect(
      controller.document.toDelta().toJson().toString(),
      isNot(contains('stale.png')),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
