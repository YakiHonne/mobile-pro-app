import 'package:flutter/material.dart';

import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';

/// A content-sized list that gains columns when the desktop pane has room.
class SubscriberCardLayout extends StatelessWidget {
  const SubscriberCardLayout({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.padding,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    if (!isDesktopPlatform) {
      return ListView.separated(
        shrinkWrap: true,
        primary: false,
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        itemCount: itemCount,
        separatorBuilder: (_, _) =>
            const SizedBox(height: kDefaultPadding / 2),
        itemBuilder: itemBuilder,
      );
    }
    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = kDefaultPadding / 2;
          final scale = MediaQuery.textScalerOf(context)
              .scale(1)
              .clamp(1.0, 2.0);
          final columns = ((constraints.maxWidth + gap) / (380 * scale + gap))
              .floor()
              .clamp(1, 3);
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (var i = 0; i < itemCount; i++)
                SizedBox(width: width, child: itemBuilder(context, i)),
            ],
          );
        },
      ),
    );
  }
}
