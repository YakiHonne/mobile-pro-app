import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:yaki_pro/utils/theme/custom/buttons_theme.dart';

import '../../../models/points_system_models.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class TierView extends StatelessWidget {
  const TierView({super.key, required this.tier});
  final PointSystemTier tier;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isUnlocked = tier.isUnlocked;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(kDefaultPadding),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(kDefaultPadding),
      ),
      padding: const EdgeInsets.all(kDefaultPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            isUnlocked ? tier.icon : Images.silverTier,
            width: 120,
            height: 120,
            fit: BoxFit.cover,
          ),
          const SizedBox(height: kDefaultPadding / 4),
          if (isUnlocked) ...[
            Text('🎉', style: theme.textTheme.headlineMedium),
            const SizedBox(height: kDefaultPadding / 4),
            Text(
              'Unlocked',
              style: theme.textTheme.titleMedium?.copyWith(
                color: kGreen,
                fontWeight: FontWeight.w500,
              ),
            ),
          ] else ...[
            Text('🔒', style: theme.textTheme.headlineMedium),
            Text(
              'Locked',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.highlightColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          const SizedBox(height: kDefaultPadding / 4),
          Text(
            'Level ${tier.level}',
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: kDefaultPadding / 2),
          Text(
            tier.displayName,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.primaryColor,
            ),
          ),
          const SizedBox(height: kDefaultPadding / 2),
          if (!isUnlocked) ...[
            LinearProgressIndicator(
              value: tier.min == 0 ? 0 : tier.level / tier.min,
              color: kRed,
              minHeight: 5,
              backgroundColor: Colors.black.withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            ),
            const SizedBox(height: kDefaultPadding / 4),
            Text(
              '${tier.levelsToNextTier} levels required',
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.primaryColor,
              ),
            ),
            const SizedBox(height: kDefaultPadding / 2),
          ],

          ...tier.description.map(
            (e) => Padding(
              padding: const EdgeInsets.symmetric(
                vertical: kDefaultPadding / 10,
              ),
              child: Text(
                e,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.highlightColor,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ),

          TextButton(
            onPressed: () => openWebPage(url: pointsSystemUrl),
            style: TbuttonsTheme.solidTextButtonStyle(
              theme.scaffoldBackgroundColor,
              visualDensity: const VisualDensity(vertical: -2),
              padding: EdgeInsets.symmetric(horizontal: kDefaultPadding / 2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  context.t.seeMore,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: kRed,
                  ),
                ),
                const AppIcon(LucideIcons.chevronRight, size: 15, color: kRed),
              ],
            ),
          ),
          const SizedBox(height: kDefaultPadding / 2),
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.t.ok),
            ),
          ),
        ],
      ),
    );
  }
}
