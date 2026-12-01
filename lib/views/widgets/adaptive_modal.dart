import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../utils/desktop_platform.dart';

/// Presents the existing bottom sheet on mobile and a centered card on desktop.
Future<T?> showAdaptiveModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool useRootNavigator = false,
  bool useSafeArea = false,
  bool isDismissible = true,
  bool enableDrag = true,
  Color? backgroundColor,
  double? elevation,
  ShapeBorder? shape,
  double dialogWidth = 560,
  double? dialogHeight,
}) {
  if (!isDesktopPlatform) {
    return showModalBottomSheet<T>(
      context: context,
      builder: builder,
      isScrollControlled: isScrollControlled,
      useRootNavigator: useRootNavigator,
      useSafeArea: useSafeArea,
      isDismissible: isDismissible,
      enableDrag: enableDrag,
      backgroundColor: backgroundColor,
      elevation: elevation,
      shape: shape,
    );
  }

  BuildContext? dialogContext;
  bool onEscape(KeyEvent event) {
    final ctx = dialogContext;
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        ctx == null ||
        !ctx.mounted ||
        ModalRoute.of(ctx)?.isCurrent != true) {
      return false;
    }
    // Respect PopScope, including operations that temporarily prevent closing.
    Navigator.of(ctx).maybePop();
    return true;
  }

  if (isDismissible) HardwareKeyboard.instance.addHandler(onEscape);
  return showDialog<T>(
    context: context,
    useRootNavigator: useRootNavigator,
    barrierDismissible: isDismissible,
    builder: (context) {
      dialogContext = context;
      final color =
          backgroundColor == null || backgroundColor == Colors.transparent
          ? Theme.of(context).scaffoldBackgroundColor
          : backgroundColor;
      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(16),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: dialogWidth,
            maxHeight: dialogHeight ?? 720,
            minHeight: dialogHeight ?? 0,
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Theme.of(context).dividerColor,
                width: .5,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: ColoredBox(
                color: color,
                child: DesktopModalSurface(child: Builder(builder: builder)),
              ),
            ),
          ),
        ),
      );
    },
  ).whenComplete(() {
    if (isDismissible) HardwareKeyboard.instance.removeHandler(onEscape);
  });
}

/// Marks the desktop dialog surface so sheet bodies can avoid drawing a second one.
class DesktopModalSurface extends InheritedWidget {
  const DesktopModalSurface({super.key, required super.child});

  static bool contains(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DesktopModalSurface>() != null;

  @override
  bool updateShouldNotify(DesktopModalSurface oldWidget) => false;
}
