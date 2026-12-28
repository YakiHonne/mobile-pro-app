import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/creator_community.dart';
import '../../../utils/utils.dart';
import 'community_common.dart';

class CommunityCard extends StatelessWidget {
  const CommunityCard({super.key, required this.community, this.onTap});

  final CreatorCommunity community;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final access = community.access;
    final count = community.membersCount;
    final changes = community.changes;
    final label = access == null ? null : communityAccessLabel(context, access);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(kDefaultPadding / 1.25),
      child: Container(
        padding: const EdgeInsets.all(kDefaultPadding / 1.5),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(kDefaultPadding / 1.25),
          border: Border.all(color: theme.dividerColor, width: 0.5),
        ),
        child: Row(
          spacing: kDefaultPadding / 1.75,
          children: [
            CommunityAvatar(name: community.name, picture: community.picture),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    community.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (label != null)
                    CommunityDetail(
                      icon: label.$1,
                      iconColor: access == CommunityAccess.subscribers
                          ? theme.primaryColor
                          : null,
                      text: [
                        label.$2,
                        if (count != null)
                          communityMembersLabel(context, count),
                      ].join(' · '),
                    ),
                  CommunityDetail(
                    icon: LucideIcons.server,
                    text: community.groupId.host,
                  ),
                  if (changes > 0)
                    CommunityDetail(
                      icon: LucideIcons.refreshCw,
                      iconColor: theme.primaryColor,
                      textColor: theme.primaryColor,
                      text: changes == 1
                          ? context.t.cm_one_change
                          : context.t.cm_changes(number: '$changes'),
                    ),
                ],
              ),
            ),
            if (onTap != null)
              Icon(
                LucideIcons.chevronRight,
                size: 18,
                color: theme.highlightColor,
              ),
          ],
        ),
      ),
    );
  }
}
