import 'package:flutter/material.dart';

import '../../../utils/utils.dart';

/// Text only: the app's themed button always paints a fill.
class PlainTextButton extends StatelessWidget {
  const PlainTextButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color,
    this.isSmall = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final bool isSmall;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = isSmall
        ? theme.textTheme.labelSmall
        : theme.textTheme.bodyMedium;
    return TextButton(
      onPressed: onPressed,
      style: ButtonStyle(
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: kDefaultPadding / 2),
        ),
        minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        backgroundBuilder: (_, states, child) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            border: states.contains(WidgetState.focused)
                ? Border.all(color: theme.primaryColor)
                : null,
          ),
          child: child,
        ),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: style?.copyWith(color: color),
      ),
    );
  }
}
