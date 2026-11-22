import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/analytics_model.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../widgets/animated_flip_counter.dart';

class AnalyticsStatCards extends StatelessWidget {
  const AnalyticsStatCards({super.key, required this.stats});
  final ProfileStats? stats;

  @override
  Widget build(BuildContext context) {
    final s = stats;
    final cards = [
      _StatCard(
        label: context.t.analytics_stat_followers,
        value: s?.followersCount ?? 0,
        icon: LucideIcons.users,
      ),
      _StatCard(
        label: context.t.analytics_stat_following,
        value: s?.followingCount ?? 0,
        icon: LucideIcons.userPlus,
      ),
      _StatCard(
        label: context.t.analytics_stat_notes,
        value: s?.notesCount ?? 0,
        icon: LucideIcons.notebookPen,
      ),
      _StatCard(
        label: context.t.analytics_stat_articles,
        value: s?.articlesCount ?? 0,
        icon: LucideIcons.fileText,
      ),
      _StatCard(
        label: context.t.analytics_stat_reactions,
        value: s?.reactionsReceived ?? 0,
        icon: LucideIcons.heart,
      ),
      _StatCard(
        label: context.t.analytics_stat_reposts,
        value: s?.repostsReceived ?? 0,
        icon: LucideIcons.refreshCcw,
      ),
      _StatCard(
        label: context.t.analytics_stat_zaps,
        value: s?.zapsReceivedCount ?? 0,
        icon: LucideIcons.zap,
      ),
      _StatCard(
        label: context.t.analytics_stat_sats_earned,
        value: s?.zapsReceivedSats ?? 0,
        icon: LucideIcons.bitcoin,
      ),
    ];
    if (isDesktopPlatform || MediaQuery.textScalerOf(context).scale(1) > 1.2) {
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
        sliver: SliverToBoxAdapter(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gap = isDesktopPlatform
                  ? kDefaultPadding / 2
                  : kDefaultPadding / 4;
              final columns = ((constraints.maxWidth + gap) / 180)
                  .floor()
                  .clamp(1, 4);
              final width =
                  (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final card in cards) SizedBox(width: width, child: card),
                ],
              );
            },
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      sliver: SliverGrid(
        // Extent-based so the cards gain columns on tablets (2 on phones,
        // up to 4 on wide screens) instead of stretching two cards across.
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 200,
          mainAxisSpacing: kDefaultPadding / 4,
          crossAxisSpacing: kDefaultPadding / 4,
          childAspectRatio: 2.8,
        ),
        delegate: SliverChildListDelegate(cards),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final int value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isDesktopPlatform
            ? kDefaultPadding / 2 + 2
            : kDefaultPadding / 2,
        vertical: isDesktopPlatform ? kDefaultPadding / 2 : kDefaultPadding / 4,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.primaryColorDark),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedFlipCounter(
                  value: value,
                  mainAxisAlignment: MainAxisAlignment.start,
                  enableAbbreviation: true,
                  textStyle: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
                Text(
                  label,
                  style: (isDesktopPlatform
                          ? theme.textTheme.labelMedium
                          : theme.textTheme.labelSmall)
                      ?.copyWith(
                    color: theme.highlightColor,
                    height: 1.2,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
