import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/workspace/desktop_workspace_shell.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/views/content/widgets/content_helpers.dart';
import 'package:yaki_pro/views/widgets/response_snackbar.dart';

void main() {
  for (final locale in AppLocale.values) {
    for (final scale in [1.5, 2.0]) {
      testWidgets('Content and editor deletion dialogs $locale at ${scale}x', (
        tester,
      ) async {
        await tester.runAsync(() => LocaleSettings.setLocale(locale));
        addTearDown(() => LocaleSettings.setLocaleRawSync('en'));
        tester.view.physicalSize = const Size(360, 240);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var deleted = false;
        await tester.pumpWidget(
          TranslationProvider(
            child: MaterialApp(
              localizationsDelegates: GlobalMaterialLocalizations.delegates,
              supportedLocales: const [
                Locale('en'),
                Locale('es'),
                Locale('fr'),
                Locale('ja'),
                Locale('zh'),
              ],
              locale: Locale(locale.languageCode),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: DesktopWorkspaceShell(
                mainBuilder: (context) => Scaffold(
                  body: Column(
                    children: [
                      TextButton(
                        onPressed: () => confirmContentDelete(
                          context: context,
                          title: context.t.content_delete_draft_title,
                          desc: context.t.content_delete_draft_desc,
                          onDelete: () async {
                            deleted = true;
                          },
                        ),
                        child: const Text('Content dialog'),
                      ),
                      TextButton(
                        onPressed: () => showCupertinoCustomDialogue(
                          context: context,
                          title: context.t.content_delete_draft_title,
                          description: context.t.content_delete_draft_desc,
                          buttonText: context.t.content_delete_draft,
                          buttonTextColor: Colors.red,
                          onClicked: () {
                            deleted = true;
                            Navigator.of(context, rootNavigator: true).pop();
                          },
                        ),
                        child: const Text('Editor dialog'),
                      ),
                    ],
                  ),
                ),
                companionBuilder: (_) => const SizedBox(),
              ),
            ),
          ),
        );
        final strings = LocaleSettings.instance.currentTranslations;
        for (final name in ['Content dialog', 'Editor dialog']) {
          await tester.tap(find.text(name));
          await tester.pumpAndSettle();
          expect(find.text(strings.content_delete_draft_desc), findsOneWidget);
          expect(tester.takeException(), isNull);
          final cancel = find.text(strings.cancel, findRichText: true);
          await tester.ensureVisible(cancel);
          await tester.pumpAndSettle();
          expect(cancel.hitTestable(), findsOneWidget);
          await tester.tap(cancel);
          await tester.pumpAndSettle();
          expect(deleted, isFalse);
          expect(find.text(strings.content_delete_draft_desc), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.tap(find.text(name));
          await tester.pumpAndSettle();
          final action = find.text(
            name == 'Content dialog'
                ? strings.delete
                : strings.content_delete_draft,
            findRichText: true,
          );
          await Scrollable.ensureVisible(
            tester.element(action),
            alignment: 0.5,
          );
          await tester.pumpAndSettle();
          expect(action.hitTestable(), findsOneWidget);
          await tester.tap(action);
          await tester.pumpAndSettle();
          expect(deleted, isTrue);
          expect(find.text(strings.content_delete_draft_desc), findsNothing);
          expect(find.text(name), findsOneWidget);
          deleted = false;
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
