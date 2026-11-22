import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../utils/desktop_platform.dart';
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
    this.desktopEnergyMapper,
  });

  final DateTime? scheduled;
  final bool isPremium;
  final VoidCallback onMedia;
  final VoidCallback onGif;
  final VoidCallback onSchedule;
  final VoidCallback onPremium;
  final Widget? desktopEnergyMapper;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bottomPad = MediaQuery.of(context).padding.bottom;

    final controls = <Widget>[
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
      if (isDesktopPlatform && desktopEnergyMapper != null)
        desktopEnergyMapper!,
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
      if (!isDesktopPlatform) const Spacer(),
      _premiumControl(
        Container(
          decoration: BoxDecoration(
            color: isDesktopPlatform
                ? theme.cardColor
                : (isPremium
                      ? theme.primaryColor.withValues(alpha: 0.08)
                      : theme.cardColor),
            borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            border: Border.all(
              color: isDesktopPlatform
                  ? theme.dividerColor
                  : (isPremium
                        ? theme.primaryColor.withValues(alpha: 0.4)
                        : theme.dividerColor),
              width: isDesktopPlatform ? 0.5 : 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(width: kDefaultPadding / 2),
              if (!isDesktopPlatform)
                AppIcon(
                  FeatureIcons.reward,
                  size: 16,
                  color: isPremium ? theme.primaryColor : theme.highlightColor,
                ),
              const SizedBox(width: kDefaultPadding / 4),
              _premiumLabel(theme),
              if (isDesktopPlatform)
                SizedBox(
                  width: 40,
                  height: 30,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: CupertinoSwitch(
                      value: isPremium,
                      onChanged: (_) => onPremium(),
                      activeTrackColor: theme.primaryColor,
                    ),
                  ),
                )
              else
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
    ];

    return Container(
      color: theme.scaffoldBackgroundColor,
      padding: EdgeInsets.only(
        left: kDefaultPadding / 4,
        right: kDefaultPadding / 2 - 2,
        top: kDefaultPadding / 4 - 3,
        bottom: bottomPad + kDefaultPadding / 4 - 3,
      ),
      child: isDesktopPlatform
          ? LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: constraints.maxWidth),
                  child: IntrinsicWidth(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: controls,
                    ),
                  ),
                ),
              ),
            )
          : Row(children: controls),
    );
  }

  Widget _premiumControl(Widget child) => isDesktopPlatform
      ? Material(
          color: Colors.transparent,
          child: InkWell(
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            onTap: onPremium,
            borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            child: child,
          ),
        )
      : GestureDetector(onTap: onPremium, child: child);

  Widget _premiumLabel(ThemeData theme) => Text(
    isDesktopPlatform
        ? t.note_desktop_paid_note
        : t.note_editor_premium_content,
    style: isDesktopPlatform
        ? theme.textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w500,
            height: 1,
          )
        : theme.textTheme.labelMedium?.copyWith(
            color: isPremium ? theme.primaryColor : theme.highlightColor,
            fontWeight: FontWeight.w600,
          ),
  );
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
