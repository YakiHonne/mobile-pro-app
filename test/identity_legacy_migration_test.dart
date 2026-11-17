import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/identity_legacy_migration.dart';
import 'package:yaki_pro/desktop/identity_snapshot_store.dart';

void main() {
  late Map<String, String> values;
  setUp(
    () => values = {
      'private_keys_map': '{"first":"synthetic-a","second":"synthetic-b"}',
      'keys_is_private_map': '{"first":true,"second":true}',
      'keys_is_external_map': '{"first":false,"second":false}',
      'remote_signers_map': '[]',
    },
  );
  IdentityLegacyMigration fixture() => IdentityLegacyMigration(
    read: (k) async => values[k],
    write: (k, v) async => values[k] = v,
    delete: (k) async => values.remove(k),
    validate: (s) {
      if (s.key != 'synthetic-a') throw StateError('invalid');
    },
  );
  test('migrates first identity and quarantines all legacy accounts', () async {
    final original = values['private_keys_map'];
    await fixture().migrate();
    final store = IdentitySnapshotStore(
      read: (k) async => values[k],
      write: (k, v) async => values[k] = v,
    );
    expect((await store.load())!.key, 'synthetic-a');
    final quarantine =
        jsonDecode(values[IdentityLegacyMigration.quarantineKey]!) as Map;
    expect((quarantine['legacy'] as Map)['private_keys_map'], original);
    expect(values['private_keys_map'], isNull);
  });
  test('coexisting current records block migration without changes', () async {
    values['nostr_key'] = 'current';
    final before = Map.of(values);
    await expectLater(fixture().migrate(), throwsStateError);
    expect(values, before);
  });
  test('malformed metadata is not discarded', () async {
    values['keys_is_external_map'] = '{"first":"bad"}';
    final before = Map.of(values);
    await expectLater(fixture().migrate(), throwsFormatException);
    expect(values, before);
  });
  test('google setup is not guessed', () async {
    values['keys_is_external_map'] = '{"first":true}';
    values['external_keys_map'] = '{"first":"Google"}';
    final before = Map.of(values);
    await expectLater(fixture().migrate(), throwsStateError);
    expect(values, before);
  });
  for (final applied in [false, true]) {
    for (var position = 1; position <= 4; position++) {
      test(
        'write $position failure applied=$applied keeps legacy data',
        () async {
          final original = Map.of(values);
          var count = 0;
          final subject = IdentityLegacyMigration(
            read: (key) async => values[key],
            write: (key, value) async {
              if (++count == position) {
                if (applied) values[key] = value;
                throw StateError('synthetic');
              }
              values[key] = value;
            },
            delete: (key) async => values.remove(key),
            validate: (_) {},
          );
          await expectLater(subject.migrate(), throwsStateError);
          for (final key in IdentityLegacyMigration.legacyKeys) {
            expect(values[key], original[key]);
          }
          await expectLater(subject.migrate(), throwsStateError);
        },
      );
    }
    test(
      'delete failure applied=$applied retains quarantined legacy data',
      () async {
        final original = values['private_keys_map'];
        final subject = IdentityLegacyMigration(
          read: (key) async => values[key],
          write: (key, value) async => values[key] = value,
          delete: (key) async {
            if (applied) values.remove(key);
            throw StateError('synthetic');
          },
          validate: (_) {},
        );
        await expectLater(subject.migrate(), throwsStateError);
        final quarantine =
            jsonDecode(values[IdentityLegacyMigration.quarantineKey]!) as Map;
        expect((quarantine['legacy'] as Map)['private_keys_map'], original);
        expect(values[IdentitySnapshotStore.primaryKey], isNotNull);
      },
    );
  }
}
