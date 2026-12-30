import 'dart:convert';
import 'dart:io';

import 'package:bip340/bip340.dart' show getPublicKey;
import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/analytics_cubit/analytics_cubit.dart';
import 'package:yaki_pro/logic/bot_utils_loading_progress_cubit/bot_utils_loading_progress_cubit.dart';
import 'package:yaki_pro/logic/media_servers_cubit/media_servers_cubit.dart';
import 'package:yaki_pro/logic/metadata_cubit/metadata_cubit.dart';
import 'package:yaki_pro/logic/settings_cubit/settings_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/logic/unsent_events_cubit/unsent_events_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/models/settings_data.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/repositories/nostr_data_repository.dart';

import 'remote_signer_persistence_test.dart' show SyntheticSigner;
import 'secure_storage_errors_test.dart' show FakeSecureStorage;

class FaultyStorage extends FakeSecureStorage {
  int readFailures = 0;
  final failingWrites = <String>{};
  final failingDeletes = <String>{};

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (readFailures > 0) {
      readFailures--;
      throw PlatformException(code: 'read');
    }
    return super.read(key: key);
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failingWrites.contains(key)) throw PlatformException(code: 'write');
    await super.write(key: key, value: value);
  }

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (failingDeletes.contains(key)) throw PlatformException(code: 'delete');
    await super.delete(key: key);
  }
}

class DamagedRecordStorage extends FakeSecureStorage {
  @override
  Future<Map<String, String>> readAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => throw PlatformException(code: 'damaged');
}

/// The Android plugin with a broken encryption key: the first call reports it,
/// later ones fail only when they have something to encrypt or decrypt.
class BrokenKeyStorage extends FakeSecureStorage {
  bool _reported = false;

