import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../utils/utils.dart';

class ConsumablePointsView extends StatelessWidget {
  const ConsumablePointsView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final perks = [
      (
        icon: LucideIcons.star,
        title: context.t.points_perks1,
        description: context.t.points_perks_desc1,
      ),
      (
        icon: LucideIcons.fileText,
        title: context.t.points_perks2,
        description: context.t.points_perks_desc2,
      ),
      (
        icon: LucideIcons.zap,
        title: context.t.points_perks3,
        description: context.t.points_perks_desc3,
      ),
    ];

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.t.points_consumable_title,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: kDefaultPadding),
        Text(
          context.t.points_consumable_desc,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: kDefaultPadding),
        ...perks.map(
          (e) => Container(
            margin: const EdgeInsets.only(bottom: kDefaultPadding / 3),
            padding: const EdgeInsets.all(kDefaultPadding / 2),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.scaffoldBackgroundColor,
                  ),
                  child: Icon(e.icon, size: 16, color: kWhite),
                ),
                const SizedBox(width: kDefaultPadding / 2),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: kDefaultPadding / 8),
                      Text(
                        e.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.highlightColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        Text(
          context.t.points_start_earning,
          style: theme.textTheme.labelLarge?.copyWith(
            color: kGreen,
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: kDefaultPadding),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.t.points_got_it),
          ),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(kDefaultPadding),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(kDefaultPadding),
      ),
      padding: const EdgeInsets.all(kDefaultPadding),
      child: content,
    );
  }
}
