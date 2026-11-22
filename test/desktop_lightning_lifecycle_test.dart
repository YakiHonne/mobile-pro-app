import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/checkout_cubit/checkout_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';

void main() {
  const plan = (
    id: '',
    plan: 'basic',
    priceId: '',
    iapProductId: '',
    name: 'Basic',
    price: '',
    satsRaw: 10,
    sats: '10',
    period: '',
    desc: '',
    highlighted: false,
    features: <({String text, bool dim})>[],
  );
  setUp(() {
    dotenv.testLoad(fileInput: 'YAKIPRO_LIGHTNING_ADDR=test@example.invalid');
    yakiProAuthCubit = YakiProAuthCubit();
  });
  tearDown(() async => yakiProAuthCubit.close());

  test('stale creation and dismissal cannot surface an invoice', () async {
    var account = 'a';
    final pending = Completer<String?>();
    final c = CheckoutCubit(
      plan: plan,
      method: CheckoutMethod.lightning,
      accountKey: () => account,
      lightningFetch: (_) async => {'callback': 'https://example.invalid'},
      lightningInvoice:
          ({required callback, required amountSats, required comment}) =>
              pending.future,
    );
    final start = c.start();
    await Future<void>.delayed(Duration.zero);
    account = 'b';
    pending.complete('synthetic');
    await start;
    expect(c.state.invoice, isNull);
    expect(c.state.phase, CheckoutPhase.failed);
    await c.close();
  });

  test('dismissal invalidates pending creation and late hints', () async {
    final pending = Completer<String?>();
    var refreshes = 0;
    final c = CheckoutCubit(
      plan: plan,
      method: CheckoutMethod.lightning,
      accountKey: () => 'a',
      lightningRefresh: () async {
        refreshes++;
      },
      lightningFetch: (_) async => {'callback': 'https://example.invalid'},
      lightningInvoice:
          ({required callback, required amountSats, required comment}) =>
              pending.future,
    );
    final start = c.start();
    await Future<void>.delayed(Duration.zero);
    c.lightningDismissed();
    pending.complete('synthetic');
    await start;
    await c.lightningPaymentHint();
    expect(c.state.phase, CheckoutPhase.cancelled);
    expect(c.state.invoice, isNull);
    expect(refreshes, 0);
    await c.close();
  });

  test(
    'missing account and invalid callback fail before invoice creation',
    () async {
      var account = '';
      var invoices = 0;
      final c = CheckoutCubit(
        plan: plan,
        method: CheckoutMethod.lightning,
        accountKey: () => account,
        lightningFetch: (_) async => {'callback': 'http://example.invalid'},
        lightningInvoice:
            ({required callback, required amountSats, required comment}) async {
              invoices++;
              return 'synthetic';
            },
      );
      await c.start();
      expect(c.state.phase, CheckoutPhase.failed);
      account = 'a';
      await c.start();
      expect(c.state.phase, CheckoutPhase.failed);
      expect(invoices, 0);
      await c.close();
    },
  );
}
