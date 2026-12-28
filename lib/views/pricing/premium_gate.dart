import '../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../logic/plans_cubit/plans_cubit.dart';
import '../../models/yakipro_plans_model.dart';
import '../../models/yakipro_user_model.dart';
import '../../utils/theme/custom/buttons_theme.dart';
import '../../utils/utils.dart';
import '../main/home_screen.dart';
import '../widgets/fluid_blur_container.dart';
import 'pricing_screen.dart';

/// The home tab holding Plans / Subscribers.
const _kPlansTabIndex = 3;

/// What is missing before premium content can be published.
enum PremiumGap {
  /// No payment provider enabled, or no pricing tier to sell.
  plans,

  /// No NIP-63 relay in the user's relay list to publish to.
  relays,
}

bool needsUpgradeForPremium(YakiProUser? user) =>
    user != null && !user.isActivePaidSub;

/// Gate for subscriber-only actions: true when the caller may proceed. A
/// trialing user is sent to pricing instead.
bool requireSubscription(BuildContext context) {
  if (needsUpgradeForPremium(yakiProAuthCubit.state.user)) {
    Navigator.of(context).push(PricingScreen.route());
    return false;
  }
  return true;
}

/// Pure gate for the premium toggle — both gaps can hold at once. Unknown
/// state never counts as a gap: a failed fetch must not lock out a creator.
Set<PremiumGap> premiumGaps({
  YakiProPlans? plans,
  bool plansLoadFailed = false,
  bool? hasNip63Relay,
}) {
  final gaps = <PremiumGap>{};

  if (plans != null && !plansLoadFailed) {
    final hasProvider =
        plans.isFiatEnabled || plans.isCryptoEnabled || plans.isLnEnabled;
    final hasTier =
        plans.fiat.isNotEmpty || plans.crypto.isNotEmpty || plans.ln.isNotEmpty;
    if (!hasProvider || !hasTier) gaps.add(PremiumGap.plans);
  }

  if (hasNip63Relay == false) gaps.add(PremiumGap.relays);

  return gaps;
}

/// Returns true when the user may mark content premium. A trialing user goes
/// straight to pricing; otherwise any setup gaps are listed in a sheet.
Future<bool> canMarkPremium(BuildContext context) async {
  if (!requireSubscription(context)) return false;

  final cubit = PlansCubit();
  final results = await Future.wait([cubit.load(), _hasNip63Relay()]);
  final plansState = cubit.state;
  await cubit.close();

  final gaps = premiumGaps(
    plans: plansState.plans,
    plansLoadFailed:
        plansState.status == PlansStatus.error ||
        !plansState.isLightningKnown ||
        !plansState.isFiatKnown,
    hasNip63Relay: results[1] as bool?,
  );
  if (gaps.isEmpty) return true;

  if (context.mounted) await _showSetupSheet(context, gaps);
  return false;
}

/// Null when no relay info could be resolved — unknown, so never a gap.
Future<bool?> _hasNip63Relay() async {
  final urls = currentUserRelayList.urls.toList();
  if (urls.isEmpty) return false;

  try {
    await relayInfoCubit.getRelayInfoMetadata(urls);
  } catch (_) {
    return null;
  }

  final infos = relayInfoCubit.state.relayInfos;
  final hasPremium = urls.any(
    (url) =>
        url == yakiProPremiumDefaultRelay ||
        infos[url]?.nips.contains('63') == true,
  );
  if (hasPremium) return true;

  // Infos trickle in, so "none" only holds once every relay has answered.
  return urls.every(infos.containsKey) ? false : null;
}

Future<void> _showSetupSheet(BuildContext context, Set<PremiumGap> gaps) {
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PremiumSetupSheet(gaps: gaps),
  );
}

class _PremiumSetupSheet extends StatelessWidget {
  const _PremiumSetupSheet({required this.gaps});

  final Set<PremiumGap> gaps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return FluidContainer(
      customBorderRadius: const BorderRadius.vertical(
        top: Radius.circular(kDefaultPadding),
      ),
      sigma: 20,
      backgroundAlpha: 0.55,
      padding: EdgeInsets.zero,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(
                top: kDefaultPadding / 2 + 2,
                bottom: kDefaultPadding / 2,
              ),
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.dividerColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kDefaultPadding,
                0,
                kDefaultPadding,
                kDefaultPadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t.premium_gate_setup_title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: kDefaultPadding / 4),
                  Text(
                    context.t.premium_gate_setup_desc,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                  const SizedBox(height: kDefaultPadding),
                  if (gaps.contains(PremiumGap.plans))
                    _GapCard(
                      icon: LucideIcons.creditCard,
                      title: context.t.premium_gate_gap_plans_title,
                      description: context.t.premium_gate_gap_plans_desc,
                    ),
                  if (gaps.contains(PremiumGap.plans) &&
                      gaps.contains(PremiumGap.relays))
                    const SizedBox(height: kDefaultPadding / 2),
                  if (gaps.contains(PremiumGap.relays))
                    _GapCard(
                      icon: LucideIcons.server,
                      title: context.t.premium_gate_gap_relays_title,
                      description: context.t.premium_gate_gap_relays_desc,
                    ),
                ],
              ),
            ),
            const Divider(height: 1, thickness: 0.5),
            Padding(
              padding: const EdgeInsets.all(kDefaultPadding),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        context.t.cancel,
                        style: TextStyle(color: theme.primaryColorDark),
                      ),
                    ),
                  ),
                  const SizedBox(width: kDefaultPadding / 2),
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        HomeScreen.goToTab(context, _kPlansTabIndex);
                      },
                      style: TbuttonsTheme.solidTextButtonStyle(
                        theme.primaryColor,
                      ),
                      child: Text(
                        context.t.premium_gate_setup_action,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GapCard extends StatelessWidget {
  const _GapCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding / 1.5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(kDefaultPadding / 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: theme.primaryColor),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  description,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
