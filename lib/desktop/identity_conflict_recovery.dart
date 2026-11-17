import 'dart:convert';

import 'identity_snapshot_store.dart';

/// Explicit, opt-in recovery primitive. Not connected to production migration.
/// The caller must hold the profile lock and validate both identity formats.
class IdentityConflictRecovery {
  IdentityConflictRecovery({
    required this.read,
    required this.write,
    required this.delete,
    required this.validate,
  });

  static const quarantineKey = 'pro_identity_old_conflict_v1';
  static const oldKeys = <String>[
    'nostr_key',
    'nostr_key_is_external',
    'nostr_key_external_type',
    'pomegranate_setup',
    'remote_signers_map',
    'identity_transition_v1',
  ];
  final Future<String?> Function(String) read;
  final Future<void> Function(String, String) write;
  final Future<void> Function(String) delete;
  final void Function(IdentitySnapshot) validate;
  bool _uncertain = false;

  Future<IdentityConflictObservation> inspect() async {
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
          throw StateError('Legacy account maps require separate recovery');
        }
      }
    }
    final old = <String, String?>{};
    for (final key in oldKeys) {
      old[key] = await read(key);
    }
    final primary = await read(IdentitySnapshotStore.primaryKey);
    final transaction = await read(IdentitySnapshotStore.transactionKey);
    final previous = await read(IdentitySnapshotStore.previousKey);
    if (primary == null ||
        transaction == null ||
        !old.values.any((v) => v != null)) {
      throw StateError('Identity conflict unavailable');
    }
    final decoded = IdentitySnapshot.decode(primary);
    validate(decoded);
    final marker = jsonDecode(transaction);
    if (marker is! Map ||
        marker['version'] != 1 ||
        marker['state'] != 'committed' ||
        marker['candidate'] != primary) {
      throw StateError('Snapshot transaction is incomplete');
    }
    return IdentityConflictObservation._(
      Map.unmodifiable(old),
      primary,
      transaction,
      previous,
    );
  }

  Future<void> keepSaved(IdentityConflictObservation observation) =>
      _resolve(observation, null);

  Future<void> keepOld(IdentityConflictObservation observation) async {
    final old = observation.old;
    final key = old['nostr_key'];
    final flag = old['nostr_key_is_external'];
    if (key == null || (flag != 'true' && flag != 'false')) {
      throw StateError('Old identity is incomplete');
    }
    final markerBytes = old['identity_transition_v1'];
    if (markerBytes != null) {
      final marker = jsonDecode(markerBytes);
      if (marker is! Map ||
          marker['version'] != 2 ||
          marker['state'] != 'committed' ||
          marker['values'] is! Map ||
          oldKeys
              .where((key) => key != 'identity_transition_v1')
              .any(
                (key) =>
                    !(marker['values'] as Map).containsKey(key) ||
                    (marker['values'] as Map)[key] != old[key],
              )) {
        throw StateError('Old identity transition is incomplete');
      }
    }
    final identity = IdentitySnapshot(
      key: key,
      isExternal: flag == 'true',
      externalType: old['nostr_key_external_type'],
      pomegranateSetup: old['pomegranate_setup'],
      remoteSigners: old['remote_signers_map'],
    );
    validate(identity);
    await _resolve(observation, identity);
  }

  Future<void> _resolve(
    IdentityConflictObservation observation,
    IdentitySnapshot? chosenOld,
  ) async {
    if (_uncertain) throw StateError('Identity recovery requires restart');
    _uncertain = true;
    final actual = await inspect();
    if (actual.primary != observation.primary ||
        actual.transaction != observation.transaction ||
        actual.previous != observation.previous ||
        oldKeys.any((key) => actual.old[key] != observation.old[key])) {
      throw StateError('Identity conflict changed');
    }
    final quarantine = jsonEncode({
      'version': 1,
      'old': observation.old,
      'previous': observation.previous,
    });
    final existing = await read(quarantineKey);
    if (existing != null && existing != quarantine) {
      throw StateError('Existing recovery data must be preserved');
    }
    await _writeVerified(quarantineKey, quarantine);
    var expectedPrimary = observation.primary;
    var expectedTransaction = observation.transaction;
    if (chosenOld != null) {
      // Keep the saved identity before replacing it, as the sibling does.
      await _writeVerified(
        IdentitySnapshotStore.previousKey,
        observation.primary,
      );
      final encoded = jsonEncode(chosenOld.toJson());
      final pending = jsonEncode({
        'version': 1,
        'state': 'pending',
        'base': observation.primary,
        'candidate': encoded,
      });
      await _writeVerified(IdentitySnapshotStore.transactionKey, pending);
      await _writeVerified(IdentitySnapshotStore.primaryKey, encoded);
      final committed = jsonEncode({
        'version': 1,
        'state': 'committed',
        'base': observation.primary,
        'candidate': encoded,
      });
      await _writeVerified(IdentitySnapshotStore.transactionKey, committed);
      expectedPrimary = encoded;
      expectedTransaction = committed;
    }
    for (final key in oldKeys) {
      if (await read(IdentitySnapshotStore.primaryKey) != expectedPrimary ||
          await read(IdentitySnapshotStore.transactionKey) !=
              expectedTransaction) {
        throw StateError('Snapshot changed during recovery');
      }
      if (await read(key) != observation.old[key]) {
        throw StateError('Old identity changed');
      }
      if (observation.old[key] != null) {
        await delete(key);
        if (await read(key) != null) {
          throw StateError('Old identity cleanup failed');
        }
      }
    }
  }

  Future<void> _writeVerified(String key, String value) async {
    await write(key, value);
    if (await read(key) != value) {
      throw StateError('Identity recovery verification failed');
    }
  }
}

class IdentityConflictObservation {
  const IdentityConflictObservation._(
    this.old,
    this.primary,
    this.transaction,
    this.previous,
  );
  final Map<String, String?> old;
  final String primary;
  final String transaction;
  final String? previous;
}
