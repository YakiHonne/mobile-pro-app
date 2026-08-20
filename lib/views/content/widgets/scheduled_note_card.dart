import 'package:flutter/material.dart';

import '../../../models/dvm_pending_pages_result.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import 'content_helpers.dart';

class ScheduledNoteCard extends StatelessWidget {
  const ScheduledNoteCard({super.key, required this.item});
  final DvmPendingItem item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheduledAt = item.scheduledDateTime;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 2 + 2),
        border: Border.all(color: theme.dividerColor),
      ),
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding / 2 + 2,
        kDefaultPadding / 2,
        kDefaultPadding / 2 + 2,
        kDefaultPadding / 2 + 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppIcon(
                FeatureIcons.calendar,
                size: 12,
                color: theme.primaryColor,
              ),
              const SizedBox(width: kDefaultPadding / 4),
              Text(
                dateFormat3.format(scheduledAt),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.primaryColor,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: kDefaultPadding / 2 - 2),
              ContentBadge(
                label: context.t.content_filter_scheduled,
                primary: true,
              ),
            ],
          ),
          const SizedBox(height: kDefaultPadding / 4),
          ParsedText(text: item.notePreview.content),
        ],
      ),
    );
  }
}
