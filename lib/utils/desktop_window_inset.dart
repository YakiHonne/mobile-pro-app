import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The native macOS titlebar remains draggable and holds the window controls.
class DesktopWindowInset extends StatelessWidget {
  const DesktopWindowInset({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || !Platform.isMacOS) return child;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Padding(
        padding: const EdgeInsets.only(top: 28),
        child: MediaQuery.removePadding(
          context: context,
          removeTop: true,
          child: child,
        ),
      ),
    );
  }
}
