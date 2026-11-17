import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';

import 'secure_storage_errors_test.dart' show FakeSecureStorage;

class ControlledIdentityStorage extends FakeSecureStorage {
  String? failOnKey;
  bool changedBeforeFailure = false;
  bool delayFirstWrite = false;
  int? failAtWrite;
  final started = Completer<void>();
  final release = Completer<void>();
  final operations = <String>[];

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
    operations.add(key);
    if (delayFirstWrite && !started.isCompleted) {
      started.complete();
      await release.future;
    }
    if (key == failOnKey) {
      if (changedBeforeFailure) values[key] = value!;
      throw StateError('synthetic write failure');
    }
    if (operations.length == failAtWrite) {
      if (changedBeforeFailure) values[key] = value!;
      throw StateError('synthetic write failure');
    }
    await super.write(key: key, value: value);
  }
}

class CommitRaceStorage extends FakeSecureStorage {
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
    await super.write(key: key, value: value);
    if (key == 'identity_transition_v1' &&
        (jsonDecode(value!) as Map)['state'] == 'committed') {
      values['nostr_key'] = 'synthetic-concurrent-change';
    }
  }
}

void main() {
  test('a change during commit cannot report identity success', () async {
    final storage = CommitRaceStorage();
    final repository = LocalDatabaseRepository(storage: storage);
    await expectLater(
      repository.persistIdentity(
        key: 'synthetic',
        isExternal: false,
        externalType: null,
        pomegranateSetup: null,
      ),
      throwsA(isA<IdentityTransitionIncomplete>()),
    );
    expect(storage.values['nostr_key'], 'synthetic-concurrent-change');
    await expectLater(repository.setNostrKey('another'), throwsStateError);
    await expectLater(
      LocalDatabaseRepository(storage: storage).verifyIdentityTransition(),
      throwsA(isA<IdentityTransitionIncomplete>()),
    );
  });

  for (final failAt in [1, 2, 3, 4]) {
    for (final changed in [false, true]) {
      test(
        'interruption at write $failAt, applied=$changed is resolved only when coherent',
        () async {
          final storage = ControlledIdentityStorage()
            ..failAtWrite = failAt
            ..changedBeforeFailure = changed;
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
          storage.failAtWrite = null;
          final restarted = LocalDatabaseRepository(storage: storage);
          final key = storage.values['nostr_key'];
          final external = storage.values['nostr_key_is_external'];
          final coherent =
              (key == null && external == null) ||
              (key == 'synthetic' && external == 'false');
          if (coherent) {
            await restarted.recoverPendingIdentityTransition();
            await restarted.verifyIdentityTransition();
          } else {
            await expectLater(
              restarted.recoverPendingIdentityTransition(),
              throwsA(isA<IdentityTransitionIncomplete>()),
            );
          }
          expect(storage.values['nostr_key'], key);
          expect(storage.values['nostr_key_is_external'], external);
        },
      );
    }
  }

  test('identity fields are persisted and verified together', () async {
    final repository = LocalDatabaseRepository(storage: FakeSecureStorage());
    await repository.persistIdentity(
      key: 'synthetic',
      isExternal: true,
      externalType: 'Bunker',
      pomegranateSetup: 'synthetic-setup',
    );
    expect(await repository.getNostrKey(), 'synthetic');
    expect(await repository.getNostrKeyIsExternal(), 'true');
    expect(await repository.getNostrKeyExternalType(), 'Bunker');
    expect(await repository.getPomegranateSetup(), 'synthetic-setup');
  });

  for (final changed in [false, true]) {
    test(
      'partial identity failure blocks subsequent mutations: changed=$changed',
      () async {
        final storage = ControlledIdentityStorage()
          ..failOnKey = 'nostr_key_is_external'
          ..changedBeforeFailure = changed;
        final repository = LocalDatabaseRepository(storage: storage);
        await expectLater(
          repository.persistIdentity(
            key: 'synthetic',
            isExternal: true,
            externalType: 'Bunker',
            pomegranateSetup: null,
          ),
          throwsStateError,
        );
        await expectLater(repository.setNostrKey('second'), throwsStateError);
        expect(await repository.getNostrKey(), 'synthetic');
        expect(
          await repository.getNostrKeyIsExternal(),
          changed ? 'true' : null,
        );
      },
    );
  }

  test(
    'other secure writes do not interleave with an identity update',
    () async {
      final storage = ControlledIdentityStorage()..delayFirstWrite = true;
      final repository = LocalDatabaseRepository(storage: storage);
      final identity = repository.persistIdentity(
        key: 'synthetic',
        isExternal: true,
        externalType: 'Bunker',
        pomegranateSetup: null,
      );
      await storage.started.future;
      final other = repository.setRemoteSigners('synthetic-list');
      storage.release.complete();
      await Future.wait([identity, other]);
      expect(storage.operations, [
        'identity_transition_v1',
        'nostr_key',
        'nostr_key_is_external',
        'nostr_key_external_type',
        'identity_transition_v1',
        'remote_signers_map',
      ]);
    },
  );

  test('restart detects an interrupted identity write', () async {
    final storage = ControlledIdentityStorage()
      ..failOnKey = 'nostr_key_is_external';
    final repository = LocalDatabaseRepository(storage: storage);
    await expectLater(
      repository.persistIdentity(
        key: 'synthetic',
        isExternal: true,
        externalType: 'Bunker',
        pomegranateSetup: null,
      ),
      throwsStateError,
    );
    storage.failOnKey = null;
    final restarted = LocalDatabaseRepository(storage: storage);
    await expectLater(
      restarted.recoverPendingIdentityTransition(),
      throwsA(isA<IdentityTransitionIncomplete>()),
    );
  });

  test('recovery preserves an unchanged previous identity', () async {
    final storage = ControlledIdentityStorage()..failOnKey = 'nostr_key';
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
    storage.failOnKey = null;
    final restarted = LocalDatabaseRepository(storage: storage);
    await restarted.recoverPendingIdentityTransition();
    await restarted.verifyIdentityTransition();
    expect(await restarted.getNostrKey(), isNull);
  });

  test('recovery completes a fully written candidate', () async {
    final storage = ControlledIdentityStorage()..failAtWrite = 4;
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
    storage.failAtWrite = null;
    final restarted = LocalDatabaseRepository(storage: storage);
    await restarted.recoverPendingIdentityTransition();
    await restarted.verifyIdentityTransition();
    expect(await restarted.getNostrKey(), 'synthetic');
  });

  test(
    'stale in-memory identity cannot overwrite an external change',
    () async {
      final storage = FakeSecureStorage();
      final repository = LocalDatabaseRepository(storage: storage);
      await repository.verifyIdentityTransition();
      storage.values['nostr_key'] = 'changed-by-another-client';
      await expectLater(
        repository.persistIdentity(
          key: 'synthetic',
          isExternal: false,
          externalType: null,
          pomegranateSetup: null,
        ),
        throwsA(isA<IdentityTransitionIncomplete>()),
      );
      expect(storage.values['nostr_key'], 'changed-by-another-client');
      await expectLater(repository.setNostrKey('another'), throwsStateError);
    },
  );

  test('remote signer records are verified with the identity', () async {
    final storage = FakeSecureStorage();
    final repository = LocalDatabaseRepository(storage: storage);
    await repository.persistIdentity(
      key: 'synthetic',
      isExternal: true,
      externalType: 'Bunker',
      pomegranateSetup: null,
      remoteSignerData: 'synthetic-remote-record',
    );
    expect(await repository.getRemoteSigners(), 'synthetic-remote-record');
    final restarted = LocalDatabaseRepository(storage: storage);
    await restarted.verifyIdentityTransition();
    storage.values['remote_signers_map'] = 'unexpected-change';
    await expectLater(
      restarted.verifyIdentityTransition(),
      throwsA(isA<IdentityTransitionIncomplete>()),
    );
  });

  test(
    'restart rejects a committed marker with changed identity fields',
    () async {
      final storage = FakeSecureStorage();
      final repository = LocalDatabaseRepository(storage: storage);
      await repository.persistIdentity(
        key: 'synthetic',
        isExternal: true,
        externalType: 'Bunker',
        pomegranateSetup: null,
      );
      final restarted = LocalDatabaseRepository(storage: storage);
      await restarted.verifyIdentityTransition();
      storage.values['nostr_key_is_external'] = 'false';
      await expectLater(
        restarted.verifyIdentityTransition(),
        throwsA(isA<IdentityTransitionIncomplete>()),
      );
    },
  );
}
