import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/utils/theme/desktop_theme.dart';
import 'package:yaki_pro/utils/theme/no_hover_theme.dart';

void main() {
  test('desktop theme matches sibling typography and button minimums', () {
    final theme = withoutHoverHighlights(desktopTheme(ThemeData()));
    expect(theme.textTheme.labelLarge!.fontSize, 15);
    expect(theme.textTheme.bodyMedium!.fontSize, 18);
    expect(theme.textButtonTheme.style!.minimumSize!.resolve({})!.height, 44);
    expect(
      theme.iconButtonTheme.style!.minimumSize!.resolve({}),
      const Size(44, 44),
    );
    expect(theme.iconButtonTheme.style!.iconSize!.resolve({}), 22);
    expect(
      theme.textButtonTheme.style!.overlayColor!.resolve({WidgetState.pressed}),
      Colors.transparent,
    );
  });
}
