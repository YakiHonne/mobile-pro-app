import 'dart:async';
import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/event_signer/remote_event_signer.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/repositories/nostr_data_repository.dart';

import 'secure_storage_errors_test.dart' show FakeSecureStorage;

class SyntheticSigner implements RemoteEventSigner {
  SyntheticSigner(this.publicKey);

  @override
  final String publicKey;

  int closes = 0;
  @override
  Future<void> close() async => closes++;

  @override
  String getPublicKey() => publicKey;

  @override
  String toJson() => jsonEncode({'publicKey': publicKey});

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class DelayedStorage extends FakeSecureStorage {
  final started = Completer<void>();
  final release = Completer<void>();
  int writes = 0;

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
    writes++;
    if (writes == 1) {
      started.complete();
      await release.future;
    }
    await super.write(key: key, value: value);
  }
}

void main() {
  test('signer transitions retire only the previous remote instance', () async {
    final repository = NostrDataRepository();
    final first = SyntheticSigner('synthetic');
    final replacement = SyntheticSigner('synthetic');
    currentSigner = first;
    addTearDown(() => currentSigner = null);
    repository.setCurrentSignerState(first);
    expect(repository.ownsRemoteSignerCallback(first), isTrue);
    final revision = repository.signerRevision;
    repository.setCurrentSignerState(first);
    expect(repository.signerRevision, revision);
    expect(first.closes, 0);
    currentSigner = replacement;
    repository.setCurrentSignerState(replacement);
    expect(repository.ownsRemoteSignerCallback(first), isFalse);
    expect(repository.ownsRemoteSignerCallback(replacement), isTrue);
    await Future<void>.delayed(Duration.zero);
    expect(first.closes, 1);
    expect(replacement.closes, 0);
    expect(repository.signerRevision, revision + 1);
    currentSigner = null;
    repository.setCurrentSignerState(null);
    expect(repository.ownsRemoteSignerCallback(replacement), isFalse);
    await Future<void>.delayed(Duration.zero);
    expect(replacement.closes, 1);
  });

  test('concurrent signer additions retain both verified records', () async {
    final storage = DelayedStorage();
    localDatabaseRepository = LocalDatabaseRepository(storage: storage);
    final repository = NostrDataRepository();
    final first = repository.addRemoteSigner(SyntheticSigner('synthetic-one'));
    await storage.started.future;
    final second = repository.addRemoteSigner(SyntheticSigner('synthetic-two'));
    storage.release.complete();
    await Future.wait([first, second]);

    final saved =
        jsonDecode((await localDatabaseRepository.getRemoteSigners())!)
            as List<dynamic>;
    expect(saved.map((value) => jsonDecode(value)['publicKey']), [
      'synthetic-one',
      'synthetic-two',
    ]);
    expect(
      repository.remoteSigners.keys,
      containsAll(['synthetic-one', 'synthetic-two']),
    );
  });

  test(
    'failed signer persistence leaves the in-memory map unchanged',
    () async {
      final storage = FakeSecureStorage()..failWrite = true;
      localDatabaseRepository = LocalDatabaseRepository(storage: storage);
      final repository = NostrDataRepository();
      await expectLater(
        repository.addRemoteSigner(SyntheticSigner('synthetic-one')),
        throwsStateError,
      );
      expect(repository.remoteSigners, isEmpty);
    },
  );
}
