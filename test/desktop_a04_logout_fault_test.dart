import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';

import 'secure_storage_errors_test.dart' show FakeSecureStorage;

class DeleteFaultStorage extends FakeSecureStorage {
  String? failKey;
  bool applyBeforeFailure = false;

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
    if (key == failKey) {
      if (applyBeforeFailure) values.remove(key);
      throw StateError('synthetic delete failure');
    }
    await super.delete(key: key);
  }
}

void main() {
  for (final key in [
    'nostr_key',
    'nostr_key_external_type',
    'pomegranate_setup',
  ]) {
    for (final applied in [false, true]) {
      test('logout deletion of $key fails, applied=$applied', () async {
        final storage = DeleteFaultStorage();
        final repository = LocalDatabaseRepository(storage: storage);
        await repository.persistIdentity(
          key: 'synthetic-identity',
          isExternal: true,
          externalType: 'Bunker',
          pomegranateSetup: 'synthetic-setup',
          remoteSignerData: 'synthetic-retained-signer',
        );
        storage
          ..failKey = key
          ..applyBeforeFailure = applied;
        await expectLater(
          repository.persistIdentity(
            key: null,
            isExternal: false,
            externalType: null,
            pomegranateSetup: null,
          ),
          throwsStateError,
        );
        await expectLater(repository.setNostrKey('second'), throwsStateError);
        final interrupted = Map<String, String>.of(storage.values);
        expect(interrupted['remote_signers_map'], 'synthetic-retained-signer');
        storage.failKey = null;
        final restarted = LocalDatabaseRepository(storage: storage);
        if (key == 'nostr_key' && !applied) {
          await restarted.recoverPendingIdentityTransition();
          await restarted.verifyIdentityTransition();
          expect(storage.values['nostr_key'], 'synthetic-identity');
        } else if (key == 'pomegranate_setup' && applied) {
          await restarted.recoverPendingIdentityTransition();
          await restarted.verifyIdentityTransition();
          expect(storage.values['nostr_key'], isNull);
          expect(
            storage.values['remote_signers_map'],
            'synthetic-retained-signer',
          );
        } else {
          await expectLater(
            restarted.recoverPendingIdentityTransition(),
            throwsA(isA<IdentityTransitionIncomplete>()),
          );
          expect(storage.values, interrupted);
        }
      });
    }
  }
}
