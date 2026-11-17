import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/identity_conflict_recovery.dart';
import 'package:yaki_pro/desktop/identity_current_migration.dart';
import 'package:yaki_pro/desktop/identity_snapshot_store.dart';

void main() {
  late Map<String, String> values;
  setUp(() {
    values = {
      'nostr_key': 'synthetic',
      'nostr_key_is_external': 'true',
      'nostr_key_external_type': 'Bunker',
      'remote_signers_map': '["synthetic-signer"]',
    };
  });
  IdentityCurrentMigration migration({
    Future<void> Function(String, String)? write,
    Future<void> Function(String)? delete,
  }) => IdentityCurrentMigration(
    read: (key) async => values[key],
    write: write ?? (key, value) async => values[key] = value,
    delete: delete ?? (key) async => values.remove(key),
    validate: (snapshot) {
      if (snapshot.key != 'synthetic' ||
          !snapshot.isExternal ||
          snapshot.externalType != 'Bunker') {
        throw StateError('invalid');
      }
    },
  );
  test('explicit migration retains selected identity and signer', () async {
    await migration().migrate();
    final store = IdentitySnapshotStore(
      read: (key) async => values[key],
      write: (key, value) async => values[key] = value,
    );
    final result = await store.load();
    expect(result!.key, 'synthetic');
    expect(result.remoteSigners, '["synthetic-signer"]');
    expect(values['nostr_key'], isNull);
    final quarantine =
        jsonDecode(values[IdentityConflictRecovery.quarantineKey]!) as Map;
    expect((quarantine['old'] as Map)['nostr_key'], 'synthetic');
  });
  test('legacy maps and pending identity markers block migration', () async {
    values['private_keys_map'] = '{"a":"b"}';
    final before = Map.of(values);
    await expectLater(migration().migrate(), throwsStateError);
    expect(values, before);
    values.remove('private_keys_map');
    values['identity_transition_v1'] = '{"version":2,"state":"pending"}';
    final pending = Map.of(values);
    await expectLater(migration().migrate(), throwsStateError);
    expect(values, pending);
  });
  for (final applied in [false, true]) {
    for (var position = 1; position <= 4; position++) {
      test(
        'write $position failure applied=$applied retains old identity',
        () async {
          var count = 0;
          final subject = migration(
            write: (key, value) async {
              if (++count == position) {
                if (applied) values[key] = value;
                throw StateError('synthetic');
              }
              values[key] = value;
            },
          );
          await expectLater(subject.migrate(), throwsStateError);
          expect(values['nostr_key'], 'synthetic');
          expect(values['remote_signers_map'], '["synthetic-signer"]');
          await expectLater(subject.migrate(), throwsStateError);
        },
      );
    }
  }
  for (final applied in [false, true]) {
    test(
      'cleanup failure applied=$applied retains quarantined source',
      () async {
        final subject = migration(
          delete: (key) async {
            if (applied) values.remove(key);
            throw StateError('synthetic');
          },
        );
        await expectLater(subject.migrate(), throwsStateError);
        final data =
            jsonDecode(values[IdentityConflictRecovery.quarantineKey]!) as Map;
        expect((data['old'] as Map)['nostr_key'], 'synthetic');
        expect(values[IdentitySnapshotStore.primaryKey], isNotNull);
      },
    );
  }
}
