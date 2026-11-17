import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/desktop_profile_lease.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';

import 'secure_storage_errors_test.dart' show FakeSecureStorage;

void main() {
  for (final marker in [
    '{',
    '{"version":99,"state":"pending"}',
    '{"version":2,"state":"pending","previous":{},"values":{}}',
  ]) {
    test(
      'malformed or unsupported transition remains intact: $marker',
      () async {
        final storage = FakeSecureStorage()
          ..values['identity_transition_v1'] = marker
          ..values['nostr_key'] = 'synthetic-existing';
        final before = Map<String, String>.of(storage.values);
        final repository = LocalDatabaseRepository(storage: storage);
        await expectLater(
          repository.recoverPendingIdentityTransition(),
          throwsA(isA<IdentityTransitionIncomplete>()),
        );
        expect(storage.values, before);
        await expectLater(
          repository.setNostrKey('synthetic-new'),
          throwsStateError,
        );
        expect(storage.values, before);
      },
    );
  }

  test(
    'unavailable storage during recovery preserves the transition',
    () async {
      final storage = FakeSecureStorage()
        ..values['identity_transition_v1'] = '{"version":2,"state":"pending"}'
        ..failRead = true;
      final before = Map<String, String>.of(storage.values);
      final repository = LocalDatabaseRepository(storage: storage);
      await expectLater(
        repository.recoverPendingIdentityTransition(),
        throwsStateError,
      );
      storage.failRead = false;
      await expectLater(
        repository.setNostrKey('synthetic-new'),
        throwsStateError,
      );
      expect(storage.values, before);
    },
  );

  test(
    'characterization: replacing a held lock permits a second process',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'yaki-a04-lease-',
      );
      final lease = await DesktopProfileLease.acquire(directory);
      try {
        final lock = File('${directory.path}/identity-profile.lock');
        await lock.delete();
        final result = await Process.run('/usr/bin/python3', [
          '-c',
          'import fcntl,sys\nf=open(sys.argv[1],"a")\ntry:\n fcntl.lockf(f, fcntl.LOCK_EX | fcntl.LOCK_NB)\nexcept BlockingIOError:\n sys.exit(7)\nsys.exit(0)',
          lock.path,
        ]);
        // Documents an A03 defect; this is not an acceptance assertion.
        expect(result.exitCode, 0);
      } finally {
        await lease.release();
        await directory.delete(recursive: true);
      }
    },
    skip: !Platform.isMacOS || !File('/usr/bin/python3').existsSync(),
  );
}
