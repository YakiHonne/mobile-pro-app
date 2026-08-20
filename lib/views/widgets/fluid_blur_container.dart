import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../logic/theme_cubit/theme_cubit.dart';

/// Universal glass surface: `ClipRRect` (or `ClipRect`) -> `BackdropFilter` ->
/// `Container`. Use this for every frosted/floating surface instead of
/// hand-rolling the clip+blur+decoration stack.
class FluidContainer extends StatelessWidget {
  const FluidContainer({
    super.key,
    required this.child,
    this.borderRadius = 300.0,
    this.customBorderRadius,
    this.sigma = 16.0,
    this.backgroundAlpha = 0.55,
    this.padding,
    this.height,
    this.width,
    this.showBorder = true,
    this.useClipRect = false,
    this.borderColor,
    this.boxShadow,
  });

  final Widget child;

  /// Corner radius; `300` gives a pill. Ignored when [customBorderRadius] is set.
  final double borderRadius;
  final BorderRadius? customBorderRadius;

  /// Blur intensity: `16` for pills/rows, `20` for large panels (app bar, nav bar, drawer).
  final double sigma;

  /// Fill opacity over `scaffoldBackgroundColor`.
  final double backgroundAlpha;

  final EdgeInsetsGeometry? padding;
  final double? height;
  final double? width;

  final bool showBorder;

  /// Rectangular clip for full-width bars instead of the rounded pill/card clip.
  final bool useClipRect;

  /// Overrides the default `dividerColor` border.
  final Color? borderColor;

  final List<BoxShadow>? boxShadow;

  @override
  Widget build(BuildContext context) {
    final effectiveBR =
        customBorderRadius ?? BorderRadius.circular(borderRadius);

    final isDark = context.read<ThemeCubit>().isDark;
    final effectiveAlpha = isDark
        ? backgroundAlpha
        : (backgroundAlpha + 0.2).clamp(0.0, 1.0);

    final decorated = Container(
      height: height,
      width: width,
      padding: padding,
      decoration: BoxDecoration(
        color: Theme.of(
          context,
        ).scaffoldBackgroundColor.withValues(alpha: effectiveAlpha),
        borderRadius: useClipRect ? null : effectiveBR,
        border: showBorder
            ? Border.all(
                color: borderColor ?? Theme.of(context).dividerColor,
                width: 0.5,
              )
            : null,
        boxShadow: boxShadow,
      ),
      child: child,
    );

    final blurred = BackdropFilter(
      filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
      child: decorated,
    );

    return useClipRect
        ? ClipRect(child: blurred)
        : ClipRRect(borderRadius: effectiveBR, child: blurred);
  }
}
