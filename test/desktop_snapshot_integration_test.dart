import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/identity_snapshot_store.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';

import 'secure_storage_errors_test.dart' show FakeSecureStorage;

void main() {
  test(
    'fresh desktop profile stores and reloads one identity snapshot',
    () async {
      final storage = FakeSecureStorage();
      final repo = LocalDatabaseRepository(storage: storage);
      await repo.prepareDesktopSnapshot();
      expect(repo.usesDesktopSnapshot, isTrue);
      await repo.persistIdentity(
        key: 'synthetic',
        isExternal: true,
        externalType: 'Bunker',
        pomegranateSetup: null,
        remoteSignerData: 'synthetic-signer',
      );
      expect(storage.values, contains(IdentitySnapshotStore.primaryKey));
      expect(storage.values, isNot(contains('nostr_key')));
      final restarted = LocalDatabaseRepository(storage: storage);
      await restarted.prepareDesktopSnapshot();
      expect(await restarted.getNostrKey(), 'synthetic');
      expect(await restarted.getNostrKeyIsExternal(), 'true');
      expect(await restarted.getNostrKeyExternalType(), 'Bunker');
      expect(await restarted.getRemoteSigners(), 'synthetic-signer');
      await restarted.persistIdentity(
        key: null,
        isExternal: false,
        externalType: null,
        pomegranateSetup: null,
      );
      final afterLogout = LocalDatabaseRepository(storage: storage);
      await afterLogout.prepareDesktopSnapshot();
      expect(await afterLogout.getNostrKey(), isNull);
      expect(await afterLogout.getRemoteSigners(), 'synthetic-signer');
    },
  );

  test('existing current identity is not migrated', () async {
    final storage = FakeSecureStorage()..values['nostr_key'] = 'synthetic-old';
    final before = Map<String, String>.of(storage.values);
    final repo = LocalDatabaseRepository(storage: storage);
    await repo.prepareDesktopSnapshot();
    expect(repo.usesDesktopSnapshot, isFalse);
    expect(storage.values, before);
  });

  test(
    'missing primary with retained previous snapshot fails closed',
    () async {
      final storage = FakeSecureStorage()
        ..values[IdentitySnapshotStore.previousKey] = 'synthetic-previous';
      final before = Map<String, String>.of(storage.values);
      await expectLater(
        LocalDatabaseRepository(storage: storage).prepareDesktopSnapshot(),
        throwsA(isA<IdentityTransitionIncomplete>()),
      );
      expect(storage.values, before);
    },
  );

  test('conflicting old and snapshot records are preserved', () async {
    final storage = FakeSecureStorage();
    final repo = LocalDatabaseRepository(storage: storage);
    await repo.prepareDesktopSnapshot();
    await repo.persistIdentity(
      key: 'synthetic',
      isExternal: false,
      externalType: null,
      pomegranateSetup: null,
    );
    storage.values['nostr_key'] = 'synthetic-old';
    final before = Map<String, String>.of(storage.values);
    await expectLater(
      LocalDatabaseRepository(storage: storage).prepareDesktopSnapshot(),
      throwsA(isA<IdentityTransitionIncomplete>()),
    );
    await expectLater(
      repo.persistIdentity(
        key: null,
        isExternal: false,
        externalType: null,
        pomegranateSetup: null,
      ),
      throwsA(isA<IdentityTransitionIncomplete>()),
    );
    expect(storage.values, before);
  });

  test(
    'snapshot path prevents direct field writes and retains signers',
    () async {
      final storage = FakeSecureStorage();
      final repo = LocalDatabaseRepository(storage: storage);
      await repo.prepareDesktopSnapshot();
      await repo.persistIdentity(
        key: 'synthetic',
        isExternal: false,
        externalType: null,
        pomegranateSetup: null,
      );
      await expectLater(repo.setNostrKey('other'), throwsStateError);
      await repo.setRemoteSigners('synthetic-signer');
      expect(await repo.getNostrKey(), 'synthetic');
      expect(await repo.getRemoteSigners(), 'synthetic-signer');
    },
  );

  test(
    'changed snapshot fails verification before signer activation',
    () async {
      final storage = FakeSecureStorage();
      final repo = LocalDatabaseRepository(storage: storage);
      await repo.prepareDesktopSnapshot();
      await repo.persistIdentity(
        key: 'synthetic',
        isExternal: false,
        externalType: null,
        pomegranateSetup: null,
      );
      storage.values[IdentitySnapshotStore.primaryKey] = 'external-change';
      await expectLater(repo.verifyPersistedIdentity(), throwsStateError);
      await expectLater(
        repo.persistIdentity(
          key: null,
          isExternal: false,
          externalType: null,
          pomegranateSetup: null,
        ),
        throwsStateError,
      );
      expect(
        storage.values[IdentitySnapshotStore.primaryKey],
        'external-change',
      );
    },
  );
  test(
    'old identity with orphaned snapshot transaction is preserved',
    () async {
      final storage = FakeSecureStorage()
        ..values['nostr_key'] = 'synthetic-old'
        ..values[IdentitySnapshotStore.transactionKey] = 'synthetic-pending';
      final before = Map<String, String>.of(storage.values);
      await expectLater(
        LocalDatabaseRepository(storage: storage).prepareDesktopSnapshot(),
        throwsA(isA<IdentityTransitionIncomplete>()),
      );
      expect(storage.values, before);
    },
  );
}
