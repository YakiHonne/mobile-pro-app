import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/utils/stripe_handoff.dart';

void main() {
  test(
    'billing actions refresh and reject stale account completions',
    () async {
      var account = 'a';
      var refreshes = 0;
      final pending = Completer<bool>();
      final cubit = SubscriptionCubit(
        accountKey: () => account,
        fetchStatus: () async {
          refreshes++;
          return {'active': true};
        },
        cancel: () => pending.future,
        resume: () async => true,
        change: (_, _) async => true,
        cancelChange: () async => true,
      );
      expect(await cubit.resumeSubscription(), isTrue);
      expect(await cubit.changePlan('basic', 'price'), isTrue);
      expect(await cubit.cancelPendingChange(), isTrue);
      expect(refreshes, 3);
      final cancelled = cubit.cancelSubscription();
      expect(await cubit.cancelSubscription(), isFalse);
      account = 'b';
      cubit.reset();
      account = 'a';
      pending.complete(true);
      expect(await cancelled, isFalse);
      expect(refreshes, 3);
      expect(cubit.state.subscriptionStatus, isNull);
      await cubit.close();
    },
  );

  test('late status and portal responses do not cross reset', () async {
    final status = Completer<Map<String, dynamic>?>();
    final portal = Completer<String?>();
    final cubit = SubscriptionCubit(
      accountKey: () => 'a',
      fetchStatus: () => status.future,
      portal: () => portal.future,
    );
    final refresh = cubit.refreshStatus();
    final link = cubit.billingPortalUrl();
    cubit.reset();
    status.complete({'active': true});
    portal.complete('https://example.invalid');
    await refresh;
    expect(await link, isNull);
    expect(cubit.state.subscriptionStatus, isNull);
    await cubit.close();
  });

  test(
    'portal validates destinations, launch failure and account changes',
    () async {
      var account = 'a';
      var launches = 0;
      Future<bool> run(String url, Future<bool> Function(Uri) launch) =>
          openStripeHandoff(
            accountKey: () => account,
            isCurrent: () => true,
            request: () async => url,
            launch: launch,
          );
      expect(
        await run('http://example.invalid', (_) async {
          launches++;
          return true;
        }),
        isFalse,
      );
      expect(launches, 0);
      expect(await run('https://example.invalid', (_) async => false), isFalse);
      expect(
        await run('https://example.invalid', (_) async {
          account = 'b';
          return true;
        }),
        isFalse,
      );
    },
  );
}
