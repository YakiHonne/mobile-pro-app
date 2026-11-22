import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/views/write_article/widgets/article_editor_sheets.dart';

void main() {
  testWidgets(
    'equation and table retain edits until save or dismissal in a short inset pane',
    (tester) async {
      tester.view.physicalSize = const Size(360, 300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? result = 'untouched';
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                viewInsets: const EdgeInsets.only(bottom: 100),
                textScaler: const TextScaler.linear(1.5),
              ),
              child: child!,
            ),
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    TextButton(
                      onPressed: () async {
                        result = await showMathEquationSheet(context);
                      },
                      child: const Text('open math'),
                    ),
                    TextButton(
                      onPressed: () async {
                        result = await showTableSheet(
                          context,
                          initial: '| a | b |\n|---|---|\n| c | d |',
                        );
                      },
                      child: const Text('open table'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open math'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, t.article_editor_math_add),
            )
            .onPressed,
        isNull,
      );
      final field = find.byType(TextField).last;
      expect(tester.testTextInput.isVisible, isTrue);
      final longEquation = List.filled(80, 'x').join('+');
      await tester.enterText(field, longEquation);
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(result, isNull);
      await tester.tap(find.text('open math'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, 'x+1');
      await tester.pump();
      await tester.ensureVisible(
        find.widgetWithText(TextButton, t.article_editor_math_add),
      );
      await tester.tap(
        find.widgetWithText(TextButton, t.article_editor_math_add),
      );
      await tester.pumpAndSettle();
      expect(result, 'x+1');
      await tester.tap(find.text('open table'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'synthetic edit');
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(result, isNull);
      await tester.tap(find.text('open table'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'saved edit');
      await tester.ensureVisible(
        find.widgetWithText(TextButton, t.article_editor_table_save),
      );
      await tester.tap(
        find.widgetWithText(TextButton, t.article_editor_table_save),
      );
      await tester.pumpAndSettle();
      expect(result, contains('saved edit'));
    },
  );
}
