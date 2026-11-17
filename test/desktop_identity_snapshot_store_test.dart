import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/identity_snapshot_store.dart';

void main() {
  const first = IdentitySnapshot(
    key: 'synthetic-a',
    isExternal: false,
    externalType: null,
    pomegranateSetup: null,
    remoteSigners: null,
  );
  const second = IdentitySnapshot(
    key: 'synthetic-b',
    isExternal: true,
    externalType: 'Bunker',
    pomegranateSetup: null,
    remoteSigners: 'fixture',
  );
  late Map<String, String> values;
  late IdentitySnapshotStore store;
  setUp(() {
    values = {};
    store = IdentitySnapshotStore(
      read: (key) async => values[key],
      write: (key, value) async => values[key] = value,
    );
  });

  test('saves verified snapshot and retains the previous value', () async {
    expect(await store.load(), isNull);
    await store.save(first);
    final old = values[IdentitySnapshotStore.primaryKey];
    await store.save(second);
    expect(values[IdentitySnapshotStore.previousKey], old);
    expect((await store.load())!.key, 'synthetic-b');
  });

  test('stale snapshot cannot overwrite another writer', () async {
    await store.load();
    values[IdentitySnapshotStore.primaryKey] = 'changed';
    await expectLater(store.save(first), throwsStateError);
    expect(values[IdentitySnapshotStore.primaryKey], 'changed');
    await expectLater(store.save(first), throwsStateError);
  });

  test('uncertain write blocks later saves until full reload', () async {
    var fail = true;
    store = IdentitySnapshotStore(
      read: (key) async => values[key],
      write: (key, value) async {
        values[key] = value;
        if (fail && key == IdentitySnapshotStore.primaryKey) {
          throw StateError('synthetic failure');
        }
      },
    );
    await store.load();
    await expectLater(store.save(first), throwsStateError);
    fail = false;
    await expectLater(store.save(second), throwsStateError);
    expect((await store.load())!.key, 'synthetic-a');
    await store.save(second);
  });

  test('malformed snapshot is retained and blocks saves', () async {
    values[IdentitySnapshotStore.primaryKey] = '{broken';
    await expectLater(store.load(), throwsFormatException);
    await expectLater(store.save(first), throwsStateError);
    expect(values[IdentitySnapshotStore.primaryKey], '{broken');
  });

  test('invalid candidate is not committed during recovery', () async {
    final base = jsonEncode(first.toJson());
    final candidate = jsonEncode(second.toJson());
    values[IdentitySnapshotStore.primaryKey] = base;
    values[IdentitySnapshotStore.transactionKey] = jsonEncode({
      'version': 1,
      'state': 'pending',
      'base': base,
      'candidate': candidate,
    });
    final before = Map<String, String>.of(values);
    store = IdentitySnapshotStore(
      read: (key) async => values[key],
      write: (key, value) async => values[key] = value,
      validate: (snapshot) {
        if (snapshot.key == 'synthetic-b') throw StateError('invalid identity');
      },
    );
    await expectLater(store.load(), throwsStateError);
    expect(values, before);
  });

  test(
    'explicit restore quarantines corrupt state and restores previous',
    () async {
      await store.load();
      await store.save(first);
      await store.save(second);
      values[IdentitySnapshotStore.primaryKey] = '{corrupt';
      final transaction = values[IdentitySnapshotStore.transactionKey];
      final recovery = await store.inspectPrevious();
      expect(recovery, isNotNull);
      await store.restorePrevious(recovery!);
      final quarantine =
          jsonDecode(values[IdentitySnapshotStore.quarantineKey]!) as Map;
      expect(quarantine['primary'], '{corrupt');
      expect(quarantine['transaction'], transaction);
      expect((await store.load())!.key, 'synthetic-a');
    },
  );

  test('restore refuses a stale observation without changing data', () async {
    await store.load();
    await store.save(first);
    await store.save(second);
    final recovery = (await store.inspectPrevious())!;
    values[IdentitySnapshotStore.primaryKey] = 'changed-by-another-client';
    final before = Map<String, String>.of(values);
    await expectLater(store.restorePrevious(recovery), throwsStateError);
    expect(values, before);
  });

  test(
    'existing different quarantine blocks restore without changes',
    () async {
      await store.load();
      await store.save(first);
      await store.save(second);
      values[IdentitySnapshotStore.primaryKey] = '{corrupt';
      values[IdentitySnapshotStore.quarantineKey] = 'earlier-recovery';
      final recovery = (await store.inspectPrevious())!;
      final before = Map<String, String>.of(values);
      await expectLater(store.restorePrevious(recovery), throwsStateError);
      expect(values, before);
    },
  );

  for (final readKey in [
    IdentitySnapshotStore.primaryKey,
    IdentitySnapshotStore.transactionKey,
    IdentitySnapshotStore.previousKey,
    IdentitySnapshotStore.quarantineKey,
  ]) {
    test('recovery read failure preserves all data: $readKey', () async {
      await store.load();
      await store.save(first);
      await store.save(second);
      values[IdentitySnapshotStore.primaryKey] = '{corrupt';
      final recovery = (await store.inspectPrevious())!;
      final before = Map<String, String>.of(values);
      final failing = IdentitySnapshotStore(
        read: (key) async {
          if (key == readKey) throw StateError('synthetic read failure');
          return values[key];
        },
        write: (key, value) async => values[key] = value,
      );
      await expectLater(failing.restorePrevious(recovery), throwsStateError);
      expect(values, before);
    });
  }

  for (final failAt in [1, 2, 3, 4]) {
    for (final applied in [false, true]) {
      test(
        'recovery write $failAt fails, applied=$applied, preserving source',
        () async {
          await store.load();
          await store.save(first);
          await store.save(second);
          values[IdentitySnapshotStore.primaryKey] = '{corrupt';
          final originalTransaction =
              values[IdentitySnapshotStore.transactionKey];
          var count = 0;
          final failing = IdentitySnapshotStore(
            read: (key) async => values[key],
            write: (key, value) async {
              if (++count == failAt) {
                if (applied) values[key] = value;
                throw StateError('synthetic recovery failure');
              }
              values[key] = value;
            },
          );
          final recovery = (await failing.inspectPrevious())!;
          await expectLater(
            failing.restorePrevious(recovery),
            throwsStateError,
          );
          final quarantine = values[IdentitySnapshotStore.quarantineKey];
          if (quarantine == null) {
            expect(values[IdentitySnapshotStore.primaryKey], '{corrupt');
            expect(
              values[IdentitySnapshotStore.transactionKey],
              originalTransaction,
            );
          } else {
            final saved = jsonDecode(quarantine) as Map;
            expect(saved['primary'], '{corrupt');
            expect(saved['transaction'], originalTransaction);
          }
          expect(values[IdentitySnapshotStore.previousKey], recovery.previous);
        },
      );
    }
  }

  for (final failAt in [1, 2, 3, 4]) {
    for (final applied in [false, true]) {
      test('restart after write $failAt fails, applied=$applied', () async {
        var writes = 0;
        var injecting = false;
        final store = IdentitySnapshotStore(
          read: (key) async => values[key],
          write: (key, value) async {
            if (injecting && ++writes == failAt) {
              if (applied) values[key] = value;
              throw StateError('synthetic write failure');
            }
            values[key] = value;
          },
        );
        await store.load();
        await store.save(first);
        injecting = true;
        await expectLater(store.save(second), throwsStateError);
        injecting = false;
        final restarted = IdentitySnapshotStore(
          read: (key) async => values[key],
          write: (key, value) async => values[key] = value,
        );
        final restored = await restarted.load();
        expect(restored!.key, anyOf('synthetic-a', 'synthetic-b'));
        expect(
          restored.key,
          failAt < 3 || (failAt == 3 && !applied)
              ? 'synthetic-a'
              : 'synthetic-b',
        );
      });
    }
  }

  test(
    'interrupted first transaction preserves marker and blocks recovery',
    () async {
      final store = IdentitySnapshotStore(
        read: (key) async => values[key],
        write: (key, value) async {
          values[key] = value;
          throw StateError('synthetic failure after write');
        },
      );
      await store.load();
      await expectLater(store.save(first), throwsStateError);
      final before = Map<String, String>.of(values);
      final restarted = IdentitySnapshotStore(
        read: (key) async => values[key],
        write: (key, value) async => values[key] = value,
      );
      await expectLater(restarted.load(), throwsStateError);
      expect(values, before);
    },
  );
  test(
    'a first pending update can be completed only by explicit recovery',
    () async {
      final pending = jsonEncode({
        'version': 1,
        'state': 'pending',
        'base': null,
        'candidate': jsonEncode(first.toJson()),
      });
      values[IdentitySnapshotStore.transactionKey] = pending;
      await expectLater(store.load(), throwsStateError);
      final recovery = (await store.inspectPrevious())!;
      expect(recovery.fromPending, isTrue);
      expect(values.containsKey(IdentitySnapshotStore.primaryKey), isFalse);
      await store.restorePrevious(recovery);
      expect((await store.load())!.key, 'synthetic-a');
      final quarantine =
          jsonDecode(values[IdentitySnapshotStore.quarantineKey]!) as Map;
      expect(quarantine['transaction'], pending);
    },
  );
}
