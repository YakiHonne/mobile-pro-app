import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/identity_conflict_recovery.dart';
import 'package:yaki_pro/desktop/identity_snapshot_store.dart';

void main() {
  const saved = IdentitySnapshot(
    key: 'saved',
    isExternal: false,
    externalType: null,
    pomegranateSetup: null,
    remoteSigners: null,
  );
  late Map<String, String> values;
  late IdentityConflictRecovery recovery;
  setUp(() async {
    values = {};
    final store = IdentitySnapshotStore(
      read: (k) async => values[k],
      write: (k, v) async => values[k] = v,
    );
    await store.load();
    await store.save(saved);
    values['nostr_key'] = 'old';
    values['nostr_key_is_external'] = 'false';
    values['remote_signers_map'] = 'synthetic-signers';
    recovery = IdentityConflictRecovery(
      read: (k) async => values[k],
      write: (k, v) async => values[k] = v,
      delete: (k) async => values.remove(k),
      validate: (_) {},
    );
  });

  test('keep saved quarantines old records before removing them', () async {
    final before = values[IdentitySnapshotStore.primaryKey];
    await recovery.keepSaved(await recovery.inspect());
    expect(values[IdentitySnapshotStore.primaryKey], before);
    expect(values['nostr_key'], isNull);
    final quarantine =
        jsonDecode(values[IdentityConflictRecovery.quarantineKey]!) as Map;
    expect((quarantine['old'] as Map)['nostr_key'], 'old');
  });

  test(
    'keep old retains saved snapshot and restores selected old signer data',
    () async {
      final before = values[IdentitySnapshotStore.primaryKey];
      await recovery.keepOld(await recovery.inspect());
      expect(values[IdentitySnapshotStore.previousKey], before);
      final store = IdentitySnapshotStore(
        read: (k) async => values[k],
        write: (k, v) async => values[k] = v,
      );
      final loaded = await store.load();
      expect(loaded!.key, 'old');
      expect(loaded.remoteSigners, 'synthetic-signers');
      expect(values['nostr_key'], isNull);
    },
  );

  test('stale observations cannot delete old data', () async {
    final observation = await recovery.inspect();
    values['nostr_key'] = 'newer';
    final before = Map.of(values);
    await expectLater(recovery.keepSaved(observation), throwsStateError);
    expect(values, before);
  });

  test('legacy maps and incomplete old transitions remain blocked', () async {
    values['private_keys_map'] = '{"1":"other"}';
    await expectLater(recovery.inspect(), throwsStateError);
    values.remove('private_keys_map');
    values['identity_transition_v1'] = '{"version":2,"state":"pending"}';
    final observation = await recovery.inspect();
    final before = Map.of(values);
    await expectLater(recovery.keepOld(observation), throwsStateError);
    expect(values, before);
  });

  test('existing quarantine is never replaced', () async {
    values[IdentityConflictRecovery.quarantineKey] = 'previous';
    final observation = await recovery.inspect();
    final before = Map.of(values);
    await expectLater(recovery.keepSaved(observation), throwsStateError);
    expect(values, before);
  });
  for (final applied in [false, true]) {
    for (var failure = 1; failure <= 5; failure++) {
      test(
        'keep old write $failure failure applied=$applied preserves sources',
        () async {
          final oldPrimary = values[IdentitySnapshotStore.primaryKey];
          var writes = 0;
          final failing = IdentityConflictRecovery(
            read: (k) async => values[k],
            write: (k, v) async {
              if (++writes == failure) {
                if (applied) values[k] = v;
                throw StateError('synthetic');
              }
              values[k] = v;
            },
            delete: (k) async => values.remove(k),
            validate: (_) {},
          );
          final observation = await failing.inspect();
          await expectLater(failing.keepOld(observation), throwsStateError);
          expect(values['nostr_key'], 'old');
          expect(
            values[IdentitySnapshotStore.primaryKey] == oldPrimary ||
                values[IdentitySnapshotStore.previousKey] == oldPrimary,
            isTrue,
          );
          await expectLater(failing.keepOld(observation), throwsStateError);
        },
      );
    }
  }
}
