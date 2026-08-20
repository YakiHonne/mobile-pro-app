import 'package:flutter/material.dart';

import '../../../logic/yaki_points_cubit/yaki_points_cubit.dart';
import '../../../utils/utils.dart';
import 'consumable_points_view.dart';

class PointContainer extends StatelessWidget {
  const PointContainer({super.key, required this.state});
  final YakiPointsState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final stats = state.userGlobalStats!;
    final availablePoints = state.currentXp - state.consumablePoints;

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
                '${state.currentXp - availablePoints}',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                ' / ${state.currentXp} ',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.highlightColor,
                ),
              ),
              Text(
                context.t.points_xp_suffix.toLowerCase(),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w500,
                  color: theme.highlightColor,
                ),
              ),
              const Spacer(),
              TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (_) => Dialog(
                    backgroundColor: Colors.transparent,
                    insetPadding: const EdgeInsets.all(kDefaultPadding),
                    child: const ConsumablePointsView(),
                  ),
                ),
                style: TextButton.styleFrom(
                  backgroundBuilder: (_, _, child) => child!,
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding / 2,
                  ),
                ),
                child: Text(
                  context.t.points_whats_this,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: kDefaultPadding / 2),
          LinearProgressIndicator(
            value: state.currentXp == 0
                ? 0
                : (state.currentXp - availablePoints) / state.currentXp,
            color: kRed,
            minHeight: 5,
            backgroundColor: Colors.black.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          ),
          const SizedBox(height: kDefaultPadding / 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  context.t.points_consumed_points,
                  style: theme.textTheme.labelMedium,
                ),
              ),
              Text(
                availablePoints == 0
                    ? 'N/A'
                    : dateFormat2.format(stats.currentPointsLastUpdated),
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