  void _use({required bool needsKey}) {
    if (_reported && !needsKey) return;
    _reported = true;
    throw PlatformException(code: 'broken key');
  }

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _use(needsKey: values.containsKey(key));
    return null;
  }

  @override
  Future<Map<String, String>> readAll({
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _use(needsKey: values.isNotEmpty);
    return {};
  }

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => _use(needsKey: true);

  @override
  Future<void> delete({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _use(needsKey: false);
    values.remove(key);
  }
}

class FakeCore implements NostrCore {
  EventSigner? signer;

  @override
  void setSigner(EventSigner? value) => signer = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class FakeNostrRepository extends NostrDataRepository {
  @override
  Future<void> clearData() async {}

  @override
  Future<void> setCurrentUserDraft() async {}
}

mixin Inert {
  Future<void> clear() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class FakeMetadata with Inert implements MetadataCubit {}

class FakeUnsent with Inert implements UnsentEventsCubit {}

class FakeAuth with Inert implements YakiProAuthCubit {}

class FakeSubscription with Inert implements SubscriptionCubit {}

class FakeAnalytics with Inert implements AnalyticsCubit {}

class FakeMediaServers with Inert implements MediaServersCubit {
  @override
  Future<void> loadMediaManager() async {}
}

final privateKey = '1' * 64;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FaultyStorage storage;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode(SettingData().toJson()),
    });
    prefs = await SharedPreferences.getInstance();
    storage = FaultyStorage();
    localDatabaseRepository = LocalDatabaseRepository(
      storage: storage,
      failClosed: false,
    );
    nc = FakeCore();
    nostrRepository = FakeNostrRepository();
    metadataCubit = FakeMetadata();
    unsentEventsCubit = FakeUnsent();
    yakiProAuthCubit = FakeAuth();
    subscriptionCubit = FakeSubscription();
    analyticsCubit = FakeAnalytics();
    mediaServersCubit = FakeMediaServers();
    botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();
    final documents = Directory.systemTemp.createTempSync('yp20');
    addTearDown(() => documents.deleteSync(recursive: true));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => documents.path,
        );
    currentSigner = null;
  });

  Future<SettingsCubit> start() async {
    localDatabaseRepository = LocalDatabaseRepository(
      storage: storage,
      failClosed: false,
    );
    final cubit = SettingsCubit(blockLegacyMigration: false);
    addTearDown(cubit.close);
    await cubit.init();
    return cubit;
  }

  test('startup survives one failed read', () async {
    storage.values['nostr_key'] = privateKey;
    storage.readFailures = 1;
    expect((await start()).key, privateKey);
  });

  test('one failed write does not refuse the next one', () async {
    storage.failingWrites.add('nostr_key');
    await expectLater(
      localDatabaseRepository.setNostrKey(privateKey),
      throwsA(anything),
    );
    storage.failingWrites.clear();
    await localDatabaseRepository.setNostrKey(privateKey);
    expect(storage.values['nostr_key'], privateKey);
  });

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      builder: BotToastInit(),
      navigatorObservers: [BotToastNavigatorObserver()],
      home: Builder(
        builder: (context) {
          gc = context;
          return const SizedBox();
        },
      ),
    ),
  );

  testWidgets('logout signs out for good when the key cannot be deleted', (
    tester,
  ) async {
    await pumpApp(tester);
    storage.values.addAll({
      'nostr_key': privateKey,
      'nostr_key_is_external': 'false',
      'pomegranate_setup': 'fixture',
    });
    final cubit = await start();
    storage.failingDeletes.add('nostr_key');
    Object? error;
    try {
      await cubit.onLogoutTap(onPop: () {});
    } catch (e) {
      error = e;
    }
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(error, isNull);
    expect(storage.values, isNot(contains('pomegranate_setup')));

    storage.failingDeletes.clear();
    expect((await start()).key, isNull);
    expect(storage.values, isNot(contains('nostr_key')));
  });

  test('a login that cannot be saved leaves no account behind', () async {
    final cubit = await start();
    storage.failingWrites.add('nostr_key_is_external');
    await expectLater(
      cubit.addAndChangeKey(privateKey, false),
      throwsA(anything),
    );
    expect(cubit.key, isNull);
    expect(currentSigner, isNull);
    expect(storage.values, isNot(contains('nostr_key')));

    storage.failingWrites.clear();
    await cubit.addAndChangeKey(privateKey, false);
    expect(currentSigner, isNotNull);
    expect((await start()).key, privateKey);
  });

  test('startup reports storage that stays unreadable', () async {
    storage.values['nostr_key'] = privateKey;
    storage.failRead = true;
    await expectLater(start(), throwsA(anything));
    expect(storage.values['nostr_key'], privateKey);

    storage.failRead = false;
    expect((await start()).key, privateKey);
  });

  test('an unfinished removal stays signed out until a new login', () async {
    storage.values['nostr_key'] = privateKey;
    storage.failingDeletes.add('nostr_key');
    await start();
    await expectLater(
      localDatabaseRepository.removePhoneIdentity(),
      throwsA(anything),
    );
    expect((await start()).key, isNull);
    expect((await start()).key, isNull);

    storage.failingDeletes.clear();
    final other = '2' * 64;
    await (await start()).addAndChangeKey(other, false);
    expect((await start()).key, other);
  });

  test('an interrupted save never leaves a key without its records', () async {
    for (final record in ['nostr_key_is_external', 'nostr_key_external_type']) {
      storage.failingWrites
        ..clear()
        ..add(record);
      await expectLater(
        localDatabaseRepository.savePhoneIdentity(
          key: privateKey,
          isExternal: true,
          externalType: 'Bunker',
          pomegranateSetup: null,
        ),
        throwsA(anything),
      );
      expect(storage.values, isNot(contains('nostr_key')));
    }
  });

  test('a legacy account still opens when migration cannot save', () async {
    storage.values['private_keys_map'] = jsonEncode({'fixture': privateKey});
    storage.failingWrites.add('nostr_key');
    expect((await start()).key, privateKey);
    expect(storage.values, contains('private_keys_map'));

    storage.failingWrites.clear();
    expect((await start()).key, privateKey);
    expect(storage.values['nostr_key'], privateKey);
  });

  group('the old key map', () {
    final other = '2' * 64;
    late String map;

    setUp(() {
      map = jsonEncode({'first': privateKey, 'second': other});
      storage.values['private_keys_map'] = map;
    });

    testWidgets('does not sign anyone in again after a logout', (tester) async {
      await pumpApp(tester);
      final cubit = await start();
      expect(cubit.key, privateKey);

      await cubit.onLogoutTap(onPop: () {});
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect((await start()).key, isNull);
      expect((await start()).key, isNull);
      expect(storage.values, {
        'private_keys_map': jsonEncode({'second': other}),
      }, reason: 'other accounts can have their only key in it');
    });

    testWidgets('is ignored too when the logout could not finish', (
      tester,
    ) async {
      await pumpApp(tester);
      final cubit = await start();
      storage.failingDeletes.add('nostr_key');
      await cubit.onLogoutTap(onPop: () {});
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect((await start()).key, isNull);

      storage.failingDeletes.clear();
      expect((await start()).key, isNull);
      expect((await start()).key, isNull);
    });

    Future<void> signOut(WidgetTester tester, SettingsCubit cubit) async {
      await cubit.onLogoutTap(onPop: () {});
      await tester.pumpAndSettle(const Duration(seconds: 5));
    }

    testWidgets('goes away with its last account', (tester) async {
      await pumpApp(tester);
      storage.values['private_keys_map'] = jsonEncode({'0': privateKey});
      await signOut(tester, await start());
      expect(storage.values, isEmpty);
      expect(prefs.getStringList('key_map_removals'), isNull);
    });

    testWidgets('loses every copy of the key and nothing else', (tester) async {
      await pumpApp(tester);
      storage.values
        ..['private_keys_map'] = jsonEncode({
          '0': other,
          '1': privateKey,
          '2': 7,
          '3': 'not a key',
          '4': privateKey,
        })
        ..['nostr_key'] = privateKey;
      await signOut(tester, await start());
      expect(
        storage.values['private_keys_map'],
        jsonEncode({'0': other, '2': 7, '3': 'not a key'}),
      );
    });

    testWidgets('stays whole when another account signs out', (tester) async {
      await pumpApp(tester);
      storage.values['nostr_key'] = '3' * 64;
      await signOut(tester, await start());
      expect(storage.values, {'private_keys_map': map});
    });

    testWidgets('an external signer leaves by its public key', (tester) async {
      await pumpApp(tester);
      storage.values
        ..['private_keys_map'] = jsonEncode({'0': 'a' * 64, '1': other})
        ..['keys_is_external_map'] = jsonEncode({'0': true});
      final cubit = await start();
      expect(cubit.isExternalSignerKey, isTrue);
      await signOut(tester, cubit);
      expect(storage.values['private_keys_map'], jsonEncode({'1': other}));
    });

    testWidgets('disconnecting removes the key too', (tester) async {
      await pumpApp(tester);
      final cubit = await start();
      await cubit.onAllLogout();
      await tester.pumpAndSettle(const Duration(seconds: 5));
      expect(storage.values['private_keys_map'], jsonEncode({'second': other}));
    });

    testWidgets('a refused removal is finished on a later launch', (
      tester,
    ) async {
      await pumpApp(tester);
      final cubit = await start();
      storage.failingWrites.add('private_keys_map');
      await signOut(tester, cubit);
      expect(storage.values, {'private_keys_map': map});
      expect((await start()).key, isNull);
      expect(storage.values, {'private_keys_map': map});

      storage.failingWrites.clear();
      await (await start()).addAndChangeKey('3' * 64, false);
      expect((await start()).key, '3' * 64);
      expect(storage.values['private_keys_map'], jsonEncode({'second': other}));
    });

    testWidgets('damaged, it neither blocks a logout nor is deleted', (
      tester,
    ) async {
      await pumpApp(tester);
      storage.values
        ..['private_keys_map'] = '{broken'
        ..['nostr_key'] = privateKey;
      await signOut(tester, await start());
      expect(storage.values, {'private_keys_map': '{broken'});
      expect((await start()).key, isNull);
      await (await start()).addAndChangeKey(other, false);
      expect((await start()).key, other);
    });

    test('the app closed in the middle of a logout signs nobody in', () async {
      await localDatabaseRepository.planKeyMapRemoval(getPublicKey(privateKey));
      expect((await start()).key, isNull);
      expect(storage.values, {
        'private_keys_map': jsonEncode({'second': other}),
      });
    });

    test('a new login after a logout is kept', () async {
      await start();
      await localDatabaseRepository.removePhoneIdentity();
      final third = '3' * 64;
      await (await start()).addAndChangeKey(third, false);
      expect((await start()).key, third);
    });

    test('still opens an account that never signed out', () async {
      expect(localDatabaseRepository.ignoresKeyMap, isFalse);
      expect((await start()).key, privateKey);
      expect((await start()).key, privateKey);
    });
  });

  test('removing an account also removes its remote signer secret', () async {
    storage.values.addAll({
      'nostr_key': privateKey,
      'remote_signers_map': 'fixture',
      'global_app_wallets': 'kept',
    });
    await localDatabaseRepository.removePhoneIdentity();
    expect(storage.values, {'global_app_wallets': 'kept'});
  });

  test('a wallet list that cannot be read is never overwritten', () async {
    storage.values['global_app_wallets'] = 'fixture';
    storage.failRead = true;
    await expectLater(
      localDatabaseRepository.getNwcWallets('fixture'),
      throwsA(anything),
    );
    expect(storage.values['global_app_wallets'], 'fixture');
  });

  test('unreadable remote signers are reported, not treated as none', () async {
    storage.failRead = true;
    await expectLater(nostrRepository.loadRemoteSigners(), throwsA(anything));
  });

  testWidgets('logout does not write older signer secrets back', (
    tester,
  ) async {
    await pumpApp(tester);
    storage.values.addAll({
      'nostr_key': 'a' * 64,
      'nostr_key_is_external': 'true',
      'nostr_key_external_type': 'Bunker',
      'remote_signers_map': 'fixture',
    });
    final cubit = await start();
    nostrRepository.remoteSigners = {
      'a' * 64: SyntheticSigner('a' * 64),
      'b' * 64: SyntheticSigner('b' * 64),
    };
    await cubit.onLogoutTap(onPop: () {});
    await tester.pumpAndSettle(const Duration(seconds: 5));
    expect(storage.values, isEmpty);
    expect(nostrRepository.remoteSigners, isEmpty);
  });

  test('a remote login stores only its own signer', () async {
    final cubit = await start();
    nostrRepository.remoteSigners = {'b' * 64: SyntheticSigner('b' * 64)};
    await cubit.addAndChangeKey(
      'a' * 64,
      true,
      remoteSigner: SyntheticSigner('a' * 64),
    );
    final stored = jsonDecode(storage.values['remote_signers_map']!) as List;
    expect(stored, hasLength(1));
    expect(stored.single, contains('a' * 64));
    expect((await start()).isExternalSignerKey, isTrue);
  });

  test('Android storage never deletes what it cannot read', () {
    final options = LocalDatabaseRepository().secureStorage.aOptions.toMap();
    expect(options['resetOnError'], 'false');
    expect(options['storageNamespace'], '');
  });

  test('full removal clears every secret and starts a fresh area', () async {
    storage.values.addAll({
      'nostr_key': privateKey,
      'global_app_wallets': 'fixture',
      'private_keys_map': '{}',
    });
    await prefs.setBool('identity_removal_pending', true);
    final fresh = FaultyStorage();
    String? opened;
    final repository = LocalDatabaseRepository(
      storage: storage,
      failClosed: false,
      openFreshStorage: (namespace) {
        opened = namespace;
        return fresh;
      },
    );
    await repository.removeAllPhoneSecrets();
    expect(storage.values, isEmpty);
    expect(opened, isNotNull);
    expect(prefs.getString('secure_storage_namespace'), opened);
    expect(prefs.getBool('identity_removal_pending'), isNull);

    await repository.setNostrKey(privateKey);
    expect(fresh.values['nostr_key'], privateKey);
    expect(storage.values, isEmpty);
  });

  test('a failed full removal is reported and keeps the old area', () async {
    storage.values['nostr_key'] = privateKey;
    for (final fault in [
      () => storage.discardDeleteAll = true,
      () => storage.failRead = true,
    ]) {
      fault();
      await expectLater(
        localDatabaseRepository.removeAllPhoneSecrets(),
        throwsA(anything),
      );
      expect(prefs.getString('secure_storage_namespace'), isNull);
    }
  });

  test('damaged settings do not hide a readable account', () async {
    await prefs.setString('settings', '{broken');
    storage.values['nostr_key'] = privateKey;
    expect((await start()).key, privateKey);
  });

  group('Android with a broken encryption key', () {
    late BrokenKeyStorage broken;
    late FaultyStorage fresh;

    setUp(() {
      broken = BrokenKeyStorage();
      fresh = FaultyStorage();
    });

    Future<SettingsCubit> launch() async {
      localDatabaseRepository = LocalDatabaseRepository(
        storage: broken,
        failClosed: false,
        openFreshStorage: (_) => fresh,
      );
      final cubit = SettingsCubit(blockLegacyMigration: false);
      addTearDown(cubit.close);
      await cubit.init();
      return cubit;
    }

    test('a signed-out user can still sign in', () async {
      final cubit = await launch();
      expect(cubit.key, isNull);
      await cubit.addAndChangeKey(privateKey, false);
      expect(fresh.values['nostr_key'], privateKey);
    });

    for (final record in ['nostr_key', 'global_app_wallets']) {
      test('a stored $record is reported, never dropped', () async {
        broken.values[record] = 'fixture';
        await expectLater(launch(), throwsA(anything));
        expect(broken.values, contains(record));
        expect(prefs.getString('secure_storage_namespace'), isNull);

        await localDatabaseRepository.removeAllPhoneSecrets();
        await localDatabaseRepository.setNostrKey(privateKey);
        expect(fresh.values['nostr_key'], privateKey);
      });
    }

    test('an unfinished sign-out is completed', () async {
      broken.values['nostr_key'] = 'fixture';
      await prefs.setBool('identity_removal_pending', true);
      expect((await launch()).key, isNull);
      expect(broken.values, isEmpty);
      expect(prefs.getString('secure_storage_namespace'), isNotNull);
    });
  });

  test('one damaged Android record does not lock the account', () async {
    storage.values['nostr_key'] = privateKey;
    final damaged = DamagedRecordStorage()..values.addAll(storage.values);
    localDatabaseRepository = LocalDatabaseRepository(
      storage: damaged,
      failClosed: false,
      openFreshStorage: (_) => throw StateError('must not move'),
    );
    final cubit = SettingsCubit(blockLegacyMigration: false);
    addTearDown(cubit.close);
    await cubit.init();
    expect(cubit.key, privateKey);
    expect(damaged.values.keys, ['nostr_key']);
  });
}
