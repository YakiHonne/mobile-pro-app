import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../utils/theme/glass_settings.dart';

/// Glass pill behind app bar titles so they stay legible as content scrolls
/// underneath the transparent bar.
///
/// Shared by [HomeAppBar] and [YakiGlassNavAppBar]. Short titles hug the text;
/// long ones are capped at [maxWidthFactor] of the screen and ellipsize.
class YakiGlassTitlePill extends StatelessWidget {
  const YakiGlassTitlePill({
    super.key,
    required this.title,
    this.style,
    this.maxWidthFactor = 0.6,
    this.glass = true,
  });

  final String title;
  final TextStyle? style;

  /// Maximum pill width as a fraction of the screen width.
  final double maxWidthFactor;

  /// When false, the glass pill background is skipped and the title keeps
  /// legibility via a soft text shadow instead.
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final baseStyle =
        style ??
        theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700);

    final text = Text(
      title,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: glass
          ? baseStyle
          : baseStyle?.copyWith(
              shadows: const [
                Shadow(
                  color: Colors.black26,
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * maxWidthFactor,
      ),
      child: glass
          ? AdaptiveGlass(
              useOwnLayer: true,
              quality: GlassQuality.premium,
              settings: GlassSettings.titleHighlight(context),
              shape: const LiquidRoundedRectangle(borderRadius: 18),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 5,
                ),
                child: text,
              ),
            )
          : Center(child: text),
    );
  }
}
