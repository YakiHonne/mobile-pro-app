import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../utils/theme/glass_settings.dart';
import '../../../utils/utils.dart';
import 'yaki_glass_icon_button.dart';
import 'yaki_glass_title_pill.dart';

/// Floating glass navigation bar for detail screens: a round glass back
/// button, a centered title, and optional glass action buttons.
///
/// Mirrors the app's `HomeAppBar` so pushed screens share the same toolbar
/// height and button tuning.
class YakiGlassNavAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const YakiGlassNavAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.leadingIcon = LucideIcons.chevronLeft,
    this.actions,
    this.titleStyle,
    this.showsTitle = false,
    this.iconColor,
    this.buttonSettings,
    this.toolbarHeight = kToolbarHeight,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;

  /// Icon shown in the leading button. Defaults to a back chevron; pass
  /// `LucideIcons.x` for dismiss/close bars.
  final IconData leadingIcon;

  final List<Widget>? actions;
  final TextStyle? titleStyle;
  final bool showsTitle;

  /// Tint for the back button icon — defaults to the theme's primary dark
  /// colour. Pass `Colors.white` on dark media surfaces.
  final Color? iconColor;

  final LiquidGlassSettings? buttonSettings;
  final double toolbarHeight;

  @override
  Size get preferredSize => Size.fromHeight(toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final settings = buttonSettings ?? GlassSettings.innerAppBar(context);

    return GlassAppBar(
      toolbarHeight: toolbarHeight,
      buttonSettings: settings,
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding / 1.5),
      leading: Padding(
        padding: const EdgeInsets.only(right: kDefaultPadding / 1.5),
        child: YakiGlassIconButton(
          icon: leadingIcon,
          iconColor: iconColor,
          settings: settings,
          onTap: onBack ?? () => Navigator.of(context).pop(),
        ),
      ),
      title: showsTitle
          ? YakiGlassTitlePill(
              title: title,
              subtitle: subtitle,
              style: titleStyle,
            )
          : null,
      // Balance the leading button so the title stays centred.
      actions: [
        const SizedBox(width: kDefaultPadding / 2),
        ...actions ?? const [SizedBox(width: 40)],
      ],
    );
  }
}
