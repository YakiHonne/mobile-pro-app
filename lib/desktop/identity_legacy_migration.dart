import 'dart:convert';

import 'identity_snapshot_store.dart';

/// Legacy-map migration primitive for disposable fixtures only. Production is
/// not wired to this operation; its caller must hold the profile lock.
class IdentityLegacyMigration {
  IdentityLegacyMigration({
    required this.read,
    required this.write,
    required this.delete,
    required this.validate,
  });

  static const quarantineKey = 'pro_identity_legacy_quarantine_v1';
  static const legacyKeys = <String>[
    'private_keys_map',
    'keys_is_private_map',
    'keys_is_external_map',
    'external_keys_map',
    'remote_signers_map',
  ];
  final Future<String?> Function(String) read;
  final Future<void> Function(String, String) write;
  final Future<void> Function(String) delete;
  final void Function(IdentitySnapshot) validate;
  bool _attempted = false;

  /// Matches Pro's existing mobile first-entry selection, while quarantining
  /// every legacy entry. Rejects ambiguity and malformed metadata.
  Future<void> migrate() async {
    if (_attempted) throw StateError('Identity migration requires restart');
    _attempted = true;
    final original = <String, String?>{};
    for (final key in legacyKeys) {
      original[key] = await read(key);
    }
    Map<String, dynamic> decodeMap(String key) {
      final value = original[key];
      if (value == null) return {};
      final decoded = jsonDecode(value);
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Invalid legacy account map');
      }
      return decoded;
    }

    final keys = decodeMap('private_keys_map');
    final privacy = decodeMap('keys_is_private_map');
    final external = decodeMap('keys_is_external_map');
    final types = decodeMap('external_keys_map');
    if (keys.isEmpty ||
        keys.values.any((v) => v is! String || v.isEmpty) ||
        privacy.values.any((v) => v is! bool) ||
        external.values.any((v) => v is! bool) ||
        types.values.any((v) => v is! String)) {
      throw const FormatException('Invalid legacy accounts');
    }
    final selected = keys.entries.first;
    final isExternal = external[selected.key] == true;
    final type = isExternal ? types[selected.key] : null;
    if (isExternal && type is! String) {
      throw const FormatException('Missing legacy signer type');
    }
    if (type == 'Google') {
      throw StateError('Google legacy setup requires separate recovery');
    }
    final snapshot = IdentitySnapshot(
      key: selected.value as String,
      isExternal: isExternal,
      externalType: type as String?,
      pomegranateSetup: null,
      remoteSigners: original['remote_signers_map'],
    );
    validate(snapshot);
    for (final key in [
      'nostr_key',
      'nostr_key_is_external',
      'nostr_key_external_type',
      'pomegranate_setup',
      'identity_transition_v1',
      IdentitySnapshotStore.primaryKey,
      IdentitySnapshotStore.previousKey,
      IdentitySnapshotStore.transactionKey,
    ]) {
      if (await read(key) != null) {
        throw StateError('Another identity already exists');
      }
    }
    final quarantine = jsonEncode({'version': 1, 'legacy': original});
    final existing = await read(quarantineKey);
    if (existing != null && existing != quarantine) {
      throw StateError('Existing recovery data must be preserved');
    }
    await write(quarantineKey, quarantine);
    if (await read(quarantineKey) != quarantine) {
      throw StateError('Legacy quarantine verification failed');
    }
    final store = IdentitySnapshotStore(
      read: read,
      write: write,
      validate: validate,
    );
    await store.load();
    for (final key in legacyKeys) {
      if (await read(key) != original[key]) {
        throw StateError('Legacy identity changed');
      }
    }
    await store.save(snapshot);
    final expected = jsonEncode(snapshot.toJson());
    for (final key in legacyKeys) {
      if (await read(IdentitySnapshotStore.primaryKey) != expected ||
          await read(key) != original[key]) {
        throw StateError('Identity changed during cleanup');
      }
      if (original[key] != null) {
        await delete(key);
        if (await read(key) != null) throw StateError('Legacy cleanup failed');
      }
    }
  }
}
