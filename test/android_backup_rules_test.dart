import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  const allowed = {
    '<include domain="sharedpref" path="FlutterSharedPreferences.xml"/>',
    '<include domain="file" path="."/>',
  };
  List<String> includesOf(String xml) => [
    for (final match in RegExp('<include[^>]*>').allMatches(xml)) match[0]!,
  ];
  String read(String path) =>
      File('android/app/src/main/$path').readAsStringSync();

  test('Android backups never hold the encrypted keys', () {
    final manifest = read('AndroidManifest.xml');
    expect(manifest, contains('fullBackupContent="@xml/backup_rules"'));
    expect(
      manifest,
      contains('dataExtractionRules="@xml/data_extraction_rules"'),
    );

    // An include makes everything that is not listed stay out.
    expect(includesOf(read('res/xml/backup_rules.xml')).toSet(), allowed);
    final rules = read('res/xml/data_extraction_rules.xml');
    for (final section in ['cloud-backup', 'device-transfer']) {
      final body = RegExp(
        '<$section>(.*?)</$section>',
        dotAll: true,
      ).firstMatch(rules)![1]!;
      expect(includesOf(body).toSet(), allowed, reason: section);
    }
  });
}
