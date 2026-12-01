import '../../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/analytics_model.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

/// A piece of content that landed on a chart bar's drilldown, paired with
/// the range-specific count that earned it a spot there (e.g. how many
/// reactions/sats it got in that window) — 0 when the sheet has no single
/// highlighted metric (e.g. publishing frequency).
class DrilldownItem {
  const DrilldownItem({required this.content, this.value = 0});

  final ContentStat content;
  final num value;
}

/// Which of a card's three footer counts is the metric that drove this
/// sheet — highlighted in the sheet's accent color and read from
/// [DrilldownItem.value] (a range-specific count) rather than the content's
/// all-time stat.
enum DrilldownMetric { reactions, sats }

Future<void> showContentDrilldownSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required IconData icon,
  required Color accentColor,
  required String headerValue,
  required String headerValueLabel,
  DrilldownMetric? metric,
  required List<DrilldownItem> items,
}) {
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ReadableColumn(
      alignment: Alignment.bottomCenter,
      child: _ContentDrilldownSheet(
        title: title,
        subtitle: subtitle,
        icon: icon,
        accentColor: accentColor,
        headerValue: headerValue,
        headerValueLabel: headerValueLabel,
        metric: metric,
        items: items,
      ),
    ),
  );
}

class _ContentDrilldownSheet extends StatelessWidget {
  const _ContentDrilldownSheet({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.headerValue,
    required this.headerValueLabel,
    required this.metric,
    required this.items,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final String headerValue;
  final String headerValueLabel;
  final DrilldownMetric? metric;
  final List<DrilldownItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inDesktopModal = DesktopModalSurface.contains(context);
    return DraggableScrollableSheet(
      initialChildSize: inDesktopModal ? 1 : 0.7,
      minChildSize: inDesktopModal ? 1 : 0.4,
      maxChildSize: inDesktopModal ? 1 : 0.95,
      expand: false,
      builder: (context, scrollController) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: inDesktopModal
              ? BorderRadius.zero
              : const BorderRadius.vertical(
                  top: Radius.circular(kDefaultPadding),
                ),
          border: inDesktopModal
              ? null
              : Border.all(
                  color: Theme.of(context).dividerColor,
                  width: 0.5,
                ),
        ),
        child: Column(
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(
                  top: kDefaultPadding / 2 + 2,
                  bottom: kDefaultPadding / 2 - 2,
                ),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: theme.dividerColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            _DrilldownHeader(
              icon: icon,
              accentColor: accentColor,
              title: title,
              subtitle: subtitle,
              value: headerValue,
              valueLabel: headerValueLabel,
            ),
            const SizedBox(height: kDefaultPadding / 2),
            Expanded(
              child: items.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        child: Padding(
                          padding: const EdgeInsets.all(kDefaultPadding * 2),
                          child: Text(
                            context.t.analytics_no_content,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.highlightColor,
                            ),
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        kDefaultPadding,
                        0,
                        kDefaultPadding,
                        kDefaultPadding,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, i) => _DrilldownCard(
                        item: items[i],
                        accentColor: accentColor,
                        metric: metric,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrilldownHeader extends StatelessWidget {
  const _DrilldownHeader({
    required this.icon,
    required this.accentColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.valueLabel,
  });

  final IconData icon;
  final Color accentColor;
  final String title;
  final String subtitle;
  final String value;
  final String valueLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding,
        kDefaultPadding / 4,
        kDefaultPadding,
        0,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: theme.dividerColor, width: 1),
            ),
            child: Center(child: AppIcon(icon, size: 18)),
          ),
          const SizedBox(width: kDefaultPadding / 2 + 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle.isNotEmpty)
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: kDefaultPadding / 2),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: accentColor,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Text(
                valueLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DrilldownCard extends StatelessWidget {
  const _DrilldownCard({
    required this.item,
    required this.accentColor,
    required this.metric,
  });

  final DrilldownItem item;
  final Color accentColor;
  final DrilldownMetric? metric;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = item.content;
    final title = content.title.isNotEmpty
        ? content.title
        : content.summary.isNotEmpty
        ? content.summary
        : context.t.analytics_no_content_text;
    final isNote = content.kind == 1;
    final kindInfo = _kindInfo(content.kind, context);

    final reactions = metric == DrilldownMetric.reactions
        ? item.value.toInt()
        : content.reactionsCount;
    final zaps = metric == DrilldownMetric.sats
        ? item.value.toInt()
        : content.zapsCount;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isNote
          ? () => openNoteOnYakiHonne(content.eventId, content.kind)
          : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: kDefaultPadding / 2),
        padding: const EdgeInsets.all(kDefaultPadding / 2),
        decoration: BoxDecoration(
          border: Border.all(color: theme.dividerColor, width: 0.5),
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding / 2 - 2,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: kindInfo.$2.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(kDefaultPadding / 4),
                  ),
                  child: Text(
                    kindInfo.$1,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: kindInfo.$2,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  _timeAgo(content.publishedAt),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: kDefaultPadding / 2),
            Text(
              title,
              style: theme.textTheme.bodyMedium,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: kDefaultPadding / 2),
            Row(
              children: [
                _FooterStat(
                  icon: LucideIcons.heart,
                  count: reactions,
                  color: metric == DrilldownMetric.reactions
                      ? accentColor
                      : theme.highlightColor,
                ),
                const SizedBox(width: kDefaultPadding),
                _FooterStat(
                  icon: LucideIcons.refreshCw,
                  count: content.repostsCount,
                  color: theme.highlightColor,
                ),
                const SizedBox(width: kDefaultPadding),
                _FooterStat(
                  icon: LucideIcons.zap,
                  count: zaps,
                  color: metric == DrilldownMetric.sats
                      ? accentColor
                      : theme.highlightColor,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static (String, Color) _kindInfo(int kind, BuildContext context) {
    switch (kind) {
      case 1:
        return (context.t.analytics_kind_note, const Color(0xFF3b82f6));
      case 30023:
        return (context.t.analytics_kind_article, const Color(0xFF8b5cf6));
      case 30024:
        return (context.t.analytics_kind_draft, const Color(0xFF6b7280));
      default:
        return ('Kind $kind', const Color(0xFF6b7280));
    }
  }
}

class _FooterStat extends StatelessWidget {
  const _FooterStat({
    required this.icon,
    required this.count,
    required this.color,
  });

  final IconData icon;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppIcon(icon, size: 14, color: color),
        const SizedBox(width: kDefaultPadding / 4),
        Text(
          '$count',
          style: theme.textTheme.labelMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

/// English-only, matching the abbreviated "Xh/Xd ago" style already used in
/// [AnalyticsRefreshRow] — just spelled out, per the drilldown card design.
String _timeAgo(int publishedAtSeconds) {
  if (publishedAtSeconds <= 0) return '';
  final diff = DateTime.now().difference(
    DateTime.fromMillisecondsSinceEpoch(publishedAtSeconds * 1000),
  );
  if (diff.inMinutes < 1) return 'just now';
  if (diff.inHours < 1) return '${diff.inMinutes}m ago';
  if (diff.inDays < 1) return '${diff.inHours}h ago';
  if (diff.inDays == 1) return '1 day ago';
  if (diff.inDays < 30) return '${diff.inDays} days ago';
  if (diff.inDays < 365) {
    final months = (diff.inDays / 30).floor();
    return months <= 1 ? '1 month ago' : '$months months ago';
  }
  final years = (diff.inDays / 365).floor();
  return years <= 1 ? '1 year ago' : '$years years ago';
}
