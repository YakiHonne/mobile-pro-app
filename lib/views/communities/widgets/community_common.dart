import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/creator_community.dart';
import '../../../utils/utils.dart';
import '../../widgets/common_thumbnail.dart';

class CommunityAvatar extends StatelessWidget {
  const CommunityAvatar({
    super.key,
    required this.name,
    required this.picture,
    this.size = 46,
  });

  final String name;
  final String picture;
  final double size;

  String get _initials => name
      .trim()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .take(2)
      .map((word) => word.characters.first)
      .join()
      .toUpperCase();

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.28;
    if (picture.isNotEmpty) {
      return SizedBox.square(
        dimension: size,
        child: CommonThumbnail(
          image: picture,
          width: size,
          height: size,
          radius: radius,
          isRound: true,
        ),
      );
    }
    final theme = Theme.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: theme.primaryColor.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: ExcludeSemantics(
        child: Text(
          _initials,
          textScaler: TextScaler.noScaling,
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.primaryColor,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.36,
          ),
        ),
      ),
    );
  }
}

/// A small icon with grey text beside it.
class CommunityDetail extends StatelessWidget {
  const CommunityDetail({
    super.key,
    required this.icon,
    required this.text,
    this.iconColor,
    this.textColor,
  });

  final IconData icon;
  final String text;
  final Color? iconColor;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      spacing: kDefaultPadding / 4,
      children: [
        Icon(icon, size: 12, color: iconColor ?? theme.highlightColor),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: textColor ?? theme.highlightColor,
            ),
          ),
        ),
      ],
    );
  }
}

/// Flat fill: the themed button paints its own glass background otherwise.
ButtonStyle communityPrimaryButtonStyle(BuildContext context) =>
    TextButton.styleFrom(
      backgroundColor: Theme.of(context).primaryColor,
      foregroundColor: kWhite,
      disabledBackgroundColor: Theme.of(context).cardColor,
      disabledForegroundColor: Theme.of(context).highlightColor,
      textStyle: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      shape: const StadiumBorder(),
      backgroundBuilder: (_, _, child) => child!,
    );

String communityMembersLabel(BuildContext context, int count) => count == 1
    ? context.t.cm_one_member
    : context.t.cm_members(number: '$count');

(IconData, String) communityAccessLabel(
  BuildContext context,
  CommunityAccess access,
) => switch (access) {
  CommunityAccess.subscribers => (LucideIcons.crown, context.t.cm_subscribers),
  CommunityAccess.inviteOnly => (LucideIcons.lock, context.t.cm_invite_only),
  CommunityAccess.public => (LucideIcons.globe, context.t.cm_public),
};
