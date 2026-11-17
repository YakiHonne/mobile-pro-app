import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/desktop/identity_snapshot_store.dart';
import 'package:yaki_pro/logic/settings_cubit/identity_storage_failure.dart';
import 'package:yaki_pro/logic/settings_cubit/settings_cubit.dart';
import 'package:yaki_pro/models/settings_data.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';

import 'secure_storage_errors_test.dart' show FakeSecureStorage;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('startup explicitly restores a validated previous snapshot', () async {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode(SettingData().toJson()),
    });
    prefs = await SharedPreferences.getInstance();
    final storage = FakeSecureStorage();
    final original = LocalDatabaseRepository(storage: storage);
    await original.prepareDesktopSnapshot();
    await original.persistIdentity(
      key: 'a' * 64,
      isExternal: true,
      externalType: 'Bunker',
      pomegranateSetup: null,
    );
    await original.persistIdentity(
      key: 'b' * 64,
      isExternal: true,
      externalType: 'Bunker',
      pomegranateSetup: null,
    );
    storage.values[IdentitySnapshotStore.primaryKey] = '{corrupt';
    localDatabaseRepository = LocalDatabaseRepository(storage: storage);
    final failedSettings = SettingsCubit(blockLegacyMigration: true);
    await expectLater(failedSettings.init(), throwsStateError);
    final recovery = await localDatabaseRepository.inspectSnapshotRecovery();
    expect(recovery, isNotNull);
    await localDatabaseRepository.restoreSnapshotPrevious(recovery!);
    await failedSettings.close();
    localDatabaseRepository = LocalDatabaseRepository(storage: storage);
    final restoredSettings = SettingsCubit(blockLegacyMigration: true);
    await restoredSettings.init();
    expect(restoredSettings.key, 'a' * 64);
    expect(storage.values[IdentitySnapshotStore.quarantineKey], isNotNull);
    await restoredSettings.close();
  });

  test(
    'startup validates a pending snapshot before changing its marker',
    () async {
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode(SettingData().toJson()),
      });
      prefs = await SharedPreferences.getInstance();
      final base = jsonEncode(
        const IdentitySnapshot(
          key: null,
          isExternal: false,
          externalType: null,
          pomegranateSetup: null,
          remoteSigners: null,
        ).toJson(),
      );
      final candidate = jsonEncode(
        const IdentitySnapshot(
          key: 'bad-key',
          isExternal: true,
          externalType: 'Bunker',
          pomegranateSetup: null,
          remoteSigners: null,
        ).toJson(),
      );
      final storage = FakeSecureStorage()
        ..values[IdentitySnapshotStore.primaryKey] = base
        ..values[IdentitySnapshotStore.transactionKey] = jsonEncode({
          'version': 1,
          'state': 'pending',
          'base': base,
          'candidate': candidate,
        });
      final before = Map<String, String>.of(storage.values);
      localDatabaseRepository = LocalDatabaseRepository(storage: storage);
      final settings = SettingsCubit(blockLegacyMigration: true);
      await expectLater(
        settings.init(),
        throwsA(isA<IdentityStorageFailure>()),
      );
      expect(storage.values, before);
      await settings.close();
    },
  );

  test('desktop settings restores an identity from a fresh snapshot', () async {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode(SettingData().toJson()),
    });
    prefs = await SharedPreferences.getInstance();
    final storage = FakeSecureStorage();
    final initial = LocalDatabaseRepository(storage: storage);
    await initial.prepareDesktopSnapshot();
    await initial.persistIdentity(
      key: 'a' * 64,
      isExternal: true,
      externalType: 'Bunker',
      pomegranateSetup: null,
    );
    localDatabaseRepository = LocalDatabaseRepository(storage: storage);
    final settings = SettingsCubit(blockLegacyMigration: true);
    await settings.init();
    expect(settings.key, 'a' * 64);
    expect(settings.isExternalSignerKey, isTrue);
    await settings.close();
  });

  test('desktop startup preserves and blocks a legacy account map', () async {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode(SettingData().toJson()),
    });
    prefs = await SharedPreferences.getInstance();
    final storage = FakeSecureStorage();
    localDatabaseRepository = LocalDatabaseRepository(storage: storage);
    await localDatabaseRepository.setKeysMap(
      jsonEncode({'synthetic': 'fixture'}),
    );
    final original = Map<String, String>.of(storage.values);
    final settings = SettingsCubit(blockLegacyMigration: true);

    await expectLater(
      settings.init(),
      throwsA(
        isA<IdentityStorageFailure>().having(
          (error) => error.reason,
          'reason',
          IdentityStorageFailureReason.legacyMigrationBlocked,
        ),
      ),
    );
    expect(storage.values, original);
    expect(settings.key, isNull);
    await settings.close();
  });

  test('missing preferences cannot hide an existing identity', () async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    final storage = FakeSecureStorage();
    localDatabaseRepository = LocalDatabaseRepository(storage: storage);
    await localDatabaseRepository.setNostrKey('synthetic');
    final settings = SettingsCubit(blockLegacyMigration: true);

    await expectLater(settings.init(), throwsA(isA<IdentityStorageFailure>()));
    expect(await localDatabaseRepository.getNostrKey(), 'synthetic');
    await settings.close();
  });

  test(
    'mobile identity initialization does not write a desktop marker',
    () async {
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode(SettingData().toJson()),
      });
      prefs = await SharedPreferences.getInstance();
      final storage = FakeSecureStorage();
      localDatabaseRepository = LocalDatabaseRepository(storage: storage);
      await localDatabaseRepository.setKeysMap(
        jsonEncode({'synthetic': 'fixture'}),
      );
      final settings = SettingsCubit(blockLegacyMigration: false);
      await settings.init();
      expect(settings.key, 'fixture');
      expect(storage.values, isNot(contains('identity_transition_v1')));
      await settings.close();
    },
  );

  test(
    'desktop startup blocks unresolved current and legacy identities',
    () async {
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode(SettingData().toJson()),
      });
      prefs = await SharedPreferences.getInstance();
      final storage = FakeSecureStorage();
      localDatabaseRepository = LocalDatabaseRepository(storage: storage);
      await localDatabaseRepository.setNostrKey('synthetic-current');
      await localDatabaseRepository.setKeysMap(
        jsonEncode({'synthetic': 'legacy'}),
      );
      final original = Map<String, String>.of(storage.values);
      final settings = SettingsCubit(blockLegacyMigration: true);
      await expectLater(
        settings.init(),
        throwsA(
          isA<IdentityStorageFailure>().having(
            (error) => error.reason,
            'reason',
            IdentityStorageFailureReason.legacyMigrationBlocked,
          ),
        ),
      );
      expect(storage.values, original);
      expect(settings.key, isNull);
      await settings.close();
    },
  );

  test('desktop rejects an unknown external signer type', () async {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode(SettingData().toJson()),
    });
    prefs = await SharedPreferences.getInstance();
    final storage = FakeSecureStorage();
    localDatabaseRepository = LocalDatabaseRepository(storage: storage);
    await localDatabaseRepository.setNostrKey('a' * 64);
    await localDatabaseRepository.setNostrKeyIsExternal(true);
    await localDatabaseRepository.setNostrKeyExternalType('unknown');
    final before = Map<String, String>.of(storage.values);
    final settings = SettingsCubit(blockLegacyMigration: true);
    await expectLater(settings.init(), throwsA(isA<IdentityStorageFailure>()));
    expect(storage.values, before);
    expect(settings.key, isNull);
    await settings.close();
  });

  test(
    'legacy conflict is checked before attempting pending recovery',
    () async {
      SharedPreferences.setMockInitialValues({
        'settings': jsonEncode(SettingData().toJson()),
      });
      prefs = await SharedPreferences.getInstance();
      final storage = FakeSecureStorage()
        ..failWrite = true
        ..changeBeforeFailure = true;
      final repository = LocalDatabaseRepository(storage: storage);
      await expectLater(
        repository.persistIdentity(
          key: 'synthetic',
          isExternal: false,
          externalType: null,
          pomegranateSetup: null,
        ),
        throwsStateError,
      );
      storage.failWrite = false;
      storage.values['private_keys_map'] = jsonEncode({'synthetic': 'legacy'});
      final original = Map<String, String>.of(storage.values);
      localDatabaseRepository = LocalDatabaseRepository(storage: storage);
      final settings = SettingsCubit(blockLegacyMigration: true);
      await expectLater(
        settings.init(),
        throwsA(
          isA<IdentityStorageFailure>().having(
            (error) => error.reason,
            'reason',
            IdentityStorageFailureReason.legacyMigrationBlocked,
          ),
        ),
      );
      expect(storage.values, original);
      await settings.close();
    },
  );

  test(
    'missing preferences and unavailable secure store do not look empty',
    () async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      final storage = FakeSecureStorage()..failRead = true;
      localDatabaseRepository = LocalDatabaseRepository(storage: storage);
      final settings = SettingsCubit(blockLegacyMigration: true);
      await expectLater(settings.init(), throwsStateError);
      await settings.close();
    },
  );
}
