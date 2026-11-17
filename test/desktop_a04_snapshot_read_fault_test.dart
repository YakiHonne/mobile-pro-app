import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/identity_snapshot_store.dart';

void main() {
  const old = IdentitySnapshot(
    key: 'synthetic-old',
    isExternal: false,
    externalType: null,
    pomegranateSetup: null,
    remoteSigners: 'synthetic-retained',
  );
  const next = IdentitySnapshot(
    key: 'synthetic-next',
    isExternal: false,
    externalType: null,
    pomegranateSetup: null,
    remoteSigners: 'synthetic-retained',
  );

  test(
    'each snapshot update read failure latches writes and preserves a recoverable identity',
    () async {
      Future<(Map<String, String>, int)> run(int? failure) async {
        final values = <String, String>{};
        var reads = 0;
        var inject = false;
        final store = IdentitySnapshotStore(
          read: (key) async {
            if (inject && ++reads == failure) {
              throw StateError('synthetic read failure');
            }
            return values[key];
          },
          write: (key, value) async => values[key] = value,
        );
        await store.load();
        await store.save(old);
        final original = values[IdentitySnapshotStore.primaryKey];
        inject = true;
        if (failure == null) {
          await store.save(next);
        } else {
          await expectLater(
            store.save(next),
            throwsStateError,
            reason: 'read $failure',
          );
          await expectLater(
            store.save(next),
            throwsStateError,
            reason: 'latched read $failure',
          );
          final primary = values[IdentitySnapshotStore.primaryKey];
          final previous = values[IdentitySnapshotStore.previousKey];
          expect(
            primary == original || previous == original,
            isTrue,
            reason: 'read $failure',
          );
          inject = false;
          final restarted = IdentitySnapshotStore(
            read: (key) async => values[key],
            write: (key, value) async => values[key] = value,
          );
          IdentitySnapshot? restored;
          var blocked = false;
          try {
            restored = await restarted.load();
          } on StateError {
            blocked = true;
          } on FormatException {
            blocked = true;
          }
          if (blocked) {
            expect(
              values[IdentitySnapshotStore.previousKey],
              original,
              reason: 'read $failure',
            );
          } else {
            expect(
              [old.key, next.key],
              contains(restored?.key),
              reason: 'read $failure',
            );
            expect(restored?.remoteSigners, 'synthetic-retained');
          }
        }
        return (values, reads);
      }

      final (_, reads) = await run(null);
      expect(reads, greaterThan(0));
      for (var position = 1; position <= reads; position++) {
        await run(position);
      }
    },
  );
}
