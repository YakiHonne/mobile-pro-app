import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/utils/theme/no_hover_theme.dart';
import 'package:yaki_pro/views/ask_ai/widgets/diff_sheet.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    double width = 350,
    double scale = 1,
    bool isDesktop = false,
  }) => tester.pumpWidget(
    TranslationProvider(
      child: MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: DiffSheetHeader(
                  title: '3 CHANGES',
                  theme: ThemeData(),
                  onAcceptAll: () {},
                  onRejectAll: () {},
                  isDesktop: isDesktop,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  double right(WidgetTester tester, String text) =>
      tester.getRect(find.widgetWithText(InkWell, text)).right;

  for (final (width, scale) in [(350.0, 1.0), (280.0, 2.0), (560.0, 1.0)]) {
    testWidgets('phone buttons end at the right edge at $width, ${scale}x', (
      tester,
    ) async {
      await pump(tester, width: width, scale: scale);
      expect(tester.takeException(), isNull);
      expect(right(tester, t.diff_viewer_reject_all), closeTo(width, 0.5));
      expect(tester.getTopLeft(find.text('✦ ')).dx, 0);
    });
  }

  testWidgets('desktop keeps its left-aligned wrap', (tester) async {
    await pump(tester, width: 900, isDesktop: true);
    expect(right(tester, t.diff_viewer_reject_all), lessThan(850));
  });

  test('phones keep the press tint, desktop does not', () {
    const pressed = {WidgetState.pressed};
    final red = WidgetStatePropertyAll<Color?>(Colors.red);
    expect(
      noHoverOverlay(
        Colors.blue,
        original: red,
        isDesktop: false,
      ).resolve(pressed),
      Colors.red,
    );
    // Null leaves the button's own default tint.
    expect(
      noHoverOverlay(Colors.blue, isDesktop: false).resolve(pressed),
      isNull,
    );
    expect(
      noHoverOverlay(
        Colors.blue,
        original: red,
        isDesktop: true,
      ).resolve(pressed),
      Colors.transparent,
    );
  });
}
