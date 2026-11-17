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
        return SingleChildScrollView(
          child: builder(math.max(100, height - 200)),
        );
      },
    );
  }
}
