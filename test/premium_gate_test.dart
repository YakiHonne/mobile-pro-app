import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/models/yakipro_plans_model.dart';
import 'package:yaki_pro/models/yakipro_user_model.dart';
import 'package:yaki_pro/views/pricing/premium_gate.dart';

YakiProUser _user({required bool active, bool inTrial = false}) => YakiProUser(
  id: 'id',
  pubkey: 'pk',
  plan: active ? 'pro' : 'basic',
  active: active,
  inTrial: inTrial,
);

const _configured = YakiProPlans(
  fiat: [YakiProPrice(name: 'Monthly', amount: 5, interval: 'month')],
  isFiatEnabled: true,
);

void main() {
  test('trial and inactive users are sent to pricing', () {
    expect(needsUpgradeForPremium(_user(active: true, inTrial: true)), isTrue);
    expect(needsUpgradeForPremium(_user(active: false)), isTrue);
    expect(needsUpgradeForPremium(_user(active: true)), isFalse);
    expect(needsUpgradeForPremium(null), isFalse);
  });

  test('unknown plans or relays are never a gap', () {
    expect(premiumGaps(), isEmpty);
    expect(
      premiumGaps(plans: const YakiProPlans(), plansLoadFailed: true),
      isEmpty,
    );
  });

  test('missing provider or tier is a plans gap', () {
    expect(premiumGaps(plans: const YakiProPlans()), {PremiumGap.plans});
    expect(premiumGaps(plans: const YakiProPlans(isFiatEnabled: true)), {
      PremiumGap.plans,
    });
    expect(premiumGaps(plans: _configured), isEmpty);
  });

  test('both gaps can hold at once', () {
    expect(premiumGaps(plans: _configured, hasNip63Relay: false), {
      PremiumGap.relays,
    });
    expect(premiumGaps(plans: const YakiProPlans(), hasNip63Relay: false), {
      PremiumGap.plans,
      PremiumGap.relays,
    });
    expect(premiumGaps(plans: _configured, hasNip63Relay: true), isEmpty);
  });
}
