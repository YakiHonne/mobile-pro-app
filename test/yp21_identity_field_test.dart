import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/models/identity_models.dart';
import 'package:yaki_pro/views/widgets/identity_field.dart';

void main() {
  const suffix = '@$kNip05Domain';
  const prefix = '$kNip05Domain/';

  Future<void> pump(
    WidgetTester tester, {
    double width = 340,
    double textScale = 1,
    String? prefix,
    String? suffix,
    Widget? trailing,
  }) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
            child: Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: IdentityField(
                    label: 'Address',
                    controller: controller,
                    hint: 'name',
                    prefix: prefix,
                    suffix: suffix,
                    trailing: trailing,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // The test font is square, one em per character, so the affix is set small.
  double inputWidth(WidgetTester tester) =>
      tester.getSize(find.byType(TextField)).width;

  testWidgets('a short suffix takes its own width and ends at the edge', (
    tester,
  ) async {
    await pump(tester, suffix: '@a.co');
    final field = tester.getRect(find.byType(IdentityField));
    final label = tester.getRect(find.text('@a.co'));
    // 12 of padding and 1 of border.
    expect(label.right, closeTo(field.right - 13, 0.5));
    expect(inputWidth(tester), closeTo(field.width - 26 - label.width, 0.5));
  });

  testWidgets('a short prefix is followed directly by the input', (
    tester,
  ) async {
    await pump(tester, prefix: 'a.co/');
    final label = tester.getRect(find.text('a.co/'));
    final input = tester.getRect(find.byType(TextField));
    expect(input.left, closeTo(label.right, 0.5));
    expect(input.right, closeTo(340 - 13, 0.5));
  });

  for (final width in [160.0, 240.0, 340.0]) {
    for (final scale in [1.0, 3.0]) {
      testWidgets('long affixes leave room to type at $width, ${scale}x', (
        tester,
      ) async {
        final room = (width - 26) / 2 < 120 ? (width - 26) / 2 : 120.0;
        await pump(tester, width: width, textScale: scale, suffix: suffix);
        expect(tester.takeException(), isNull);
        expect(inputWidth(tester), greaterThanOrEqualTo(room - 0.5));

        await pump(
          tester,
          width: width,
          textScale: scale,
          prefix: prefix,
          trailing: const SizedBox.square(dimension: 24),
        );
        expect(tester.takeException(), isNull);
        expect(inputWidth(tester), greaterThan(0));
      });
    }
  }

  testWidgets('desktop keeps its equal split', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    await pump(tester, suffix: '@a.co');
    final width = inputWidth(tester);
    debugDefaultTargetPlatformOverride = null;
    expect(width, closeTo((340 - 26) / 2, 0.5));
  });
}
