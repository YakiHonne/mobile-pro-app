import 'package:flutter/material.dart';

import '../../../utils/utils.dart';
import '../../../utils/desktop_platform.dart';
import '../../widgets/modal_sheet_container.dart';

class AiSheetSpace extends InheritedWidget {
  const AiSheetSpace({super.key, required this.height, required super.child});
  final double height;
  static double heightOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AiSheetSpace>()?.height ??
      MediaQuery.sizeOf(context).height;
  @override
  bool updateShouldNotify(AiSheetSpace oldWidget) => height != oldWidget.height;
}

Widget aiShell({
  required BuildContext context,
  required ThemeData theme,
  required List<Widget> children,
}) {
  final media = MediaQuery.of(context);
  // The sheet sits above the keyboard rather than behind it: without this the
  // input bar is the first thing the keyboard covers.
  return LayoutBuilder(
    builder: (context, constraints) {
      final availableHeight = isDesktopPlatform && constraints.hasBoundedHeight
          ? constraints.maxHeight
          : media.size.height;
      final inset = media.viewInsets.bottom.clamp(0.0, availableHeight);
      return ReadableColumn(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: inset),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: (availableHeight * 0.92 - inset).clamp(
                0.0,
                double.infinity,
              ),
            ),
            child: AiSheetSpace(
              height: (availableHeight * 0.92 - inset).clamp(
                0.0,
                double.infinity,
              ),
              child: ModalSheetContainer(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: children,
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
