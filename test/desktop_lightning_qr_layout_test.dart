import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/views/pricing/widgets/lightning_invoice_sheet.dart';

void main() {
  testWidgets('invoice QR fits a narrow pane and retains its normal size', (
    tester,
  ) async {
    final stream = StreamController<Map<String, dynamic>>();
    addTearDown(stream.close);
    tester.view.physicalSize = const Size(220, 240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: LightningInvoiceSheet(
              invoice: 'synthetic-invoice',
              planName: 'Synthetic plan',
              sats: '10',
              pubkey: 'synthetic',
              onPaymentHint: () async {},
              isCurrent: () => true,
              paymentStream: (_) => stream.stream,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    final qr = find.byType(QrImageView);
    expect(qr, findsOneWidget);
    final fitted = find.ancestor(of: qr, matching: find.byType(FittedBox));
    expect(tester.getSize(fitted).width, lessThan(220));

    tester.view.physicalSize = const Size(700, 500);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getSize(qr).width, 220);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
