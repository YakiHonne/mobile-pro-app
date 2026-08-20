import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../utils/theme/glass_settings.dart';
import '../app_icon.dart';

/// Round liquid-glass icon button — the app's shared glass replacement for
/// `IconButton`.
///
/// Uses its own glass layer so it renders correctly anywhere (app bars,
/// floating overlays, list rows) without a surrounding `LiquidGlassLayer`.
class YakiGlassIconButton extends StatelessWidget {
  const YakiGlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.size = 40,
    this.iconSize = 20,
    this.iconColor,
    this.settings,
    this.enabled = true,
    this.label = '',
  });

  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final LiquidGlassSettings? settings;
  final bool enabled;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlassButton.custom(
      width: size,
      height: size,
      useOwnLayer: true,
      settings: settings ?? GlassSettings.iconButton(context),
      enabled: enabled,
      onTap: onTap,
      label: label,
      child: AppIcon(
        icon,
        size: iconSize,
        color: iconColor ?? theme.primaryColorDark,
      ),
    );
  }
}
