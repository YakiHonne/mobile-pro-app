import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/views/pricing/widgets/lightning_invoice_sheet.dart';

void main() {
  testWidgets('invoice copy reports the completed current-session outcome', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    final theme = ThemeCubit();
    addTearDown(theme.close);
    final stream = StreamController<Map<String, dynamic>>.broadcast();
    addTearDown(stream.close);
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var pending = Completer<Object?>();
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) {
      if (call.method == 'Clipboard.setData') return pending.future;
      return Future.value();
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    var current = true;
    await tester.pumpWidget(
      BlocProvider.value(
        value: theme,
        child: TranslationProvider(
          child: MaterialApp(
            navigatorKey: YNavigator.navigatorKey,
            home: Scaffold(
              body: LightningInvoiceSheet(
                invoice: 'synthetic',
                planName: 'Synthetic',
                sats: '1',
                pubkey: 'synthetic',
                onPaymentHint: () async {},
                isCurrent: () => current,
                paymentStream: (_) => stream.stream,
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> tapCopy() async {
      await tester.ensureVisible(find.text(t.copy));
      await tester.tap(find.text(t.copy));
      await tester.pump();
    }

    await tapCopy();
    expect(find.text(t.pricing_invoice_copied), findsNothing);
    pending.complete(null);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(t.pricing_invoice_copied), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 300));
    pending = Completer<Object?>();
    await tapCopy();
    pending.completeError(PlatformException(code: 'unavailable'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(t.somethingWentWrong), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(milliseconds: 300));
    pending = Completer<Object?>();
    await tapCopy();
    current = false;
    pending.complete(null);
    await tester.pump();
    expect(find.text(t.pricing_invoice_copied), findsNothing);
  });
}
