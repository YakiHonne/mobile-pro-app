import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/views/plans/widgets/plans_primitives.dart';

void main() {
  for (final locale in AppLocale.values) {
    testWidgets('fits a small phone with large text in ${locale.name}', (
      tester,
    ) async {
      await tester.runAsync(() => LocaleSettings.setLocale(locale));
      addTearDown(() => LocaleSettings.setLocaleRawSync('en'));
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var retries = 0;
      final strings = LocaleSettings.instance.currentTranslations;
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: PlansGroupCard(
                  children: [
                    PlansNotLoadedRow(
                      label: strings.plans_lightning,
                      message: strings.plans_lightning_not_loaded,
                      onRetry: () => retries++,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text(strings.checkout_retry));
      expect(retries, 1);
    });
  }
}
