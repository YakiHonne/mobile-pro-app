import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../utils/theme/glass_settings.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class NoteToolbar extends StatelessWidget {
  const NoteToolbar({
    super.key,
    required this.scheduled,
    required this.isPremium,
    required this.onMedia,
    required this.onGif,
    required this.onSchedule,
    required this.onPremium,
  });

  final DateTime? scheduled;
  final bool isPremium;
  final VoidCallback onMedia;
  final VoidCallback onGif;
  final VoidCallback onSchedule;
  final VoidCallback onPremium;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: EdgeInsets.only(
        left: kDefaultPadding / 4,
        right: kDefaultPadding / 2 - 2,
        top: kDefaultPadding / 4 - 3,
        bottom: bottomPad + kDefaultPadding / 4 - 3,
      ),
      child: Row(
        children: [
          _ToolbarIcon(
            icon: FeatureIcons.imageLink,
            onTap: onMedia,
            tooltip: t.note_editor_media,
          ),
          _ToolbarIcon(
            icon: FeatureIcons.download,
            svg: FeatureIcons.gif,
            onTap: onGif,
            tooltip: t.note_editor_gif,
          ),
          IconButton(
            onPressed: onSchedule,
            tooltip: t.note_editor_schedule,
            icon: AppIcon(
              FeatureIcons.calendar,
              size: 22,
              color: scheduled != null
                  ? theme.primaryColor
                  : theme.primaryColorDark,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: onPremium,
            child: Container(
              decoration: BoxDecoration(
                color: isPremium
                    ? theme.primaryColor.withValues(alpha: 0.08)
                    : theme.cardColor,
                borderRadius: BorderRadius.circular(kDefaultPadding / 2),
                border: Border.all(
                  color: isPremium
                      ? theme.primaryColor.withValues(alpha: 0.4)
                      : theme.dividerColor,
                  width: 0.8,
                ),
              ),

              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(width: kDefaultPadding / 2),
                  AppIcon(
                    FeatureIcons.crown,
                    size: 16,
                    color: isPremium
                        ? theme.primaryColor
                        : theme.highlightColor,
                  ),
                  const SizedBox(width: kDefaultPadding / 4),
                  Text(
                    t.note_editor_premium_content,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: isPremium
                          ? theme.primaryColor
                          : theme.highlightColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Transform.scale(
                    scale: 0.7,
                    child: GlassSwitch(
                      value: isPremium,
                      onChanged: (_) => onPremium(),
                      useOwnLayer: true,
                      settings: GlassSettings.glassSwitch(context),
                      activeColor: theme.primaryColor.withValues(alpha: 0.4),
                      width: 65,
                      height: 32,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToolbarIcon extends StatelessWidget {
  const _ToolbarIcon({
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.svg,
  });

  final IconData icon;
  final String? svg;
  final VoidCallback onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: svg != null
          ? SvgPicture.asset(
              svg!,
              width: 22,
              height: 22,
              colorFilter: ColorFilter.mode(
                Theme.of(context).primaryColorDark,
                BlendMode.srcIn,
              ),
            )
          : AppIcon(icon, size: 22, color: Theme.of(context).primaryColorDark),
    );
  }
}
