import 'package:flutter/material.dart';
import 'package:responsive_framework/responsive_framework.dart';

export 'package:responsive_framework/responsive_framework.dart';

/// Same breakpoints as the Yaki mobile app, so `largerThan(MOBILE)` means the
/// same thing in both codebases.
const List<Breakpoint> kResponsiveBreakpoints = [
  Breakpoint(start: 0, end: 719, name: MOBILE),
  Breakpoint(start: 720, end: 1023, name: TABLET),
  Breakpoint(start: 1024, end: 1439, name: DESKTOP),
  Breakpoint(start: 1440, end: 1919, name: 'DESKTOP_LARGE'),
  Breakpoint(start: 1920, end: double.infinity, name: '4K'),
];

extension ResponsiveContext on BuildContext {
  bool get isTablet => ResponsiveBreakpoints.of(this).largerThan(MOBILE);
}

/// Centers [child] in a readable column once the screen is wider than a phone.
/// Full-width stretch is what makes a phone layout look broken on a tablet.
///
/// ponytail: one shared column instead of per-screen tablet layouts. Screens
/// that genuinely benefit from the extra width (media grid) skip this and
/// widen their grid instead.
class ReadableColumn extends StatelessWidget {
  const ReadableColumn({
    super.key,
    required this.child,
    this.maxWidth = 720,
    this.background = false,
    this.alignment = Alignment.center,
  });

  final Widget child;
  final double maxWidth;

  /// Bottom sheets must stay anchored to the bottom — centring them would
  /// float the sheet in the middle of the screen.
  final Alignment alignment;

  /// Paint the scaffold colour behind the column. Needed when this wraps a
  /// whole route (nothing else fills the gutters); must stay off for bottom
  /// sheets, which draw on a transparent barrier.
  final bool background;

  @override
  Widget build(BuildContext context) {
    if (!context.isTablet) return child;

    final column = Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );

    if (!background) return column;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: column,
    );
  }
}
