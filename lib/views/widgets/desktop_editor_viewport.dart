import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../utils/desktop_platform.dart';

/// Gives desktop editors a scrollable fallback when controls exceed pane height.
class DesktopEditorViewport extends StatelessWidget {
  const DesktopEditorViewport({super.key, required this.builder});
  final Widget Function(double? editorHeight) builder;

  @override
  Widget build(BuildContext context) {
    if (!isDesktopPlatform) return builder(null);
    return LayoutBuilder(
      builder: (context, constraints) {
        final height = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : 400.0;
        // Keep the editor and its controls in the pane when there is room,
        // as in the desktop writing view. On short panes, allow the controls
        // to scroll rather than forcing a Column overflow.
        final textScale = MediaQuery.textScalerOf(context).scale(1);
        if (constraints.hasBoundedHeight && height >= 600 * textScale) {
          return builder(null);
        }
        return SingleChildScrollView(
          child: builder(math.max(100, height - 300 * textScale)),
        );
      },
    );
  }
}
