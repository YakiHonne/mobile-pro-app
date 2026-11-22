import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/checkout_cubit/checkout_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/utils/stripe_handoff.dart';

const plan = (
  id: '',
  plan: 'basic',
  priceId: '',
  iapProductId: '',
  name: 'Basic',
  price: '',
  satsRaw: 1,
  sats: '1',
  period: '',
  desc: '',
  highlighted: false,
  features: <({String text, bool dim})>[],
);

void main() {
  test(
    'return refreshes once and skips an account changed after handoff',
    () async {
      yakiProAuthCubit = YakiProAuthCubit();
      var key = 'account';
      var refreshes = 0;
      final pending = Completer<void>();
      final checkout = CheckoutCubit(
        plan: plan,
        method: CheckoutMethod.stripe,
        accountKey: () => key,
        stripeStatus: () async => {'active': false},
        stripeLink: (_) async => 'https://example.invalid',
        stripeLaunch: (_) async => true,
        stripeRefresh: () {
          refreshes++;
          return pending.future;
        },
      );
      await checkout.start();
      key = 'other';
      await checkout.finishStripeHandoff();
      expect(refreshes, 0);
      key = 'account';
      final first = checkout.finishStripeHandoff();
      await checkout.finishStripeHandoff();
      expect(refreshes, 1);
      pending.complete();
      await first;
      expect(checkout.state.phase, CheckoutPhase.handedOff);
      await checkout.close();
      await yakiProAuthCubit.close();
    },
  );
  test(
    'desktop checkout rejects recurring subscription and unknown status',
    () async {
      yakiProAuthCubit = YakiProAuthCubit();
      var links = 0;
      for (final status in <Map<String, dynamic>?>[
        null,
        {},
        {'active': true, 'last_payment_method': 'stripe'},
        {'active': true, 'last_payment_method': 'iap'},
      ]) {
        final checkout = CheckoutCubit(
          plan: plan,
          method: CheckoutMethod.stripe,
          accountKey: () => 'account',
          stripeStatus: () async => status,
          stripeLink: (_) async {
            links++;
            return 'https://example.invalid';
          },
        );
        await checkout.start();
        expect(checkout.state.phase, CheckoutPhase.failed);
        await checkout.close();
      }
      expect(links, 0);
      await yakiProAuthCubit.close();
    },
  );

  test(
    'desktop checkout hands off and rejects stale account or bad URL',
    () async {
      yakiProAuthCubit = YakiProAuthCubit();
      var key = 'account';
      var launches = 0;
      final pending = Completer<String?>();
      final checkout = CheckoutCubit(
        plan: plan,
        method: CheckoutMethod.stripe,
        accountKey: () => key,
        stripeStatus: () async => {'active': false},
        stripeLink: (_) => pending.future,
        stripeLaunch: (_) async {
          launches++;
          return true;
        },
      );
      final run = checkout.start();
      await Future<void>.delayed(Duration.zero);
      key = 'other';
      pending.complete('https://example.invalid');
      await run;
      expect(checkout.state.phase, CheckoutPhase.failed);
      expect(launches, 0);
      await checkout.close();
      for (final (url, expected) in [
        ('http://example.invalid', CheckoutPhase.failed),
        ('https://example.invalid', CheckoutPhase.handedOff),
      ]) {
        final c = CheckoutCubit(
          plan: plan,
          method: CheckoutMethod.stripe,
          accountKey: () => key,
          stripeStatus: () async => {'active': false},
          stripeLink: (_) async => url,
          stripeLaunch: (_) async {
            launches++;
            return true;
          },
        );
        await c.start();
        expect(c.state.phase, expected);
        await c.close();
      }
      expect(launches, 1);
      await yakiProAuthCubit.close();
    },
  );

  test(
    'creator handoff validates destination and rejects stale UI and accounts',
    () async {
      var key = 'account';
      var launches = 0;
      Future<bool> launch(Uri _) async {
        launches++;
        return true;
      }

      expect(
        await openStripeHandoff(
          request: () async => 'https://example.invalid',
          isCurrent: () => true,
          accountKey: () => key,
          launch: launch,
        ),
        isTrue,
      );
      expect(
        await openStripeHandoff(
          request: () async => 'http://example.invalid',
          isCurrent: () => true,
          accountKey: () => key,
          launch: launch,
        ),
        isFalse,
      );
      final pending = Completer<String?>();
      final run = openStripeHandoff(
        request: () => pending.future,
        isCurrent: () => true,
        accountKey: () => key,
        launch: launch,
      );
      key = 'other';
      pending.complete('https://example.invalid');
      expect(await run, isFalse);
      expect(
        await openStripeHandoff(
          request: () async => 'https://example.invalid',
          isCurrent: () => false,
          accountKey: () => key,
          launch: launch,
        ),
        isFalse,
      );
      expect(launches, 1);
    },
  );

  test(
    'closed checkout drops late link; creator launch failures are reported',
    () async {
      yakiProAuthCubit = YakiProAuthCubit();
      final pending = Completer<String?>();
      var launches = 0;
      final checkout = CheckoutCubit(
        plan: plan,
        method: CheckoutMethod.stripe,
        accountKey: () => 'account',
        stripeStatus: () async => {'active': false},
        stripeLink: (_) => pending.future,
        stripeLaunch: (_) async {
          launches++;
          return true;
        },
      );
      final work = checkout.start();
      await Future<void>.delayed(Duration.zero);
      await checkout.close();
      pending.complete('https://example.invalid');
      await work;
      expect(launches, 0);
      expect(
        await openStripeHandoff(
          request: () async => 'https://example.invalid',
          isCurrent: () => true,
          accountKey: () => 'account',
          launch: (_) async => false,
        ),
        isFalse,
      );
      expect(
        await openStripeHandoff(
          request: () async => throw StateError('synthetic'),
          isCurrent: () => true,
          accountKey: () => 'account',
        ),
        isFalse,
      );
      await yakiProAuthCubit.close();
    },
  );
}
