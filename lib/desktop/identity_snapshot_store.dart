import 'dart:convert';

/// A Pro-specific snapshot. Values are opaque and must never be logged.
class IdentitySnapshot {
  const IdentitySnapshot({
    required this.key,
    required this.isExternal,
    required this.externalType,
    required this.pomegranateSetup,
    required this.remoteSigners,
  });

  final String? key;
  final bool isExternal;
  final String? externalType;
  final String? pomegranateSetup;
  final String? remoteSigners;

  Map<String, Object?> toJson() => {
    'version': 1,
    'key': key,
    'isExternal': isExternal,
    'externalType': externalType,
    'pomegranateSetup': pomegranateSetup,
    'remoteSigners': remoteSigners,
  };

  factory IdentitySnapshot.decode(String encoded) {
    final value = jsonDecode(encoded);
    if (value is! Map ||
        value['version'] != 1 ||
        value['isExternal'] is! bool ||
        !['key', 'externalType', 'pomegranateSetup', 'remoteSigners'].every(
          (key) =>
              value.containsKey(key) &&
              (value[key] == null || value[key] is String),
        )) {
      throw const FormatException('Invalid identity snapshot');
    }
    return IdentitySnapshot(
      key: value['key'] as String?,
      isExternal: value['isExternal'] as bool,
      externalType: value['externalType'] as String?,
      pomegranateSetup: value['pomegranateSetup'] as String?,
      remoteSigners: value['remoteSigners'] as String?,
    );
  }
}

/// Opaque recovery observations; values must never be displayed or logged.
class IdentitySnapshotRecovery {
  const IdentitySnapshotRecovery(
    this.primary,
    this.transaction,
    this.previous, {
    this.fromPending = false,
  });
  final String? primary;
  final String? transaction;
  final String previous;
  final bool fromPending;
}

/// Snapshot primitive for synthetic testing. The caller must hold the profile
/// lease and validate identity relationships before using the result.
class IdentitySnapshotStore {
  IdentitySnapshotStore({
    required this.read,
    required this.write,
    this.validate,
  });

  static const primaryKey = 'pro_identity_snapshot_v1';
  static const previousKey = 'pro_identity_snapshot_previous_v1';
  static const transactionKey = 'pro_identity_snapshot_transaction_v1';
  static const quarantineKey = 'pro_identity_snapshot_quarantine_v1';
  final Future<String?> Function(String) read;
  final Future<void> Function(String, String) write;
  final void Function(IdentitySnapshot)? validate;
  bool _loaded = false;
  bool _uncertain = false;
  bool _busy = false;
  String? _observed;
  String? _observedTransaction;

  Future<T> _exclusive<T>(Future<T> Function() operation) async {
    if (_busy) throw StateError('Identity storage is busy');
    _busy = true;
    try {
      return await operation();
    } finally {
      _busy = false;
    }
  }

  Future<IdentitySnapshot?> load() => _exclusive(() async {
    _loaded = false;
    try {
      final encoded = await read(primaryKey);
      var transaction = await read(transactionKey);
      if (transaction != null) {
        final data = jsonDecode(transaction);
        if (data is! Map ||
            data['version'] != 1 ||
            (data['state'] != 'pending' && data['state'] != 'committed') ||
            !data.containsKey('base') ||
            (data['base'] != null && data['base'] is! String) ||
            data['candidate'] is! String) {
          throw const FormatException('Invalid identity transaction');
        }
        if (data['base'] != null) {
          final base = IdentitySnapshot.decode(data['base'] as String);
          validate?.call(base);
        }
        final candidate = IdentitySnapshot.decode(data['candidate'] as String);
        validate?.call(candidate);
        if (data['state'] == 'committed') {
          if (encoded != data['candidate']) {
            throw StateError('Identity transaction does not match');
          }
        } else {
          if (encoded != data['base'] && encoded != data['candidate']) {
            throw StateError('Identity transaction is incomplete');
          }
          // Resolve only a complete base or candidate; preserve mixed data.
          final resolved = encoded;
          if (await read(primaryKey) != encoded ||
              await read(transactionKey) != transaction) {
            throw StateError('Identity transaction changed during recovery');
          }
          transaction = jsonEncode({
            'version': 1,
            'state': 'committed',
            'base': data['base'],
            'candidate': resolved,
          });
          // A null base represents a genuinely empty, never committed store.
          if (resolved == null) {
            // Keep the pending record; no later write may bypass recovery.
            throw StateError('Identity transaction requires recovery');
          }
          await _writeVerified(transactionKey, transaction);
        }
      }
      final snapshot = encoded == null
          ? null
          : IdentitySnapshot.decode(encoded);
      if (snapshot != null) validate?.call(snapshot);
      if (encoded != null && transaction == null) {
        throw StateError('Identity transaction is missing');
      }
      _observed = encoded;
      _observedTransaction = transaction;
      _loaded = true;
      _uncertain = false;
      return snapshot;
    } catch (_) {
      _uncertain = true;
      rethrow;
    }
  });

