import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class YakiGlassTextButton extends StatelessWidget {
  const YakiGlassTextButton({
    super.key,
    required this.label,
    required this.onTap,
    this.height = 36,
    this.padding = const EdgeInsets.symmetric(horizontal: 14),
    this.textColor,
    this.fontWeight = FontWeight.w600,
    this.settings,
    this.enabled = true,
    this.prominent = false,
  });

  final String label;
  final VoidCallback onTap;
  final double height;
  final EdgeInsetsGeometry padding;
  final Color? textColor;
  final FontWeight fontWeight;
  final LiquidGlassSettings? settings;
  final bool enabled;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(padding: padding),
      child: Padding(
        padding: padding,
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            fontWeight: fontWeight,
            color:
                textColor ??
                (prominent ? Colors.white : theme.primaryColorDark),
          ),
        ),
      ),
    );
  }
}
