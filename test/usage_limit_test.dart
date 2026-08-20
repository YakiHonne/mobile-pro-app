import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/usage_limit.dart';
import 'package:yaki_pro/models/yakipro_subscription_model.dart';

YakiProUsageItem item({
  required int limit,
  required double percentage,
  int resetAt = 0,
}) => YakiProUsageItem(
  key: kUsageKeyAskAi,
  label: 'AI Assistant',
  periodType: 'weekly',
  limit: limit,
  percentage: percentage,
  resetAt: resetAt,
);

int inDays(int days) =>
    DateTime.now().add(Duration(days: days, minutes: 1)).millisecondsSinceEpoch ~/
    1000;

void setPlan(String? plan) {
  subscriptionCubit.emit(
    SubscriptionState(
      subscriptionStatus: plan == null
          ? null
          : YakiProSubscriptionStatus(plan: plan),
    ),
  );
}

UsageLimit exhausted() => classifyUsage(item(limit: 10, percentage: 100))!;

void main() {
  setUpAll(() {
    LocaleSettings.setLocale(AppLocale.en);
    subscriptionCubit = SubscriptionCubit();
  });

  test('under the limit is not a quota rejection', () {
    expect(classifyUsage(item(limit: 10, percentage: 90)), isNull);
  });

  test('unlimited is never a quota rejection', () {
    expect(classifyUsage(item(limit: -1, percentage: 100)), isNull);
  });

  test('a missing item falls back to the generic error', () {
    expect(classifyUsage(null), isNull);
  });

  test('exhausted quota without a reset time omits the countdown', () {
    final limit = classifyUsage(item(limit: 10, percentage: 100));
    expect(limit?.kind, UsageLimitKind.exhausted);
    expect(limit!.message, 'Quota exceeded');
    expect(limit.resetsIn, isNull);
  });

  test('exhausted quota reports when it renews', () {
    final limit = classifyUsage(
      item(limit: 10, percentage: 100, resetAt: inDays(3)),
    );
    expect(limit!.message, 'Quota exceeded — renews in 3 days');
  });

  test('an elapsed reset time is not shown as a countdown', () {
    final limit = classifyUsage(
      item(limit: 10, percentage: 100, resetAt: inDays(-3)),
    );
    expect(limit!.resetsIn, isNull);
  });

  test('locked is an upgrade prompt, not a limit message', () {
    final limit = classifyUsage(item(limit: 0, percentage: 0));
    expect(limit?.kind, UsageLimitKind.locked);
  });

  group('canUpgrade', () {
    test('premium gets no upgrade CTA', () {
      setPlan('premium');
      expect(exhausted().canUpgrade, isFalse);
    });

    test('basic can upgrade', () {
      setPlan('basic');
      expect(exhausted().canUpgrade, isTrue);
    });

    // The plan string during a trial was never confirmed, so anything that is
    // not a paid tier has to keep the CTA.
    test('trial-shaped and unrecognised plans can upgrade', () {
      for (final plan in ['trial', 'free', '', 'Basic']) {
        setPlan(plan);
        expect(exhausted().canUpgrade, isTrue, reason: 'plan=$plan');
      }
    });

    test('an unloaded subscription still offers the CTA', () {
      setPlan(null);
      expect(exhausted().canUpgrade, isTrue);
    });
  });
}
