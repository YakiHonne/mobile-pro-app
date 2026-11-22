import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/utils/theme/theme.dart';
import 'package:yaki_pro/views/pricing/widgets/lightning_invoice_sheet.dart';
import 'package:yaki_pro/views/widgets/desktop_media_unavailable.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (x > y ? x + .05 : y + .05) / (x > y ? y + .05 : x + .05);
}

void main() {
  testWidgets('invoice controls receive keyboard focus in four themes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    String? clipboard;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final stream = StreamController<Map<String, dynamic>>.broadcast();
    addTearDown(stream.close);
    for (final base in [
      AppPreferredThemes.dark(),
      AppPreferredThemes.black(),
      AppPreferredThemes.light(),
      AppPreferredThemes.cream(),
    ]) {
      for (final size in [
        const Size(360, 640),
        const Size(768, 1024),
        const Size(1200, 800),
      ]) {
        tester.view.physicalSize = size;
        final theme = AppPreferredThemes.toFluid(base);
        await tester.pumpWidget(
          TranslationProvider(
            child: MaterialApp(
              key: UniqueKey(),
              theme: theme,
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) => LightningInvoiceSheet(
                        invoice: 'synthetic-invoice',
                        planName: 'Synthetic',
                        sats: '123',
                        pubkey: 'synthetic',
                        onPaymentHint: () async {},
                        isCurrent: () => true,
                        paymentStream: (_) => stream.stream,
                      ),
                    ),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        final copy = find.widgetWithText(TextButton, t.copy);
        final cancel = find.widgetWithText(TextButton, t.pricing_cancel);
        await tester.ensureVisible(copy);
        await tester.pump();
        expect(tester.getSize(copy).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(cancel).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(copy).width, greaterThanOrEqualTo(48));
        expect(tester.getSize(cancel).width, greaterThanOrEqualTo(48));
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          Focus.of(tester.element(find.text(t.copy))).hasPrimaryFocus,
          isTrue,
        );
        final copyStyle = tester.widget<TextButton>(copy).style!;
        final focusSide = copyStyle.side!.resolve({WidgetState.focused})!;
        expect(
          contrast(focusSide.color, theme.scaffoldBackgroundColor),
          greaterThanOrEqualTo(3),
        );
        expect(focusSide.width, greaterThanOrEqualTo(2));
        expect(copyStyle.side!.resolve({})!.width, 0);
        expect(
          contrast(
            tester.widget<Text>(find.text(t.copy)).style!.color!,
            theme.cardColor,
          ),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrast(
            tester.widget<Text>(find.text(t.pricing_cancel)).style!.color!,
            theme.scaffoldBackgroundColor,
          ),
          greaterThanOrEqualTo(4.5),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(clipboard, 'synthetic-invoice');
        clipboard = null;
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(
          Focus.of(tester.element(find.text(t.pricing_cancel))).hasPrimaryFocus,
          isTrue,
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(LightningInvoiceSheet), findsNothing);
        expect(tester.takeException(), isNull);
      }
    }
  });

  testWidgets('deferred media dialog closes with keyboard', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  builder: (_) => const DesktopMediaUnavailable(),
                ),
                child: const Text('Open media'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open media'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(Focus.of(tester.element(find.text(t.ok))).hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(DesktopMediaUnavailable), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
