import 'package:flutter/material.dart';

/// The sibling desktop's text scale and minimum action dimensions.
ThemeData desktopTheme(ThemeData theme) {
  final text = theme.textTheme;
  TextStyle? size(TextStyle? style, double value) =>
      style?.copyWith(fontSize: value);
  ButtonStyle button(ButtonStyle? style) =>
      (style ?? const ButtonStyle()).copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
        visualDensity: VisualDensity.standard,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      );

  return theme.copyWith(
    textTheme: text.copyWith(
      displayLarge: size(text.displayLarge, 63),
      displayMedium: size(text.displayMedium, 50),
      displaySmall: size(text.displaySmall, 40),
      headlineLarge: size(text.headlineLarge, 35),
      headlineMedium: size(text.headlineMedium, 31),
      headlineSmall: size(text.headlineSmall, 26),
      titleLarge: size(text.titleLarge, 24),
      titleMedium: size(text.titleMedium, 18),
      titleSmall: size(text.titleSmall, 15),
      bodyLarge: size(text.bodyLarge, 18),
      bodyMedium: size(text.bodyMedium, 18),
      bodySmall: size(text.bodySmall, 13),
      labelLarge: size(text.labelLarge, 15),
      labelMedium: size(text.labelMedium, 13),
      labelSmall: size(text.labelSmall, 11),
    ),
    textButtonTheme: TextButtonThemeData(
      style: button(theme.textButtonTheme.style),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: button(theme.elevatedButtonTheme.style),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: button(theme.outlinedButtonTheme.style),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: button(theme.iconButtonTheme.style).copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(44, 44)),
        iconSize: const WidgetStatePropertyAll(22),
      ),
    ),
  );
}
