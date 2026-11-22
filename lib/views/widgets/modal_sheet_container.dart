import 'package:flutter/material.dart';

import '../../utils/utils.dart';
import 'adaptive_modal.dart';

/// Standard body for `showModalBottomSheet` — rounded top and a hairline
/// border. Pair it with `backgroundColor: kTransparent` on the sheet.
class ModalSheetContainer extends StatelessWidget {
  const ModalSheetContainer({super.key, required this.child, this.padding});

  final Widget child;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: DesktopModalSurface.contains(context)
          ? null
          : BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              // Uniform: BoxDecoration rejects a per-side border alongside a radius.
              // The bottom edge sits off-screen anyway.
              border: Border.all(color: theme.dividerColor, width: 0.5),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(kDefaultPadding),
              ),
            ),
      padding: padding,
      child: child,
    );
  }
}
