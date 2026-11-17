import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/identity_conflict_recovery.dart';
import 'package:yaki_pro/desktop/identity_snapshot_store.dart';
import 'package:yaki_pro/logic/settings_cubit/identity_storage_failure.dart';
import 'package:yaki_pro/views/startup/identity_storage_failure_screen.dart';

void main() {
  for (final keepOld in [false, true]) {
    testWidgets(
      'explicit conflict choice reopens the selected synthetic identity: old=$keepOld',
      (tester) async {
        final values = <String, String>{};
        IdentitySnapshotStore newStore() => IdentitySnapshotStore(
          read: (key) async => values[key],
          write: (key, value) async => values[key] = value,
        );
        final initial = newStore();
        await initial.load();
        await initial.save(
          const IdentitySnapshot(
            key: 'saved',
            isExternal: false,
            externalType: null,
            pomegranateSetup: null,
            remoteSigners: null,
          ),
        );
        values['nostr_key'] = 'old';
        values['nostr_key_is_external'] = 'false';
        final recovery = IdentityConflictRecovery(
          read: (key) async => values[key],
          write: (key, value) async => values[key] = value,
          delete: (key) async => values.remove(key),
          validate: (_) {},
        );
        final observation = await recovery.inspect();
        await tester.pumpWidget(
          IdentityStorageFailureApp(
            reason: IdentityStorageFailureReason.interruptedUpdate,
            keepSaved: () => recovery.keepSaved(observation),
            keepOld: () => recovery.keepOld(observation),
          ),
        );
        await tester.pumpAndSettle();
        expect(values['nostr_key'], 'old');
        await tester.tap(
          find.text(keepOld ? 'Keep older identity' : 'Keep saved identity'),
        );
        await tester.pumpAndSettle();
        expect((await newStore().load())!.key, keepOld ? 'old' : 'saved');
        expect(values[IdentityConflictRecovery.quarantineKey], isNotNull);
        expect(values['nostr_key'], isNull);
      },
    );
  }
}