  Future<void> save(IdentitySnapshot snapshot) => _exclusive(() async {
    if (!_loaded || _uncertain) {
      throw StateError('Identity storage requires reload');
    }
    try {
      validate?.call(snapshot);
      if (await read(primaryKey) != _observed ||
          await read(transactionKey) != _observedTransaction) {
        throw StateError('Identity storage changed');
      }
      final encoded = jsonEncode(snapshot.toJson());
      if (_observed != null && _observed != encoded) {
        await _writeVerified(previousKey, _observed!);
      }
      final pending = jsonEncode({
        'version': 1,
        'state': 'pending',
        'base': _observed,
        'candidate': encoded,
      });
      await _writeVerified(transactionKey, pending);
      await _writeVerified(primaryKey, encoded);
      final committed = jsonEncode({
        'version': 1,
        'state': 'committed',
        'base': _observed,
        'candidate': encoded,
      });
      await _writeVerified(transactionKey, committed);
      if (await read(primaryKey) != encoded ||
          await read(transactionKey) != committed) {
        throw StateError('Identity transaction verification failed');
      }
      _observed = encoded;
      _observedTransaction = committed;
    } catch (_) {
      _uncertain = true;
      rethrow;
    }
  });

  Future<void> verifyCurrent() => _exclusive(() async {
    if (!_loaded || _uncertain) {
      throw StateError('Identity storage requires reload');
    }
    try {
      if (await read(primaryKey) != _observed ||
          await read(transactionKey) != _observedTransaction) {
        throw StateError('Identity storage changed');
      }
    } catch (_) {
      _uncertain = true;
      rethrow;
    }
  });

  /// Prepare an explicit restore without changing stored data.
  Future<IdentitySnapshotRecovery?> inspectPrevious() => _exclusive(() async {
    final primary = await read(primaryKey);
    final transaction = await read(transactionKey);
    final previous = await read(previousKey);
    var target = previous;
    var fromPending = false;
    if (target == null && primary == null && transaction != null) {
      final marker = jsonDecode(transaction);
      if (marker is Map &&
          marker['version'] == 1 &&
          marker['state'] == 'pending' &&
          marker['base'] == null &&
          marker['candidate'] is String) {
        target = marker['candidate'] as String;
        fromPending = true;
      }
    }
    if (target == null) return null;
    final snapshot = IdentitySnapshot.decode(target);
    validate?.call(snapshot);
    return IdentitySnapshotRecovery(
      primary,
      transaction,
      target,
      fromPending: fromPending,
    );
  });

  /// Quarantine the observed state before explicitly restoring the prior value.
  /// A same-store previous value is not an independent backup.
  Future<void> restorePrevious(IdentitySnapshotRecovery recovery) =>
      _exclusive(() async {
        _loaded = false;
        _uncertain = true;
        final snapshot = IdentitySnapshot.decode(recovery.previous);
        validate?.call(snapshot);
        if (await read(primaryKey) != recovery.primary ||
            await read(transactionKey) != recovery.transaction ||
            await read(previousKey) !=
                (recovery.fromPending ? null : recovery.previous)) {
          throw StateError('Identity changed before recovery');
        }
        final quarantine = jsonEncode({
          'version': 1,
          'primary': recovery.primary,
          'transaction': recovery.transaction,
        });
        final existing = await read(quarantineKey);
        if (existing != null && existing != quarantine) {
          throw StateError('Existing recovery data must be preserved');
        }
        await _writeVerified(quarantineKey, quarantine);
        final pending = jsonEncode({
          'version': 1,
          'state': 'pending',
          'base': null,
          'candidate': recovery.previous,
        });
        await _writeVerified(transactionKey, pending);
        await _writeVerified(primaryKey, recovery.previous);
        final committed = jsonEncode({
          'version': 1,
          'state': 'committed',
          'base': null,
          'candidate': recovery.previous,
        });
        await _writeVerified(transactionKey, committed);
        if (await read(primaryKey) != recovery.previous ||
            await read(transactionKey) != committed) {
          throw StateError('Identity recovery verification failed');
        }
      });

  Future<void> _writeVerified(String key, String value) async {
    await write(key, value);
    if (await read(key) != value) {
      throw StateError('Identity storage verification failed');
    }
  }
}
