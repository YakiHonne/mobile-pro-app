import '../../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/analytics_model.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/fluid_blur_container.dart';

/// A piece of content paired with the metric that earned it a spot on a
/// chart bar's drilldown (e.g. "120 sats", "3 reactions", "Note").
class DrilldownItem {
  const DrilldownItem({required this.content, required this.metric});

  final ContentStat content;
  final String metric;
}

Future<void> showContentDrilldownSheet(
  BuildContext context, {
  required String title,
  required List<DrilldownItem> items,
}) {
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ReadableColumn(
      alignment: Alignment.bottomCenter,
      child: _ContentDrilldownSheet(title: title, items: items),
    ),
  );
}

class _ContentDrilldownSheet extends StatelessWidget {
  const _ContentDrilldownSheet({required this.title, required this.items});

  final String title;
  final List<DrilldownItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      initialChildSize: DesktopModalSurface.contains(context) ? 1 : 0.7,
      minChildSize: DesktopModalSurface.contains(context) ? 1 : 0.4,
      maxChildSize: DesktopModalSurface.contains(context) ? 1 : 0.95,
      expand: false,
      builder: (context, scrollController) => FluidContainer(
        showBorder: !DesktopModalSurface.contains(context),
        customBorderRadius: DesktopModalSurface.contains(context)
            ? BorderRadius.zero
            : const BorderRadius.vertical(
                top: Radius.circular(kDefaultPadding),
              ),
        sigma: 20,
        backgroundAlpha: 0.55,
        padding: EdgeInsets.zero,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kDefaultPadding,
                kDefaultPadding / 4,
                kDefaultPadding / 2 - 2,
                kDefaultPadding / 2,
              ),
              child: Text(
                '$title (${items.length})',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Expanded(
              child: items.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(kDefaultPadding * 2),
                      child: Center(
                        child: Text(
                          context.t.analytics_no_content,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.highlightColor,
                          ),
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.fromLTRB(
                        kDefaultPadding,
                        0,
                        kDefaultPadding,
                        kDefaultPadding,
                      ),
                      itemCount: items.length,
                      separatorBuilder: (context, _) => Divider(
                        height: 1,
                        thickness: 0.5,
                        color: theme.dividerColor.withValues(alpha: 0.5),
                      ),
                      itemBuilder: (context, i) =>
                          _DrilldownRow(item: items[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrilldownRow extends StatelessWidget {
  const _DrilldownRow({required this.item});

  final DrilldownItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = item.content;
    final title = content.title.isNotEmpty
        ? content.title
        : content.summary.isNotEmpty
        ? content.summary
        : context.t.analytics_no_content_text;
    final kindLabel = switch (content.kind) {
      1 => context.t.analytics_kind_note,
      30023 => context.t.analytics_kind_article,
      30024 => context.t.analytics_kind_draft,
      _ => 'Kind ${content.kind}',
    };

    final isNote = content.kind == 1;
    final icon = switch (content.kind) {
      1 => LucideIcons.heart,
      30023 => LucideIcons.fileText,
      30024 => LucideIcons.filePen,
      _ => LucideIcons.hash,
    };

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isNote
          ? () => openNoteOnYakiHonne(content.eventId, content.kind)
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: kDefaultPadding / 2),
        child: Row(
          children: [
            AppIcon(icon, size: 20, color: theme.highlightColor),
            const SizedBox(width: kDefaultPadding / 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    kindLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: kDefaultPadding / 2),
            Text(
              item.metric,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w600,
                color: theme.primaryColor,
              ),
            ),
            if (isNote) ...[
              const SizedBox(width: kDefaultPadding / 4),
              AppIcon(
                LucideIcons.chevronRight,
                size: 14,
                color: theme.highlightColor,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
