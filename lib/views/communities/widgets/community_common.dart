import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/creator_community.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/theme/glass_settings.dart';
import '../../../utils/utils.dart';
import '../../widgets/common_thumbnail.dart';

/// The list stays in reach next to the desktop pane, so a page of a deleted
/// community can be left under another one.
void removeCoveredPage(BuildContext context) {
  final route = ModalRoute.of(context);
  if (isDesktopPlatform &&
      route != null &&
      route.isActive &&
      !route.isCurrent) {
    Navigator.of(context).removeRoute(route);
  }
}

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

/// The kind of community with its size, then its relay.
List<Widget> communityDetails(
  BuildContext context,
  CreatorCommunity community,
) {
  final access = community.access;
  final count = community.membersCount;
  final label = access == null ? null : communityAccessLabel(context, access);
  return [
    if (label != null)
      CommunityDetail(
        icon: label.$1,
        iconColor: access == CommunityAccess.subscribers
            ? Theme.of(context).primaryColor
            : null,
        text: [
          label.$2,
          if (count != null) communityMembersLabel(context, count),
        ].join(' · '),
      ),
    CommunityDetail(icon: LucideIcons.server, text: community.groupId.host),
  ];
}

/// [seconds] since 1970. The year only shows when it is another one.
String communityDate(BuildContext context, int seconds) {
  final date = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
  final locale = Localizations.localeOf(context).toString();
  return (date.year == DateTime.now().year
          ? DateFormat.MMMd(locale)
          : DateFormat.yMMMd(locale))
      .format(date);
}

const kCommunityLockedOpacity = 0.4;
const kCommunityRowPadding = EdgeInsets.symmetric(horizontal: 14, vertical: 12);

class CommunitySectionLabel extends StatelessWidget {
  const CommunitySectionLabel(
    this.label, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(6, 16, 6, 8),
  });

  final String label;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Text(
      label.toUpperCase(),
      style: Theme.of(context).textTheme.labelSmall?.copyWith(
        color: Theme.of(context).highlightColor,
        letterSpacing: 0.8,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}

BoxDecoration communityRowsDecoration(
  BuildContext context, {
  bool isFilled = false,
}) => BoxDecoration(
  color: isFilled ? Theme.of(context).cardColor : null,
  borderRadius: BorderRadius.circular(isFilled ? 16 : 14),
  border: Border.all(color: Theme.of(context).dividerColor, width: 0.5),
);

Widget communityRowDivider(BuildContext context) =>
    Divider(height: 1, thickness: 0.5, color: Theme.of(context).dividerColor);

class CommunityRows extends StatelessWidget {
  const CommunityRows({
    super.key,
    required this.children,
    this.isFilled = false,
  });

  final List<Widget> children;
  final bool isFilled;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: communityRowsDecoration(context, isFilled: isFilled),
    // Keeps the press effect of a row above the fill and inside the corners.
    child: Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(isFilled ? 16 : 14),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) communityRowDivider(context),
            child,
          ],
        ],
      ),
    ),
  );
}

class CommunityRowText extends StatelessWidget {
  const CommunityRowText({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final subtitle = this.subtitle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
        if (subtitle != null)
          Text(
            subtitle,
            style: theme.textTheme.labelMedium?.copyWith(
              fontSize: 13,
              color: theme.highlightColor,
            ),
          ),
      ],
    );
  }
}

/// Without [onChanged] it is shown but locked.
class CommunitySwitch extends StatelessWidget {
  const CommunitySwitch({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final toggle = GlassSwitch(
      value: value,
      onChanged: onChanged ?? (_) {},
      useOwnLayer: true,
      settings: GlassSettings.glassSwitch(context),
      activeColor: Theme.of(context).primaryColor,
      semanticLabel: label,
    );
    if (onChanged != null) return toggle;
    // The switch itself cannot tell a screen reader that it is locked.
    return Semantics(
      label: label,
      toggled: value,
      enabled: false,
      excludeSemantics: true,
      child: IgnorePointer(
        child: Opacity(opacity: kCommunityLockedOpacity, child: toggle),
      ),
    );
  }
}

/// One of several choices, as a card with a radio button.
class CommunityOption extends StatelessWidget {
  const CommunityOption({
    super.key,
    required this.isSelected,
    required this.onTap,
    required this.child,
    this.isLocked = false,
  });

  final bool isSelected;

  /// Cannot be chosen; the card says why, and [onTap] can help.
  final bool isLocked;
  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final radius = BorderRadius.circular(16);
    return Semantics(
      inMutuallyExclusiveGroup: !isLocked,
      checked: isLocked ? null : isSelected,
      button: isLocked && onTap != null ? true : null,
      enabled: onTap != null,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: radius,
            border: Border.all(
              color: isSelected ? theme.primaryColor : theme.dividerColor,
              width: isSelected ? 1 : 0.5,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 11,
            children: [
              Icon(
                isLocked
                    ? LucideIcons.lock
                    : isSelected
                    ? LucideIcons.circleDot
                    : LucideIcons.circle,
                size: 20,
                color: isSelected ? theme.primaryColor : theme.highlightColor,
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// Something could not be loaded, with a way to try again.
class CommunityRetryCard extends StatelessWidget {
  const CommunityRetryCard({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.only(start: kDefaultPadding / 1.5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 1.25),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Row(
        spacing: kDefaultPadding / 2.5,
        children: [
          Icon(LucideIcons.wifiOff, size: 16, color: theme.highlightColor),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: kDefaultPadding / 2,
              ),
              child: Text(
                message,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ),
          ),
          Flexible(
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: theme.primaryColor,
                backgroundColor: kTransparent,
                disabledBackgroundColor: kTransparent,
                disabledForegroundColor: theme.highlightColor,
                backgroundBuilder: (_, _, child) => child!,
              ),
              onPressed: onRetry,
              child: Text(context.t.checkout_retry),
            ),
          ),
        ],
      ),
    );
  }
}
