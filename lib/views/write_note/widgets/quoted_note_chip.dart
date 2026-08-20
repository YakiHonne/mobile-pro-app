import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/base_model.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class QuotedNoteChip extends StatelessWidget {
  const QuotedNoteChip({
    super.key,
    required this.model,
    required this.onRemove,
  });

  final BaseEventModel model;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.only(bottom: kDefaultPadding / 2 - 2),
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2,
        vertical: kDefaultPadding / 4,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border.all(color: theme.dividerColor, width: 0.5),
        borderRadius: BorderRadius.circular(kDefaultPadding / 2),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              model.pubkey,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.highlightColor,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          GestureDetector(
            onTap: onRemove,
            child: AppIcon(
              LucideIcons.x,
              size: 16,
              color: theme.highlightColor,
            ),
          ),
        ],
      ),
    );
  }
}
