import 'dart:convert';

import 'identity_conflict_recovery.dart';
import 'identity_snapshot_store.dart';

/// Opt-in migration primitive for synthetic validation. Not connected to startup.
/// The caller must hold the profile lock and provide full identity validation.
class IdentityCurrentMigration {
  IdentityCurrentMigration({
    required this.read,
    required this.write,
    required this.delete,
    required this.validate,
  });

  final Future<String?> Function(String) read;
  final Future<void> Function(String, String) write;
  final Future<void> Function(String) delete;
  final void Function(IdentitySnapshot) validate;
  bool _attempted = false;

  Future<void> migrate() async {
    if (_attempted) throw StateError('Identity migration requires restart');
    _attempted = true;
    for (final key in [
      'private_keys_map',
      'keys_is_private_map',
      'keys_is_external_map',
      'external_keys_map',
    ]) {
      final value = await read(key);
      if (value != null) {
        final decoded = jsonDecode(value);
        if (decoded is! Map || decoded.isNotEmpty) {
          throw StateError('Legacy maps require separate recovery');
        }
      }
    }
    final old = <String, String?>{};
    for (final key in IdentityConflictRecovery.oldKeys) {
      old[key] = await read(key);
    }
    final key = old['nostr_key'];
    final external = old['nostr_key_is_external'];
    if (key == null || (external != 'true' && external != 'false')) {
      throw StateError('Current identity is incomplete');
    }
    final markerBytes = old['identity_transition_v1'];
    if (markerBytes != null) {
      final marker = jsonDecode(markerBytes);
      if (marker is! Map ||
          marker['version'] != 2 ||
          marker['state'] != 'committed' ||
          marker['values'] is! Map ||
          IdentityConflictRecovery.oldKeys
              .where((k) => k != 'identity_transition_v1')
              .any(
                (k) =>
                    !(marker['values'] as Map).containsKey(k) ||
                    (marker['values'] as Map)[k] != old[k],
              )) {
        throw StateError('Current identity transition is incomplete');
      }
    }
    final snapshot = IdentitySnapshot(
      key: key,
      isExternal: external == 'true',
      externalType: old['nostr_key_external_type'],
      pomegranateSetup: old['pomegranate_setup'],
      remoteSigners: old['remote_signers_map'],
    );
    validate(snapshot);
    for (final key in [
      IdentitySnapshotStore.primaryKey,
      IdentitySnapshotStore.transactionKey,
      IdentitySnapshotStore.previousKey,
    ]) {
      if (await read(key) != null) {
        throw StateError('Snapshot data already exists');
      }
    }
    final store = IdentitySnapshotStore(
      read: read,
      write: write,
      validate: validate,
    );
    await store.load();
    for (final key in IdentityConflictRecovery.oldKeys) {
      if (await read(key) != old[key]) {
        throw StateError('Current identity changed');
      }
    }
    await store.save(snapshot);
    final conflict = IdentityConflictRecovery(
      read: read,
      write: write,
      delete: delete,
      validate: validate,
    );
    final observation = await conflict.inspect();
    for (final key in IdentityConflictRecovery.oldKeys) {
      if (observation.old[key] != old[key]) {
        throw StateError('Current identity changed');
      }
    }
    await conflict.keepSaved(observation);
  }
}
