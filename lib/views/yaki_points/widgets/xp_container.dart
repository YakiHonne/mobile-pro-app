import 'package:flutter/material.dart';

import '../../../logic/yaki_points_cubit/yaki_points_cubit.dart';
import '../../../utils/utils.dart';
import 'tier_view.dart';

class XpContainer extends StatelessWidget {
  const XpContainer({super.key, required this.state});
  final YakiPointsState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = state.userGlobalStats!;

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding / 2),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border.all(color: theme.dividerColor, width: 0.5),
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                '${state.currentXp}',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 4),
              Text(
                'xp',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.highlightColor,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 2),
              Text(
                'lvl',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 4),
              Text(
                '${state.currentLevel}',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1,
                  color: theme.primaryColor,
                ),
              ),
              const Spacer(),
              ...stats.pointSystemTiers.values.map((tier) {
                return Opacity(
                  opacity: tier.isUnlocked ? 1.0 : 0.5,
                  child: IconButton(
                    style: IconButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (_) => Dialog(
                        backgroundColor: Colors.transparent,
                        insetPadding: const EdgeInsets.all(kDefaultPadding),
                        child: TierView(tier: tier),
                      ),
                    ),
                    icon: Image.asset(
                      tier.isUnlocked ? tier.icon : Images.silverTier,
                      width: 30,
                      height: 30,
                      fit: BoxFit.cover,
                    ),
                  ),
                );
              }),
            ],
          ),
          const Divider(),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.t.points_next_level,
                style: theme.textTheme.titleSmall,
              ),
              Text(
                'Level ${state.currentLevel + 1}',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.primaryColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: kDefaultPadding / 4),
          LinearProgressIndicator(
            value: state.percentage,
            color: kRed,
            minHeight: 5,
            backgroundColor: Colors.black.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          ),
        ],
      ),
    );
  }
}
