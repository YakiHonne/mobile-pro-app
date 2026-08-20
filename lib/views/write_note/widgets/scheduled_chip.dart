import 'package:flutter/material.dart';

import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class NoteScheduledChip extends StatelessWidget {
  const NoteScheduledChip({
    super.key,
    required this.scheduled,
    required this.onEdit,
    required this.onClear,
  });

  final DateTime scheduled;
  final VoidCallback onEdit;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: onEdit,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: EdgeInsets.symmetric(
          horizontal: kDefaultPadding / 2,
          vertical: kDefaultPadding / 4,
        ),
        padding: EdgeInsets.symmetric(horizontal: kDefaultPadding / 2),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          border: Border.all(color: theme.dividerColor, width: 0.5),
        ),
        child: Row(
          children: [
            AppIcon(FeatureIcons.calendar, size: 18, color: theme.primaryColor),
            const SizedBox(width: kDefaultPadding / 4),
            Expanded(
              child: Text(
                '${t.sub_scheduled_on}: ${dateFormat3.format(scheduled)}',
                style: theme.textTheme.bodySmall,
              ),
            ),
            IconButton(
              onPressed: onClear,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: AppIcon(
                FeatureIcons.closeRaw,
                size: 14,
                color: theme.highlightColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
