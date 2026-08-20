import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../utils/theme/glass_settings.dart';
import '../../../utils/utils.dart';
import '../../widgets/glass/yaki_glass_icon_button.dart';

class SettingsAppBar extends StatelessWidget implements PreferredSizeWidget {
  const SettingsAppBar({super.key});

  static const _toolbarHeight = kToolbarHeight;

  @override
  Size get preferredSize => const Size.fromHeight(_toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GlassAppBar(
      toolbarHeight: _toolbarHeight,
      buttonSettings: GlassSettings.innerAppBar(context),
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding / 1.5),
      leading: Padding(
        padding: const EdgeInsets.only(right: kDefaultPadding / 1.5),
        child: YakiGlassIconButton(
          icon: LucideIcons.chevronLeft,
          settings: GlassSettings.innerAppBar(context),
          onTap: () => Navigator.of(context).pop(),
        ),
      ),
      title: Text(
        context.t.nav_settings,
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      actions: const [SizedBox(width: 40)],
    );
  }
}
