import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/points_system_models.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class OneTimeRewardContainer extends StatelessWidget {
  const OneTimeRewardContainer({
    super.key,
    required this.standard,
    required this.count,
    required this.total,
    required this.isCompleted,
    required this.standardAction,
    required this.remainingAttempts,
  });

  final PointStandard standard;
  final int count;
  final int total;
  final bool isCompleted;
  final PointAction? standardAction;
  final int remainingAttempts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding / 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        border: Border.all(color: theme.dividerColor, width: 0.5),
        color: theme.cardColor,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  standard.displayName,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: kDefaultPadding / 2),
              Text(
                '$count',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: theme.primaryColor,
                ),
              ),
              Text(
                ' / $total',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 2),
              if (isCompleted)
                const AppIcon(LucideIcons.circleCheck, size: 15, color: kGreen),
            ],
          ),
          const SizedBox(height: kDefaultPadding / 4),
          LinearProgressIndicator(
            value: total == 0
                ? 0
                : (standardAction?.count ?? 0) / standard.count,
            color: kRed,
            backgroundColor: Colors.black.withValues(alpha: 0.3),
            borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          ),
          const SizedBox(height: kDefaultPadding / 4),
          Row(
            children: [
              Text(
                context.t.points_attempts_remained,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 4),
              Text(
                '($remainingAttempts)',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: remainingAttempts != 0 ? kGreen : kRed,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
