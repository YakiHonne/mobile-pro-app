import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/subscription_cubit/usage_limit.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class NoteEnergyMapperBanner extends StatelessWidget {
  const NoteEnergyMapperBanner({
    super.key,
    required this.onTap,
    this.compact = false,
  });
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final blocked = isUsageBlocked(kUsageKeyEnergyMapper);
    if (compact) {
      return IconButton(
        tooltip: blocked
            ? t.usage_limit_reached_short
            : t.note_editor_energy_mapper,
        onPressed: blocked ? null : onTap,
        icon: AppIcon(
          LucideIcons.menu,
          size: 22,
          color: theme.primaryColorDark,
        ),
      );
    }
    return GestureDetector(
      onTap: blocked ? null : onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.fromLTRB(
          kDefaultPadding / 2,
          kDefaultPadding / 4,
          kDefaultPadding / 2,
          kDefaultPadding / 2,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding,
          vertical: kDefaultPadding / 2,
        ),
        decoration: BoxDecoration(
          color: blocked
              ? theme.disabledColor.withValues(alpha: 0.08)
              : theme.cardColor,
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          border: Border.all(color: theme.dividerColor, width: 0.5),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AppIcon(
              blocked ? LucideIcons.triangleAlert : LucideIcons.sparkles,
              size: 20,
              color: blocked ? theme.highlightColor : theme.primaryColor,
            ),
            const SizedBox(width: kDefaultPadding / 2),
            if (isDesktopPlatform)
              Flexible(child: _label(theme, blocked))
            else
              _label(theme, blocked),
          ],
        ),
      ),
    );
  }

  Widget _label(ThemeData theme, bool blocked) => Text(
    blocked ? t.usage_limit_reached_short : t.note_editor_energy_mapper,
    style: theme.textTheme.labelLarge?.copyWith(
      color: blocked ? theme.highlightColor : theme.primaryColorDark,
      fontWeight: FontWeight.w500,
    ),
  );
}
