import 'package:flutter/material.dart';
import '../../../models/points_system_models.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class RepeatedRewardContainer extends StatelessWidget {
  const RepeatedRewardContainer({
    super.key,
    required this.standard,
    required this.cooldownVal,
    required this.collectedPoints,
  });

  final PointStandard standard;
  final int cooldownVal;
  final int collectedPoints;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        color: theme.cardColor,
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: [
            _StandardColumn(standard: standard),
            _CooldownIndicator(cooldownVal: cooldownVal, standard: standard),
            const VerticalDivider(width: 0),
            _PointsColumn(collectedPoints: collectedPoints),
          ],
        ),
      ),
    );
  }
}

class _StandardColumn extends StatelessWidget {
  const _StandardColumn({required this.standard});
  final PointStandard standard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(kDefaultPadding / 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              standard.displayName,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            Text.rich(
              TextSpan(
                style: theme.textTheme.labelSmall,
                children: [
                  TextSpan(text: '${context.t.points_gain} '),
                  TextSpan(
                    text:
                        '${standard.points.isNotEmpty ? standard.points.first : 0} xp',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.primaryColor,
                    ),
                  ),
                  TextSpan(
                    text:
                        ' ${context.t.points_for_name(name: standard.displayName)}',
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

class _CooldownIndicator extends StatelessWidget {
  const _CooldownIndicator({required this.cooldownVal, required this.standard});

  final int cooldownVal;
  final PointStandard standard;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final totalMinutes = standard.cooldown == 0
        ? 1
        : Duration(seconds: standard.cooldown).inMinutes;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding / 2),
      child: SizedBox(
        width: 42,
        height: 42,
        child: Stack(
          children: [
            Positioned.fill(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                value: cooldownVal == -1
                    ? 1
                    : totalMinutes == 0
                    ? 0
                    : cooldownVal / totalMinutes,
                color: kGreen,
                strokeCap: StrokeCap.round,
                backgroundColor: Colors.black.withValues(alpha: 0.3),
              ),
            ),
            Center(
              child: cooldownVal == -1
                  ? AppIcon(
                      FeatureIcons.infinity,
                      size: 20,
                      color: theme.primaryColorDark,
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$cooldownVal',
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            height: 1,
                          ),
                        ),
                        const SizedBox(height: kDefaultPadding / 8),
                        Text(
                          context.t.points_min,
                          style: theme.textTheme.labelSmall?.copyWith(
                            height: 1,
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

class _PointsColumn extends StatelessWidget {
  const _PointsColumn({required this.collectedPoints});
  final int collectedPoints;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(kDefaultPadding / 2),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$collectedPoints',
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.primaryColor,
            ),
          ),
          Text(context.t.points_points, style: theme.textTheme.labelSmall),
        ],
      ),
    );
  }
}
