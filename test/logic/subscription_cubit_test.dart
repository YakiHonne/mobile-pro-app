import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/models/yakipro_subscription_model.dart';

const _usage = YakiProUsageData(plan: 'premium', items: []);

void main() {
  late String? pubkey;

  setUp(() => pubkey = 'account-a');

  SubscriptionCubit build({
    required Future<Map<String, dynamic>?> Function() status,
    required Future<YakiProUsageData?> Function() usage,
  }) => SubscriptionCubit(
    fetchStatus: status,
    fetchUsage: usage,
    signerPubkey: () => pubkey,
  );

  test('loadViewData clears both refreshing flags when a fetch throws', () async {
    final cubit = build(
      status: () async => throw StateError('malformed'),
      usage: () async => _usage,
    );

    await cubit.loadViewData();

    expect(cubit.state.refreshing, isFalse);
    expect(cubit.state.usageRefreshing, isFalse);
  });

  test('loadViewData publishes status and usage on success', () async {
    final cubit = build(
      status: () async => {'plan': 'premium', 'active': true},
      usage: () async => _usage,
    );

    await cubit.loadViewData();

    expect(cubit.state.subscriptionStatus?.plan, 'premium');
    expect(cubit.state.usageData, _usage);
    expect(cubit.state.refreshing, isFalse);
  });

  test('a response that lands after reset() is dropped', () async {
    final status = Completer<Map<String, dynamic>?>();
    final usage = Completer<YakiProUsageData?>();
    final cubit = build(status: () => status.future, usage: () => usage.future);

    final load = cubit.loadViewData();
    cubit.reset();
    status.complete({'plan': 'premium', 'active': true});
    usage.complete(_usage);
    await load;

    expect(cubit.state, const SubscriptionState());
  });

  test('a response for the previous account is dropped after a switch', () async {
    final status = Completer<Map<String, dynamic>?>();
    final cubit = build(
      status: () => status.future,
      usage: () async => _usage,
    );

    final refresh = cubit.refreshStatus();
    pubkey = 'account-b';
    status.complete({'plan': 'premium', 'active': true});
    await refresh;

    expect(cubit.state.subscriptionStatus, isNull);
  });

  test('refreshUsage drops a stale result but a fresh one lands', () async {
    final usage = Completer<YakiProUsageData?>();
    final cubit = build(status: () async => null, usage: () => usage.future);

    final stale = cubit.refreshUsage();
    cubit.reset();
    usage.complete(_usage);
    await stale;
    expect(cubit.state.usageData, isNull);

    final fresh = build(status: () async => null, usage: () async => _usage);
    await fresh.refreshUsage();
    expect(fresh.state.usageData, _usage);
  });

  test('emitting after close does not throw', () async {
    final status = Completer<Map<String, dynamic>?>();
    final cubit = build(status: () => status.future, usage: () async => _usage);

    final load = cubit.loadViewData();
    await cubit.close();
    status.complete({'plan': 'premium'});

    await expectLater(load, completes);
  });
}
