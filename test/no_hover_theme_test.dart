import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/utils/theme/no_hover_theme.dart';

void main() {
  test(
    'hover and press overlays are transparent while focus remains visible',
    () {
      final overlay = noHoverOverlay(Colors.blue);
      expect(overlay.resolve({WidgetState.hovered}), Colors.transparent);
      expect(
        overlay.resolve({WidgetState.hovered, WidgetState.pressed}),
        Colors.transparent,
      );
      expect(
        overlay.resolve({WidgetState.hovered, WidgetState.focused})!.a,
        greaterThan(0),
      );
    },
  );

  test('theme retains existing non-hover overlay states', () {
    final original = WidgetStateProperty.resolveWith<Color?>(
      (states) => states.contains(WidgetState.pressed) ? Colors.red : null,
    );
    final theme = withoutHoverHighlights(
      ThemeData(
        textButtonTheme: TextButtonThemeData(
          style: ButtonStyle(overlayColor: original),
        ),
      ),
    );
    final overlay = theme.textButtonTheme.style!.overlayColor!;
    expect(overlay.resolve({WidgetState.hovered}), Colors.transparent);
    expect(
      overlay.resolve({WidgetState.hovered, WidgetState.pressed}),
      Colors.transparent,
    );
  });
}
