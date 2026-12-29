import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/checkout_cubit/checkout_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/models/yakipro_subscription_model.dart';
import 'package:yaki_pro/views/subscription/widgets/subscription_section.dart';

const _plan = (
  id: '',
  plan: 'premium',
  priceId: '',
  iapProductId: '',
  name: 'Premium',
  price: '',
  satsRaw: 10,
  sats: '10',
  period: '',
  desc: '',
  highlighted: false,
  features: <({String text, bool dim})>[],
);

Map<String, dynamic> _status({
  bool active = true,
  String plan = 'premium',
  String method = 'lightning',
  int last = 200,
  int next = 300,
}) => {
  'active': active,
  'plan': plan,
  'last_payment_method': method,
  'last_subscription': last,
  'next_subscription': next,
};

final _inactive = _status(active: false, plan: 'basic', method: '', last: 0);

class _Subscription extends SubscriptionCubit {
  void show(YakiProSubscriptionStatus status) =>
      emit(state.copyWith(subscriptionStatus: status));
}

void main() {
  late String account;
  late Future<Map<String, dynamic>?> Function() read;
  late int reads;
  late bool isInvoiceOut;
  late int services;
  late int refreshes;
  late CheckoutCubit cubit;

  setUp(() {
    dotenv.testLoad(fileInput: 'YAKIPRO_LIGHTNING_ADDR=test@example.invalid');
    yakiProAuthCubit = YakiProAuthCubit();
    account = 'a';
    reads = 0;
    isInvoiceOut = false;
    services = 0;
    refreshes = 0;
  });
  tearDown(() => yakiProAuthCubit.close());

  Future<void> openInvoice() async {
    cubit = CheckoutCubit(
      plan: _plan,
      method: CheckoutMethod.lightning,
      accountKey: () => account,
      lightningRefresh: () async => refreshes++,
      lightningFetch: (_) async {
        await Future<void>.delayed(Duration.zero);
        return {'callback': 'https://example.invalid'};
      },
      lightningInvoice:
          ({required callback, required amountSats, required comment}) async =>
              'invoice',
      lightningStatus: () {
        reads++;
        return read();
      },
      includedServices: () => services++,
      lightningRetryDelay: Duration.zero,
    );
    addTearDown(cubit.close);
    await cubit.start();
    expect(cubit.state.invoice, 'invoice');
    cubit.invoiceShown();
    isInvoiceOut = true;
    reads = 0;
  }

  /// Answers with [before] until the invoice is out, then with [after].
  void answer(Map<String, dynamic>? before, List<Map<String, dynamic>?> after) {
    read = () async =>
        !isInvoiceOut ? before : after[(reads - 1).clamp(0, after.length - 1)];
  }

  for (final (name, before, after) in [
    ('a first payment', _inactive, _status()),
    ('a renewal', _status(last: 100, next: 200), _status()),
    ('a plan change', _status(plan: 'basic'), _status()),
    ('a payment after points', _status(method: 'points'), _status()),
  ]) {
    test('$name is confirmed', () async {
      answer(before, [after]);
      await openInvoice();
      await cubit.lightningPaymentHint();
      expect(cubit.state.phase, CheckoutPhase.success);
      expect(services, 1);
      expect(refreshes, 1);
      cubit.lightningDismissed();
      expect(cubit.state.phase, CheckoutPhase.success);
    });
  }

  for (final (name, before, after) in [
    ('nothing changed', _status(), _status()),
    ('another plan is active', _inactive, _status(plan: 'basic')),
    ('another method paid', _inactive, _status(method: 'stripe')),
    ('the plan is not active', _inactive, _inactive),
    ('the state before is unknown', null, _status()),
    ('the state before is incomplete', {'plan': 'premium'}, _status()),
    ('the server does not answer', _inactive, null),
  ]) {
    test('not confirmed when $name', () async {
      answer(before, [after]);
      await openInvoice();
      await cubit.lightningPaymentHint();
      expect(cubit.state.phase, CheckoutPhase.paying);
      expect(services, 0);
      expect(refreshes, 1);
      cubit.lightningDismissed();
      expect(cubit.state.phase, CheckoutPhase.cancelled);
    });
  }

  test('a server that updates late is asked again', () async {
    answer(_inactive, [_inactive, null, _status()]);
    await openInvoice();
    await cubit.lightningPaymentHint();
    expect(cubit.state.phase, CheckoutPhase.success);
    expect(reads, 3);
  });

  test('a server that takes most of a minute is still waited for', () async {
    answer(_inactive, [for (var i = 0; i < 25; i++) _inactive, _status()]);
    await openInvoice();
    await cubit.lightningPaymentHint();
    expect(cubit.state.phase, CheckoutPhase.success);
  });

  test('a first status that fails once is read again', () async {
    read = () async => isInvoiceOut
        ? _status()
        : reads == 1
        ? throw StateError('offline')
        : _inactive;
    await openInvoice();
    await cubit.lightningPaymentHint();
    expect(cubit.state.phase, CheckoutPhase.success);
  });

  testWidgets('the invoice waits for the first status, not forever', (
    tester,
  ) async {
    read = () => Completer<Map<String, dynamic>?>().future;
    final checkout = CheckoutCubit(
      plan: _plan,
      method: CheckoutMethod.lightning,
      accountKey: () => account,
      lightningFetch: (_) async => {'callback': 'https://example.invalid'},
      lightningInvoice:
          ({required callback, required amountSats, required comment}) async =>
              'invoice',
      lightningStatus: read,
    );
    unawaited(checkout.start());
    await tester.pump(const Duration(seconds: 1));
    expect(checkout.state.invoice, isNull);
    await tester.pump(CheckoutCubit.lightningStatusTimeout);
    expect(checkout.state.invoice, 'invoice');
    unawaited(checkout.close());
    await tester.pump(const Duration(seconds: 1));
  });

  test(
    'an account switch before the invoice fails instead of hanging',
    () async {
      final first = Completer<Map<String, dynamic>?>();
      read = () => first.future;
      final checkout = CheckoutCubit(
        plan: _plan,
        method: CheckoutMethod.lightning,
        accountKey: () => account,
        lightningFetch: (_) async => {'callback': 'https://example.invalid'},
        lightningInvoice:
            ({
              required callback,
              required amountSats,
              required comment,
            }) async => 'invoice',
        lightningStatus: read,
      );
      addTearDown(checkout.close);
      final start = checkout.start();
      await Future<void>.delayed(Duration.zero);
      account = 'b';
      first.complete(_inactive);
      await start;
      expect(checkout.state.phase, CheckoutPhase.failed);
      expect(checkout.state.invoice, isNull);
    },
  );

  for (final isPaid in [true, false]) {
    test('closing the invoice while checking, paid: $isPaid', () async {
      final late = Completer<Map<String, dynamic>?>();
      read = () async => isInvoiceOut && reads == 1 ? late.future : _inactive;
      await openInvoice();
      final check = cubit.lightningPaymentHint();
      await Future<void>.delayed(Duration.zero);
      cubit.lightningDismissed();
      expect(cubit.state.phase, CheckoutPhase.paying);
      late.complete(isPaid ? _status() : _inactive);
      await check;
      expect(
        cubit.state.phase,
        isPaid ? CheckoutPhase.success : CheckoutPhase.cancelled,
      );
      expect(reads, isPaid ? 1 : 4);
    });
  }

  test('an account switch while checking never succeeds', () async {
    final late = Completer<Map<String, dynamic>?>();
    read = () async => isInvoiceOut ? late.future : _inactive;
    await openInvoice();
    final check = cubit.lightningPaymentHint();
    await Future<void>.delayed(Duration.zero);
    account = 'b';
    late.complete(_status());
    await check;
    expect(cubit.state.phase, CheckoutPhase.paying);
    expect(services, 0);
    expect(refreshes, 0);
  });

  group('pending plan change', () {
    Future<void> show(WidgetTester tester, String method) async {
      final subscription = _Subscription();
      subscriptionCubit = subscription;
      addTearDown(subscription.close);
      subscription.show(
        YakiProSubscriptionStatus(
          plan: 'premium',
          active: true,
          lastPaymentMethod: method,
          nextSubscription: 1900000000,
          pendingPlan: 'basic',
        ),
      );
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SubscriptionSection(onUpgrade: () {}),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('is shown without a cancel button when managed elsewhere', (
      tester,
    ) async {
      await show(tester, 'lightning');
      expect(find.byType(PendingChangeGroup), findsOneWidget);
      expect(find.text(t.sub_cancel_change), findsNothing);
    });

    testWidgets('keeps its cancel button where Stripe is managed', (
      tester,
    ) async {
      await show(tester, 'stripe');
      expect(find.byType(PendingChangeGroup), findsOneWidget);
      expect(find.text(t.sub_cancel_change), findsOneWidget);
    });
  });
}
