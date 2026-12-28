import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/creator_community.dart';
import '../../../models/creator_community_data.dart';
import '../../../utils/utils.dart';
import 'community_common.dart';

class CommunitySyncBanner extends StatelessWidget {
  const CommunitySyncBanner({
    super.key,
    required this.community,
    required this.onLater,
    this.onReview,
  });

  final CreatorCommunity community;
  final VoidCallback onLater;
  final VoidCallback? onReview;

  static String _summary(BuildContext context, CreatorCommunityData data) {
    final add = data.waiting.length;
    final remove = data.dueCount;
    final people = [
      if (add == 1)
        context.t.cm_to_add_one
      else if (add > 1)
        context.t.cm_to_add(number: '$add'),
      if (remove > 0) context.t.cm_to_remove(number: '$remove'),
    ];
    if (people.isNotEmpty) return people.join(', ');
    return data.missingCodes == 1
        ? context.t.cm_to_refill_one
        : context.t.cm_to_refill(number: '${data.missingCodes}');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final data = community.data;
    final changes = community.changes;
    const height = Size.fromHeight(44);

    return Container(
      padding: const EdgeInsets.all(kDefaultPadding / 1.5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 1.25),
        border: Border.all(color: theme.primaryColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: kDefaultPadding / 1.75,
        children: [
          Icon(LucideIcons.refreshCw, size: 20, color: theme.primaryColor),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  changes == 1
                      ? context.t.cm_banner_one(name: community.name)
                      : context.t.cm_banner(
                          name: community.name,
                          number: '$changes',
                        ),
                  style: theme.textTheme.titleSmall,
                ),
                if (data != null)
                  Text(
                    _summary(context, data),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                const SizedBox(height: kDefaultPadding / 2),
                Row(
                  spacing: kDefaultPadding / 2.5,
                  children: [
                    Expanded(
                      child: TextButton(
                        style: const ButtonStyle(
                          minimumSize: WidgetStatePropertyAll(height),
                        ),
                        onPressed: onLater,
                        child: Text(context.t.cm_later),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        style: communityPrimaryButtonStyle(context).copyWith(
                          minimumSize: const WidgetStatePropertyAll(height),
                        ),
                        onPressed: onReview,
                        child: Text(context.t.cm_review),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
