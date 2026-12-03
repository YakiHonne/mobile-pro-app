import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/utils/constants.dart';

void main() {
  test('appVersion matches pubspec.yaml', () {
    final version = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((line) => line.startsWith('version:'))
        .substring('version:'.length)
        .trim();

    expect(appVersion, 'v$version');
  });
}
