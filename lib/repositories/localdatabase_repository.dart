// ignore_for_file: non_constant_identifier_names, pattern_never_matches_value_type

import 'dart:convert';
import 'dart:io' show Platform;

import 'package:bip340/bip340.dart' show getPublicKey;
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../logic/theme_cubit/theme_cubit.dart';
import '../models/media_manager_data.dart';
import '../models/wallet_model.dart';
import '../utils/utils.dart';
import '../utils/desktop_platform.dart';
import '../desktop/identity_snapshot_store.dart';

late SharedPreferences prefs;

class IdentityTransitionIncomplete implements Exception {
  const IdentityTransitionIncomplete();
}

// ==================================================
// LOCAL DATABASE REPOSITORY
// ==================================================

class LocalDatabaseRepository {
  LocalDatabaseRepository({
    FlutterSecureStorage? storage,
    bool? failClosed,
    FlutterSecureStorage Function(String namespace)? openFreshStorage,
  }) : _failClosed = failClosed ?? isDesktopPlatform,
       _openFreshStorage =
           openFreshStorage ?? (Platform.isAndroid ? _openStorage : null) {
    if (storage == null) {
      _initializeSecureStorage();
    } else {
      secureStorage = storage;
    }
  }

  late FlutterSecureStorage secureStorage;

  /// Desktop refuses every change after one storage error until a restart.
  /// Phones only fail the call that hit the error.
  final bool _failClosed;
  bool _secureStorageUncertain = false;

  /// Android only: a broken encryption key outlives the data it protects, so
  /// after a full removal new secrets need an area with a key of its own.
  final FlutterSecureStorage Function(String namespace)? _openFreshStorage;
  Future<void> _secureMutationTail = Future.value();
  Map<String, String?>? _identityBaseline;
  String? _identityMarkerBaseline;
  IdentitySnapshotStore? _desktopSnapshotStore;
  IdentitySnapshot? _desktopSnapshot;
  bool get usesDesktopSnapshot => _desktopSnapshotStore != null;

  /// Enables snapshot storage only for a genuinely empty current-format store
  /// or an existing snapshot. Existing identities are never migrated here.
  Future<void> prepareDesktopSnapshot({
    void Function(IdentitySnapshot)? validate,
  }) async {
    final oldValues = await _readIdentityValues();
    final marker = await _getSecureData<String>(_identityTransition);
    final snapshotBytes = await _getSecureData<String>(
      IdentitySnapshotStore.primaryKey,
    );
    final previousBytes = await _getSecureData<String>(
      IdentitySnapshotStore.previousKey,
    );
    final transactionBytes = await _getSecureData<String>(
      IdentitySnapshotStore.transactionKey,
    );
    final hasOldState =
        marker != null || oldValues.values.any((v) => v != null);
    if (hasOldState) {
      if (snapshotBytes != null ||
          previousBytes != null ||
          transactionBytes != null) {
        throw const IdentityTransitionIncomplete();
      }
      return;
    }
    await _verifyNoOldIdentityState();
    final store = IdentitySnapshotStore(
      read: (key) => _getSecureData<String>(key),
      write: (key, value) => secureStorage.write(key: key, value: value),
      validate: validate,
    );
    _desktopSnapshotStore = store;
    if (snapshotBytes == null && previousBytes != null) {
      throw const IdentityTransitionIncomplete();
    }
    _desktopSnapshot = await store.load();
  }

  Future<IdentitySnapshotRecovery?> inspectSnapshotRecovery() async {
    final store = _desktopSnapshotStore;
    if (store == null) return null;
    await _verifyNoOldIdentityState();
    return store.inspectPrevious();
  }

  Future<void> restoreSnapshotPrevious(IdentitySnapshotRecovery recovery) =>
      _queueSecureMutation(() async {
        final store = _desktopSnapshotStore;
        if (store == null) throw StateError('Identity recovery unavailable');
        await _verifyNoOldIdentityState();
        await store.restorePrevious(recovery);
      });

  Future<void> _verifyNoOldIdentityState() async {
    final oldValues = await _readIdentityValues();
    if (oldValues.values.any((value) => value != null) ||
        await _getSecureData<String>(_identityTransition) != null) {
      throw const IdentityTransitionIncomplete();
    }
    for (final key in [
      _keysMap,
      _isPrivateMap,
      _isExternalSignerMap,
      _externalKeysType,
    ]) {
      final value = await _getSecureData<String>(key);
      if (value != null) {
        final decoded = jsonDecode(value);
        if (decoded is! Map || decoded.isNotEmpty) {
          throw const IdentityTransitionIncomplete();
        }
      }
    }
  }

  Future<void> verifyPersistedIdentity() => _queueSecureMutation(() async {
    final store = _desktopSnapshotStore;
    if (store != null) {
      await _verifyNoOldIdentityState();
      await store.verifyCurrent();
    } else {
      final baseline = _identityBaseline;
      if (baseline == null ||
          await _getSecureData<String>(_identityTransition) !=
              _identityMarkerBaseline ||
          !_sameIdentityValues(await _readIdentityValues(), baseline)) {
        throw const IdentityTransitionIncomplete();
      }
    }
  });

  // ==================================================
  // STORAGE KEYS - Organized by Category
  // ==================================================

  // Authentication & Security
  static const String _keysMap = 'private_keys_map';
  static const String _isPrivateMap = 'keys_is_private_map';
  static const String _isExternalSignerMap = 'keys_is_external_map';
  static const String _externalKeysType = 'external_keys_map';
  static const String _nostrKey = 'nostr_key';
  static const String _isExternal = 'nostr_key_is_external';
  static const String _externalType = 'nostr_key_external_type';
  static const String _pomegranateSetup = 'pomegranate_setup';
  static const String _identityTransition = 'identity_transition_v1';
  static const String _storageProbe = 'storage_probe';
  static const String _secureStorageNamespace = 'secure_storage_namespace';
  static const String _identityRemovalPending = 'identity_removal_pending';
  static const String _ignoresKeyMap = 'ignores_key_map';
  static const String _keyMapRemovals = 'key_map_removals';
  static const String _remoteSigners = 'remote_signers_map';
  static const String _appWallets = 'global_app_wallets';
  static const String _yakiWalletNwc = 'yaki_wallet_nwc';
  static const String _selectedWalletId = 'selected_wallet_id';
  static const String _defaultWallet = 'default_wallet';
  static const String _useDefaultWallet = 'use_default_wallet';
  static const String _allowAutomaticSigning = 'allow_automatic_signing';
  static const String _activeCurrency = 'active_currency';

  // App Settings & Configuration
  static const String _settings = 'settings';
  static const String _appCustomization = 'keys_is_external_map';
  static const String _appLanguage = 'app_language';
  static const String _appTheme = 'app_theme';
  static const String _appMainColor = 'app_main_color';
  static const String _textScaleFactor = 'text_scale_factor';
  static const String _crashlyticsData = 'collect_data';

  // User Interface & Experience
  static const String _onboarding = 'onBoarding';
  static const String _showDisclosure = 'show_disclosure';
  static const String _notificationPrompter = 'notification_prompter';
  static const String _showNewSettingPopup = 'show_new_setting_popup';
  static const String _showCachePopup = 'show_cache_popup';
  static const String _seenManageSubsTour = 'seen_manage_subs_tour';
  static const String _versionNews = 'version_news';
  static const String _pointsSystem = 'points_system';

  // Content & Communication
  static const String _topicsStatus = 'topics_status';
  static const String _localMute = 'local_mute';
  static const String _messagingNip = 'messaging_nip';
  static const String _dmsDrafts = 'dms_drafts';
  static const String _loadLocalRemoteSignerDm = 'load_local_remote_signer_dm';
  static const String _giftWrapNewestDateTime = 'gift_wrap_newest_date_time';
  static const String _dmHistoryOldestUntil = 'dm_history_older_until';
  static const String _unsentEvents = 'unsent_events';
  static const String _unsentEventsPubkeys = 'unsent_events_pubkeys';
  static const String _unsentEventsRelays = 'unsent_events_relays';
  static const String _appViewConfig = 'app_view_config';
  static const String _pendingPlans = 'pending_plans';
  static const String _sharedInviteCodes = 'shared_invite_codes';
  static const String _mediaManager = 'media_manager';

  // Features & Services
  static const String _translationServices = 'translation_services';
  static const String _defaultZapAmounts = 'default_zap_amounts';
  static const String _defaultReaction = 'default_reaction';
  static const String _enableOneTapZap = 'enable_one_tap_zap';
  static const String _enableOneTapReaction = 'enable_one_tap_reaction';
  static const String _automaticCachePurge = 'automatic_cache_purge';
  static const String _autoTranslation = 'auto_translation';
  static const String _nestedReplies = 'nested_replies';

  // Notifications & Flash News
  static const String _pendingFlashNews = 'pending_flash_news';
  static const String _newNotifications = 'new_notifications';
  static const String _registeredNotifications = 'registred_notifications';
  static const String _cashuTokens = 'cashu_tokens';
  static const String _userWalletType = 'user_wallet_type';
  static const String _userActiveMint = 'user_active_mint';
  static const String _openedGifts = 'opened_gifts';

  // ==================================================
  // INITIALIZATION
  // ==================================================

  void _initializeSecureStorage() {
    secureStorage = _openStorage(
      Platform.isAndroid ? prefs.getString(_secureStorageNamespace) : null,
    );
  }

  static FlutterSecureStorage _openStorage(String? namespace) =>
      FlutterSecureStorage(
        aOptions: _getAndroidOptions(namespace),
        iOptions: _getIOSOptions(),
      );

  static IOSOptions _getIOSOptions() => const IOSOptions(
    accountName: 'yakihonne',
    accessibility: KeychainAccessibility.first_unlock,
  );

  // By default the plugin deletes whatever it fails to read, keys included.
  static AndroidOptions _getAndroidOptions(String? namespace) =>
      AndroidOptions(resetOnError: false, storageNamespace: namespace);

  // ==================================================
  // HELPER METHODS
  // ==================================================

  // A phone keychain can refuse a read for a moment, e.g. right after unlock.
  static const _phoneReadRetryDelays = [
    Duration(milliseconds: 100),
    Duration(milliseconds: 400),
  ];

  Future<T?> _getSecureData<T>(String key) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await secureStorage.read(key: key) as T?;
      } catch (_) {
        if (_failClosed || attempt == _phoneReadRetryDelays.length) {
          _secureStorageUncertain = true;
          rethrow;
        }
        await Future<void>.delayed(_phoneReadRetryDelays[attempt]);
      }
    }
  }

  Future<void> _setSecureData(String key, String value) async {
    await _mutateSecureData(key, value);
  }

  Future<void> _mutateSecureData(String key, String? value) {
    return _queueSecureMutation(() async {
      await _writeAndVerify(key, value);
    });
  }

  Future<void> _writeAndVerify(String key, String? value) async {
    if (value == null) {
      await secureStorage.delete(key: key);
    } else {
      await secureStorage.write(key: key, value: value);
    }
    if (await secureStorage.read(key: key) != value) {
      throw StateError('Secure storage verification failed');
    }
  }

  Future<void> persistIdentity({
    required String? key,
    required bool isExternal,
    required String? externalType,
    required String? pomegranateSetup,
    String? remoteSignerData,
  }) {
    final snapshotStore = _desktopSnapshotStore;
    if (snapshotStore != null) {
      return _queueSecureMutation(() async {
        await _verifyNoOldIdentityState();
        final candidate = IdentitySnapshot(
          key: key,
          isExternal: isExternal,
          externalType: externalType,
          pomegranateSetup: pomegranateSetup,
          remoteSigners: remoteSignerData ?? _desktopSnapshot?.remoteSigners,
        );
        await snapshotStore.save(candidate);
        _desktopSnapshot = candidate;
      });
    }
    final values = <String, String?>{
      _nostrKey: key,
      _isExternal: isExternal.toString(),
      _externalType: externalType,
      _pomegranateSetup: pomegranateSetup,
    };
    return _queueSecureMutation(() async {
      if (_identityBaseline == null) {
        await verifyIdentityTransition();
      } else {
        final marker = await _getSecureData<String>(_identityTransition);
        final current = await _readIdentityValues();
        if (marker != _identityMarkerBaseline ||
            !_sameIdentityValues(current, _identityBaseline!)) {
          throw const IdentityTransitionIncomplete();
        }
      }
      final previous = Map<String, String?>.of(_identityBaseline!);
      values[_remoteSigners] = remoteSignerData ?? previous[_remoteSigners];
      await _writeAndVerify(
        _identityTransition,
        jsonEncode({
          'version': 2,
          'state': 'pending',
          'values': values,
          'previous': previous,
        }),
      );
      for (final entry in values.entries) {
        await _writeAndVerify(entry.key, entry.value);
      }
      for (final entry in values.entries) {
        if (await secureStorage.read(key: entry.key) != entry.value) {
          throw StateError('Secure storage verification failed');
        }
      }
      final committed = jsonEncode({
        'version': 2,
        'state': 'committed',
        'values': values,
      });
      await _writeAndVerify(_identityTransition, committed);
      if (!_sameIdentityValues(await _readIdentityValues(), values) ||
          await _getSecureData<String>(_identityTransition) != committed) {
        throw const IdentityTransitionIncomplete();
      }
      _identityMarkerBaseline = committed;
      _identityBaseline = Map.of(values);
    });
  }

  /// Phone only. Saves the account; the key goes last, so an interrupted save
  /// never leaves a key described by another account's records.
  Future<void> savePhoneIdentity({
    required String key,
    required bool isExternal,
    required String? externalType,
    required String? pomegranateSetup,
  }) async {
    await _mutateSecureData(_isExternal, isExternal.toString());
    await _mutateSecureData(_externalType, externalType);
    await _mutateSecureData(_pomegranateSetup, pomegranateSetup);
    await _mutateSecureData(_nostrKey, key);
  }

  /// Phone only. Tries every record even if one fails. The preference outlives
  /// a failure, so [resumePhoneIdentityRemoval] can finish on the next launch.
  Future<void> removePhoneIdentity() async {
    await prefs.setBool(_identityRemovalPending, true);
    await prefs.setBool(_ignoresKeyMap, true);
    Object? failure;
    for (final key in [
      _nostrKey,
      _isExternal,
      _externalType,
      _pomegranateSetup,
      _remoteSigners,
    ]) {
      try {
        await _mutateSecureData(key, null);
      } catch (e) {
        failure ??= e;
      }
    }
    if (failure != null) throw failure;
    // A flag left behind would delete the next account's key on launch.
    if (!await prefs.remove(_identityRemovalPending)) {
      throw StateError('Account removal could not be completed');
    }
  }

  /// Phone only. The old key map can hold keys the user never saw here, so only
  /// the account that signs out is taken out of it. What is left must not sign
  /// anyone in again.
  bool get ignoresKeyMap => prefs.getBool(_ignoresKeyMap) == true;

  /// Remembers that [pubkey] has to leave the old key map, before anything is
  /// deleted, so that [removeFromKeyMap] can finish on a later launch.
  Future<void> planKeyMapRemoval(String pubkey) async {
    final planned = {...?prefs.getStringList(_keyMapRemovals), pubkey};
    if (!await prefs.setBool(_ignoresKeyMap, true) ||
        !await prefs.setStringList(_keyMapRemovals, planned.toList())) {
      throw StateError('Key removal could not be recorded');
    }
  }

  /// Phone only. Throws if a planned key may still be stored.
  Future<void> removeFromKeyMap() async {
    final accounts = prefs.getStringList(_keyMapRemovals)?.toSet();
    if (accounts == null || accounts.isEmpty) return;
    final encoded = await getKeysMap();
    if (encoded != null) {
      final keys = jsonDecode(encoded) as Map<String, dynamic>;
      // The names are positions in a list, so only the key tells the account.
      final names = {
        for (final entry in keys.entries)
          if (_belongsToAny(accounts, entry.value)) entry.key,
      };
      if (names.isNotEmpty) {
        keys.removeWhere((name, _) => names.contains(name));
        await _mutateSecureData(
          _keysMap,
          keys.isEmpty ? null : jsonEncode(keys),
        );
      }
    }
    if (!await prefs.remove(_keyMapRemovals)) {
      throw StateError('Key removal could not be completed');
    }
  }

  /// An entry is a private key, or the public key of an external signer.
  static bool _belongsToAny(Set<String> accounts, dynamic key) {
    if (key is! String) return false;
    if (accounts.contains(key)) return true;
    try {
      return accounts.contains(getPublicKey(key));
    } catch (_) {
      return false;
    }
  }

  Future<void> _moveToFreshStorage() async {
    final openFresh = _openFreshStorage;
    if (openFresh == null) return;
    final namespace = 'yakipro_${DateTime.now().millisecondsSinceEpoch}';
    if (!await prefs.setString(_secureStorageNamespace, namespace)) {
      throw StateError('New secure storage could not be recorded');
    }
    secureStorage = openFresh(namespace);
  }

  /// Android only. The plugin reports a broken encryption key on its first
  /// call and then reads missing records as null, so without this check a
  /// signed-out user would reach a login that can never save. Throws if
  /// secrets are still stored; with nothing to lose it moves on by itself.
  Future<void> preparePhoneStorage() async {
    if (_openFreshStorage == null || await _canStoreSecrets()) return;
    if (prefs.getBool(_identityRemovalPending) == true) {
      await removePhoneIdentity();
    }
    if ((await secureStorage.readAll()).isNotEmpty) {
      throw StateError('Secure storage cannot be opened');
    }
    await _moveToFreshStorage();
  }

  Future<bool> _canStoreSecrets() async {
    try {
      await secureStorage.readAll();
      return true;
    } catch (_) {
      // One damaged record fails this too, while the rest still works.
    }
    try {
      await secureStorage.write(key: _storageProbe, value: 'probe');
      await secureStorage.delete(key: _storageProbe);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Phone only. Deletes every secret, wallets included, for storage that can
  /// no longer be read. Throws if anything may be left.
  Future<void> removeAllPhoneSecrets() => _queueSecureMutation(() async {
    await secureStorage.deleteAll();
    if ((await secureStorage.readAll()).isNotEmpty) {
      throw StateError('Secure storage verification failed');
    }
    await _moveToFreshStorage();
    // A flag left behind would delete the next account's key on launch.
    if (!await prefs.remove(_identityRemovalPending)) {
      throw StateError('Account removal could not be completed');
    }
  });

  /// Whether the last session was signed out without its records being removed.
  /// What is still stored must then be ignored, even if removal fails again.
  Future<bool> resumePhoneIdentityRemoval() async {
    if (prefs.getBool(_identityRemovalPending) != true) return false;
    try {
      await removePhoneIdentity();
    } catch (e) {
      lg.i('Stored account could not be removed yet: $e');
    }
    return true;
  }

  Future<Map<String, String?>> _readIdentityValues() async {
    final values = <String, String?>{};
    for (final key in [
      _nostrKey,
      _isExternal,
      _externalType,
      _pomegranateSetup,
      _remoteSigners,
    ]) {
      values[key] = await _getSecureData<String>(key);
    }
    return values;
  }

  bool _sameIdentityValues(Map<String, String?> a, Map<String, String?> b) =>
      a.length == b.length &&
      a.entries.every((entry) => b[entry.key] == entry.value);

  Map<String, String?> _decodeIdentityValues(dynamic value) {
    if (value is! Map) throw const IdentityTransitionIncomplete();
    final result = <String, String?>{};
    for (final key in [
      _nostrKey,
      _isExternal,
      _externalType,
      _pomegranateSetup,
      _remoteSigners,
    ]) {
      if (!value.containsKey(key) ||
          (value[key] != null && value[key] is! String)) {
        throw const IdentityTransitionIncomplete();
      }
      result[key] = value[key] as String?;
    }
    return result;
  }

  Future<void> recoverPendingIdentityTransition() =>
      _queueSecureMutation(() async {
        final encoded = await _getSecureData<String>(_identityTransition);
        if (encoded == null) return;
        final dynamic marker;
        try {
          marker = jsonDecode(encoded);
        } catch (_) {
          throw const IdentityTransitionIncomplete();
        }
        if (marker is! Map || marker['version'] != 2) {
          throw const IdentityTransitionIncomplete();
        }
        if (marker['state'] == 'committed') return;
        if (marker['state'] != 'pending') {
          throw const IdentityTransitionIncomplete();
        }
        final previous = _decodeIdentityValues(marker['previous']);
        final candidate = _decodeIdentityValues(marker['values']);
        final actual = await _readIdentityValues();
        if (!_sameIdentityValues(actual, previous) &&
            !_sameIdentityValues(actual, candidate)) {
          throw const IdentityTransitionIncomplete();
        }
        if (await _getSecureData<String>(_identityTransition) != encoded ||
            !_sameIdentityValues(await _readIdentityValues(), actual)) {
          throw const IdentityTransitionIncomplete();
        }
        final committed = jsonEncode({
          'version': 2,
          'state': 'committed',
          'values': actual,
        });
        await _writeAndVerify(_identityTransition, committed);
        _identityMarkerBaseline = committed;
        _identityBaseline = actual;
      });

  Future<void> verifyIdentityTransition() async {
    final encoded = await _getSecureData<String>(_identityTransition);
    final actual = await _readIdentityValues();
    if (encoded == null) {
      _identityMarkerBaseline = null;
      _identityBaseline = actual;
      return;
    }
    final dynamic decoded;
    try {
      decoded = jsonDecode(encoded);
    } catch (_) {
      throw const IdentityTransitionIncomplete();
    }
    if (decoded is! Map ||
        decoded['version'] != 2 ||
        decoded['state'] != 'committed' ||
        decoded['values'] is! Map) {
      throw const IdentityTransitionIncomplete();
    }
    final values = decoded['values'] as Map;
    for (final key in [
      _nostrKey,
      _isExternal,
      _externalType,
      _pomegranateSetup,
      _remoteSigners,
    ]) {
      if (!values.containsKey(key) ||
          (values[key] != null && values[key] is! String) ||
          actual[key] != values[key]) {
        throw const IdentityTransitionIncomplete();
      }
    }
    _identityMarkerBaseline = encoded;
    _identityBaseline = actual;
  }

  Future<void> _queueSecureMutation(Future<void> Function() operation) {
    final mutation = _secureMutationTail.then((_) async {
      if (_failClosed && _secureStorageUncertain) {
        throw StateError('Secure storage requires recovery before changes');
      }
      try {
        await operation();
        if (_failClosed && _secureStorageUncertain) {
          throw StateError('Secure storage requires recovery before changes');
        }
      } catch (_) {
        // A backend may have applied a mutation before reporting failure.
        _secureStorageUncertain = true;
        rethrow;
      }
    });
    // Keep the queue usable so later callers receive the explicit latch error.
    _secureMutationTail = mutation.then<void>(
      (_) {},
      onError: (Object _, StackTrace stackTrace) {},
    );
    return mutation;
  }

  T? _getPrefsData<T>(String key, {T? defaultValue}) {
    try {
      switch (T) {
        case const (String):
          return prefs.getString(key) as T? ?? defaultValue;
        case const (bool):
          return prefs.getBool(key) as T? ?? defaultValue;
        case const (int):
          return prefs.getInt(key) as T? ?? defaultValue;
        case const (double):
          return prefs.getDouble(key) as T? ?? defaultValue;
        case const (List<String>):
          return prefs.getStringList(key) as T? ?? defaultValue;
        default:
          return prefs.get(key) as T? ?? defaultValue;
      }
    } catch (e) {
      lg.i('Error reading prefs data for key $key: $e');
      return defaultValue;
    }
  }

  Future<bool> _setPrefsData<T>(String key, T value) async {
    try {
      switch (value.runtimeType) {
        case const (String):
          return await prefs.setString(key, value as String);
        case const (bool):
          return await prefs.setBool(key, value as bool);
        case const (int):
          return await prefs.setInt(key, value as int);
        case const (double):
          return await prefs.setDouble(key, value as double);
        case const (List<String>):
          return await prefs.setStringList(key, value as List<String>);
        default:
          lg.i('Unsupported type for key $key');
          return false;
      }
    } catch (e) {
      lg.i('Error writing prefs data for key $key: $e');
      return false;
    }
  }

  // ==================================================
  // AUTHENTICATION & SECURITY METHODS
  // ==================================================

  /// Keys Management
  Future<String?> getKeysMap() async {
    return _getSecureData<String>(_keysMap);
  }

  Future<void> setKeysMap(String keyMap) async {
    await _setSecureData(_keysMap, keyMap);
  }

  Future<String?> getKeysPrivacyStatus() async {
    return _getSecureData<String>(_isPrivateMap);
  }

  Future<void> setKeysPrivacyStatus(String keysPrivacyMap) async {
    await _setSecureData(_isPrivateMap, keysPrivacyMap);
  }

  Future<String?> getKeysExternalStatus() async {
    return _getSecureData<String>(_isExternalSignerMap);
  }

  Future<void> setKeysExternalStatus(String keysExternalMap) async {
    await _setSecureData(_isExternalSignerMap, keysExternalMap);
  }

  Future<String?> getExternalKeysType() async {
    return _getSecureData<String>(_externalKeysType);
  }

  Future<void> setExternalKeysType(String keysExternalMap) async {
    await _setSecureData(_externalKeysType, keysExternalMap);
  }

  Future<String?> getNostrKey() async {
    if (_desktopSnapshotStore != null) return _desktopSnapshot?.key;
    return _getSecureData<String>(_nostrKey);
  }

  Future<void> setNostrKey(String key) async {
    if (usesDesktopSnapshot) throw StateError('Use identity transition');
    await _setSecureData(_nostrKey, key);
  }

  Future<void> deleteNostrKey() async {
    if (usesDesktopSnapshot) throw StateError('Use identity transition');
    await _mutateSecureData(_nostrKey, null);
  }

  Future<String?> getNostrKeyIsExternal() async {
    if (_desktopSnapshotStore != null) {
      return _desktopSnapshot?.isExternal.toString();
    }
    return _getSecureData<String>(_isExternal);
  }

  Future<void> setNostrKeyIsExternal(bool isExternal) async {
    if (usesDesktopSnapshot) throw StateError('Use identity transition');
    await _setSecureData(_isExternal, isExternal.toString());
  }

  Future<String?> getNostrKeyExternalType() async {
    if (_desktopSnapshotStore != null) return _desktopSnapshot?.externalType;
    return _getSecureData<String>(_externalType);
  }

  Future<void> setNostrKeyExternalType(String type) async {
    if (usesDesktopSnapshot) throw StateError('Use identity transition');
    await _setSecureData(_externalType, type);
  }

  Future<void> deleteNostrKeyExternalType() async {
    if (usesDesktopSnapshot) throw StateError('Use identity transition');
    await _mutateSecureData(_externalType, null);
  }

  Future<String?> getPomegranateSetup() async {
    if (_desktopSnapshotStore != null) {
      return _desktopSnapshot?.pomegranateSetup;
    }
    return _getSecureData<String>(_pomegranateSetup);
  }

  Future<void> setPomegranateSetup(String setup) async {
    if (usesDesktopSnapshot) throw StateError('Use identity transition');
    await _setSecureData(_pomegranateSetup, setup);
  }

  Future<void> deletePomegranateSetup() async {
    if (usesDesktopSnapshot) throw StateError('Use identity transition');
    await _mutateSecureData(_pomegranateSetup, null);
  }

  Future<String?> getRemoteSigners() async {
    if (_desktopSnapshotStore != null) return _desktopSnapshot?.remoteSigners;
    return _getSecureData<String>(_remoteSigners);
  }

  Future<void> setRemoteSigners(String keysExternalMap) async {
    if (usesDesktopSnapshot) {
      await _queueSecureMutation(() async {
        await _verifyNoOldIdentityState();
        final current = _desktopSnapshot;
        final candidate = IdentitySnapshot(
          key: current?.key,
          isExternal: current?.isExternal ?? false,
          externalType: current?.externalType,
          pomegranateSetup: current?.pomegranateSetup,
          remoteSigners: keysExternalMap,
        );
        await _desktopSnapshotStore!.save(candidate);
        _desktopSnapshot = candidate;
      });
      return;
    }
    await _setSecureData(_remoteSigners, keysExternalMap);
  }

  /// Wallet Management
  Future<void> setUserWallets(String wallets) async {
    await _setSecureData(_appWallets, wallets);
  }

  Future<String> getWallets() async {
    return await _getSecureData<String>(_appWallets) ?? '';
  }

  /// Legacy single-wallet key: the NWC of the wallet created during onboarding,
  /// before wallets became a per-pubkey list. Read-only now — [getNwcWallets]
  /// folds it in, and it is never deleted because it is the only copy of a
  /// spendable credential for installs that never re-saved.
  Future<String> getYakiWalletNwc() async {
    return await _getSecureData<String>(_yakiWalletNwc) ?? '';
  }

  /// Wallets linked by [pubkey], newest last. [legacyLud16] names the address of
  /// the legacy single wallet, which carries neither a pubkey nor an address of
  /// its own — pass the account's own wallet name so it can be shown; the entry
  /// is skipped when neither it nor the URI yields an address.
  Future<List<NwcWalletModel>> getNwcWallets(
    String pubkey, {
    String legacyLud16 = '',
  }) async {
    final wallets = parseNwcWallets(await getWallets(), pubkey);
    final legacy = await getYakiWalletNwc();

    if (legacy.isNotEmpty &&
        !wallets.any((w) => w.connectionString == legacy)) {
      final lud16 = lud16FromNwc(legacy).isNotEmpty
          ? lud16FromNwc(legacy)
          : legacyLud16;

      if (lud16.isNotEmpty) {
        wallets.insert(
          0,
          NwcWalletModel(
            id: legacy.hashCode.toString(),
            lud16: lud16,
            connectionString: legacy,
          ),
        );
      }
    }

    return wallets;
  }

  Future<void> addNwcWallet(String pubkey, NwcWalletModel wallet) async {
    await setUserWallets(upsertNwcWallet(await getWallets(), pubkey, wallet));
  }

  /// Drops [wallet] from [pubkey]'s list. The legacy key is cleared along with
  /// it when it holds the same connection string — otherwise the wallet would
  /// come straight back on the next read.
  Future<void> deleteNwcWallet(String pubkey, NwcWalletModel wallet) async {
    await setUserWallets(
      removeNwcWallet(await getWallets(), pubkey, wallet.connectionString),
    );

    if (await getYakiWalletNwc() == wallet.connectionString) {
      await _mutateSecureData(_yakiWalletNwc, null);
    }
  }

  Future<void> setSelectedWalletId(String walletId) async {
    await _setPrefsData(_selectedWalletId, walletId);
  }

  String getSelectedWalletId() {
    return _getPrefsData<String>(_selectedWalletId, defaultValue: '') ?? '';
  }

  Future<void> setUseDefaultWallet(bool useDefaultWallet) async {
    await _setPrefsData(_useDefaultWallet, useDefaultWallet);
  }

  Future<bool> getUseDefaultWallet() async {
    final useWallet = _getPrefsData<bool>(_useDefaultWallet);
    if (useWallet == null) {
      await setUseDefaultWallet(false);
      return false;
    }
    return useWallet;
  }

  Future<void> setDefaultWallet(String wallet) async {
    await _setPrefsData(_defaultWallet, wallet);
  }

  Future<String> getDefaultWallet() async {
    final wallet = _getPrefsData<String>(_defaultWallet);
    if (wallet == null || wallet.isEmpty) {
      await setDefaultWallet(defaultExternalWallet);
      return defaultExternalWallet;
    }
    return wallet;
  }

  Future<void> setActiveCurrency(String currency) async {
    await _setPrefsData(_activeCurrency, currency);
  }

  String getActiveCurrency() {
    return _getPrefsData<String>(_activeCurrency, defaultValue: 'usd') ?? 'usd';
  }

  /// Signing Configuration
  Future<void> setAutomaticSigning(bool enable) async {
    await _setPrefsData(_allowAutomaticSigning, enable);
  }

  bool getAutomaticSigning() {
    return _getPrefsData<bool>(_allowAutomaticSigning, defaultValue: true) ??
        false;
  }

  // ==================================================
  // APP SETTINGS & CONFIGURATION
  // ==================================================

  /// General Settings
  String? getSettings() {
    return _getPrefsData<String>(_settings);
  }

  Future<void> setSettings(String settings) async {
    await _setPrefsData(_settings, settings);
  }

  /// App Customization
  Map<String, String> getAppCustomization() {
    final data = _getPrefsData<String>(_appCustomization);
    if (data == null) {
      setAppCustomization({});
      return <String, String>{};
    }
    try {
      return Map<String, String>.from(jsonDecode(data));
    } catch (e) {
      lg.i('Error parsing app customization: $e');
      return <String, String>{};
    }
  }

  Future<void> setAppCustomization(Map<String, String> appCustomization) async {
    await _setPrefsData(_appCustomization, jsonEncode(appCustomization));
  }

  /// Language Configuration
  Future<void> setLanguage({required String language}) async {
    await _setPrefsData(_appLanguage, language);
  }

  Future<void> deleteLanguage() async {
    await prefs.remove(_appLanguage);
  }

  Future<String?> getLanguage() async {
    return _getPrefsData<String>(_appLanguage);
  }

  /// Text Scale Factor
  AppThemeMode getAppThemeMode() {
    final theme = _getPrefsData<String>(_appTheme);

    return AppThemeMode.values.firstWhere(
      (e) => e.name == theme,
      orElse: () => AppThemeMode.graphite,
    );
  }

  void setAppThemeMode(AppThemeMode mode) {
    _setPrefsData(_appTheme, mode.name);
  }

  /// Text Scale Factor
  Color? getAppMainColor() {
    final theme = _getPrefsData<String>(_appMainColor);

    return theme != null ? Color(int.parse(theme, radix: 16)) : null;
  }

  void setAppMainColor(Color color) {
    _setPrefsData(_appMainColor, color.toARGB32().toRadixString(16));
  }

  /// Text Scale Factor
  double getTextScaleFactor() {
    final textScaleFactor = _getPrefsData<double>(_textScaleFactor);
    if (textScaleFactor != null) {
      return textScaleFactor;
    }
    setTextScaleFactor(1.0);
    return 1.0;
  }

  void setTextScaleFactor(double textScaleFactor) {
    _setPrefsData(_textScaleFactor, textScaleFactor);
  }

  /// Analytics and Cache Configuration
  Future<void> setAutomaticCachePurge(bool enable) async {
    await _setPrefsData(_automaticCachePurge, enable);
  }

  bool getAutomaticCachePurge() {
    return _getPrefsData<bool>(_automaticCachePurge, defaultValue: false) ??
        false;
  }

  bool getCrashlyticsDataCollection() {
    final isAvailable = _getPrefsData<bool>(_crashlyticsData);
    if (isAvailable != null) {
      return isAvailable;
    }
    setAnalyticsDataCollection(true);
    return true;
  }

  void setAnalyticsDataCollection(bool analytics) {
    _setPrefsData(_crashlyticsData, analytics);
  }

  /// Media Manager
  List<MediaManagerItem> getMediaManager() {
    final mediaManager = _getPrefsData<String>(_mediaManager);
    if (mediaManager != null) {
      try {
        return mediaManagerFromJson(mediaManager);
      } catch (e) {
        lg.i('Error parsing media manager: $e');
      }
    }
    _setPrefsData(_mediaManager, json.encode([]));
    return [];
  }

  Future<void> setMediaManager(List<MediaManagerItem> status) async {
    await _setPrefsData(_mediaManager, mediaManagerToJson(status));
  }

  // ==================================================
  // USER INTERFACE & EXPERIENCE
  // ==================================================

  /// Onboarding Status
  Future<bool> getOnboardingStatus() async {
    final isAvailable = _getPrefsData(_onboarding);
    if (isAvailable != null) {
      return false;
    }
    await _setPrefsData(_onboarding, true);
    return true;
  }

  /// Points System Status
  bool getPointsSystemStatus() {
    final isAvailable = _getPrefsData(_pointsSystem);
    if (isAvailable != null) {
      return false;
    }
    _setPrefsData(_pointsSystem, true);
    return true;
  }

  /// Disclosure Status
  Future<bool> getDisclosureStatus() async {
    final isAvailable = _getPrefsData(_showDisclosure);
    if (isAvailable != null) {
      return false;
    }
    await _setPrefsData(_showDisclosure, true);
    return true;
  }

  /// Notification Prompter
  bool? getNotificationPrompter() {
    final isAvailable = _getPrefsData<bool>(_notificationPrompter);
    if (isAvailable != null) {
      return isAvailable;
    }
    _setPrefsData(_notificationPrompter, true);
    return null;
  }

  Future<void> removeNotificationPrompter() async {
    await prefs.remove(_notificationPrompter);
  }

  /// Popup Controls
  bool getNewSettingPopup() {
    final data = _getPrefsData<bool>(_showNewSettingPopup);
    if (data == null) {
      setNewSettingPopup(false);
      return true;
    }
    return data;
  }

  Future<void> setNewSettingPopup(bool enable) async {
    await _setPrefsData(_showNewSettingPopup, enable);
  }

  bool getCachePopup() {
    return _getPrefsData<bool>(_showCachePopup, defaultValue: true) ?? true;
  }

  Future<void> setCachePopup(bool enable) async {
    await _setPrefsData(_showCachePopup, enable);
  }

  bool getSeenManageSubsTour() {
    return _getPrefsData<bool>(_seenManageSubsTour, defaultValue: false) ??
        false;
  }

  Future<void> setSeenManageSubsTour() async {
    await _setPrefsData(_seenManageSubsTour, true);
  }

  /// Version News
  bool canDisplayVersionNews(String version) {
    final currentVersion = _getPrefsData<String>(_versionNews);
    _setPrefsData(_versionNews, version);
    return version != currentVersion;
  }

  // ==================================================
  // CONTENT & COMMUNICATION
  // ==================================================

  /// Invite codes made here to share. Codes kept for subscribers look the same,
  /// so this is the only way to tell them apart.
  List<String> getSharedInviteCodes(String pubkey, String community) =>
      _getPrefsData<List<String>>('$pubkey-$_sharedInviteCodes-$community') ??
      const [];

  Future<void> setSharedInviteCodes(
    String pubkey,
    String community,
    List<String> codes,
  ) async {
    await _setPrefsData('$pubkey-$_sharedInviteCodes-$community', codes);
  }

  /// A signed kind 30164 that still has to reach the relays.
  String? getPendingPlans(String pubkey) =>
      _getPrefsData<String>('$pubkey-$_pendingPlans');

  Future<void> setPendingPlans(String pubkey, String? event) async {
    event == null
        ? await prefs.remove('$pubkey-$_pendingPlans')
        : await _setPrefsData('$pubkey-$_pendingPlans', event);
  }

  /// App view config
  String? getAppViewConfig(String pubkey) {
    return _getPrefsData<String>('$pubkey-$_appViewConfig');
  }

  Future<void> setAppViewConfig(String pubkey, String config) async {
    await _setPrefsData('$pubkey-$_appViewConfig', config);
  }

  Future<void> deleteAppViewConfig(String pubkey) async {
    await prefs.remove('$pubkey-$_appViewConfig');
  }

  Future<bool> getTopicsStatus() async {
    final isAvailable = _getPrefsData(_topicsStatus);
    if (isAvailable != null) {
      return false;
    }
    await _setPrefsData(_topicsStatus, true);
    return true;
  }

  Future<void> removeTopicsStatus() async {
    await prefs.remove(_topicsStatus);
  }

  /// Local Mutes
  void setLocalMutes(List<String> localMutes) {
    _setPrefsData(_localMute, localMutes);
  }

  List<String> getLocalMutes() {
    return _getPrefsData<List<String>>(_localMute, defaultValue: <String>[]) ??
        <String>[];
  }

  /// Unsent events
  Future<void> setUnsentEvents(List<String> unsentEvents) async {
    await _setPrefsData(_unsentEvents, unsentEvents);
  }

  Future<void> removeUnsentEvents() async {
    await prefs.remove(_unsentEvents);
  }

  Future<List<String>> getUnsentEvents() async {
    return _getPrefsData<List<String>>(_unsentEvents) ?? <String>[];
  }

  /// Unsent events pubkeys
  Future<void> setUnsentEventsPubkeys(
    Map<String, String> unsentEventsPubkeys,
  ) async {
    await _setPrefsData(_unsentEventsPubkeys, jsonEncode(unsentEventsPubkeys));
  }

  Future<void> removeUnsentEventsPubkeys() async {
    await prefs.remove(_unsentEventsPubkeys);
  }

  Future<Map<String, String>> getUnsentEventsPubkeys() async {
    try {
      final data = _getPrefsData<String>(_unsentEventsPubkeys) ?? '';

      if (data.isNotEmpty) {
        return Map<String, String>.from(jsonDecode(data));
      }
      return <String, String>{};
    } catch (e) {
      return {};
    }
  }

  /// Relays each unsent event may be retried on
  Future<void> setUnsentEventsRelays(Map<String, List<String>> relays) async {
    await _setPrefsData(_unsentEventsRelays, jsonEncode(relays));
  }

  Future<Map<String, List<String>>> getUnsentEventsRelays() async {
    try {
      final data = _getPrefsData<String>(_unsentEventsRelays) ?? '';
      if (data.isEmpty) return {};
      return (jsonDecode(data) as Map<String, dynamic>).map(
        (id, urls) => MapEntry(id, List<String>.from(urls as List)),
      );
    } catch (e) {
      return {};
    }
  }

  /// DM Drafts
  Future<void> setDmsDrafts({
    required Map<String, Map<String, String>> drafts,
  }) async {
    final encode = jsonEncode(drafts);
    await _setPrefsData(_dmsDrafts, encode);
  }

  Future<void> deleteDmsDrafts() async {
    await prefs.remove(_dmsDrafts);
  }

  Future<void> deleteDefaultReaction() async {
    await prefs.remove(_defaultReaction);
  }

  // ==================================================
  // UNPAID NOTES
  // ==================================================

  Future<Map<String, Map<String, String>>> getDmsDrafts() async {
    try {
      final drafts = _getPrefsData<String>(_dmsDrafts);
      if (drafts == null) {
        return {};
      }

      final decoded = jsonDecode(drafts) as Map<String, dynamic>;
      return decoded.map(
        (key, value) => MapEntry(key, Map<String, String>.from(value as Map)),
      );
    } catch (e) {
      lg.i('Error parsing DM drafts: $e');
      return {};
    }
  }

  /// Gift Wrap Management
  int? getDmsHistoryOlderUntil(String pubkey) {
    return _getPrefsData<int>('$pubkey-$_dmHistoryOldestUntil');
  }

  Future<void> setDmsHistoryOlderUntil(String pubkey, int dateTime) async {
    await _setPrefsData('$pubkey-$_dmHistoryOldestUntil', dateTime);
  }

  Future<void> deleteDmsHistoryOlderUntil(String pubkey) async {
    await prefs.remove('$pubkey-$_dmHistoryOldestUntil');
  }

  /// Load local remote signer DMs
  bool? getLoadLocalRemoteSignerDmStatus(String pubkey) {
    return _getPrefsData<bool>('$pubkey-$_loadLocalRemoteSignerDm');
  }

  Future<void> setLoadLocaleRemoteSignerDmStatus(
    String pubkey,
    bool status,
  ) async {
    await _setPrefsData('$pubkey-$_loadLocalRemoteSignerDm', status);
  }

  Future<void> deleteLoadLocaleRemoteSignerDmStatus(String pubkey) async {
    await prefs.remove('$pubkey-$_loadLocalRemoteSignerDm');
  }

  /// Gift Wrap Management
  int? getNewestGiftWrap(String pubkey) {
    return _getPrefsData<int>('$pubkey-$_giftWrapNewestDateTime');
  }

  Future<void> setNewestGiftWrap(String pubkey, int dateTime) async {
    await _setPrefsData('$pubkey-$_giftWrapNewestDateTime', dateTime);
  }

  Future<void> deleteNewestGiftWrap(String pubkey) async {
    await prefs.remove('$pubkey-$_giftWrapNewestDateTime');
  }

  /// Images Links
  Future<List<String>> getImagesLinks(String pubkey) async {
    return _getPrefsData<List<String>>(pubkey, defaultValue: <String>[]) ??
        <String>[];
  }

  Future<void> setImagesLinks(String pubKey, List<String> imagesLinks) async {
    await _setPrefsData(pubKey, imagesLinks);
  }

  // ==================================================
  // FEATURES & SERVICES
  // ==================================================

  /// Translation Services
  Future<void> setTranslateServices({required String ts}) async {
    await _setPrefsData(_translationServices, ts);
  }

  Future<String?> getTranslateServices() async {
    return _getPrefsData<String>(_translationServices);
  }

  /// Auto Translation
  Future<void> setAutoTranslation(String pubkey, bool enable) async {
    await _setPrefsData('$_autoTranslation-$pubkey', enable);
  }

  bool getAutoTranslation(String pubkey) {
    return _getPrefsData<bool>('$_autoTranslation-$pubkey') ?? false;
  }

  /// Nested Replies
  Future<void> setNestedRepliesStatus(String pubkey, bool enable) async {
    await _setPrefsData('$_nestedReplies-$pubkey', enable);
  }

  bool getNestedRepliesStatus(String pubkey) {
    return _getPrefsData<bool>('$_nestedReplies-$pubkey') ?? false;
  }

  /// Reaction Configuration
  Future<void> setDefaultReactions({required Map<String, String> rs}) async {
    await _setPrefsData(_defaultReaction, jsonEncode(rs));
  }

  Future<Map<String, String>> getDefaultReactions() async {
    final data = _getPrefsData<String>(_defaultReaction);
    if (data == null) {
      return {};
    }
    try {
      return Map<String, String>.from(jsonDecode(data));
    } catch (e) {
      lg.i('Error parsing default zap amounts: $e');
      return {};
    }
  }

  Future<void> setOneTapReaction(bool enable) async {
    await _setPrefsData(_enableOneTapReaction, enable);
  }

  Future<bool> getOneTapReaction() async {
    return _getPrefsData<bool>(_enableOneTapReaction, defaultValue: false) ??
        false;
  }

  /// Zap Configuration
  Future<void> setDefaultZapAmount({required Map<String, int> ts}) async {
    await _setPrefsData(_defaultZapAmounts, jsonEncode(ts));
  }

  Future<Map<String, int>> getDefaultZapAmount() async {
    final data = _getPrefsData<String>(_defaultZapAmounts);
    if (data == null) {
      return {};
    }
    try {
      return Map<String, int>.from(jsonDecode(data));
    } catch (e) {
      lg.i('Error parsing default zap amounts: $e');
      return {};
    }
  }

  Future<void> setOneTapZap(bool enable) async {
    await _setPrefsData(_enableOneTapZap, enable);
  }

  Future<bool> getOneTapZap() async {
    return _getPrefsData<bool>(_enableOneTapZap, defaultValue: false) ?? false;
  }

  /// Messaging Configuration
  bool isUsingNip44() {
    final isAvailable = _getPrefsData<bool>(_messagingNip);
    if (isAvailable != null) {
      return isAvailable;
    }
    _setPrefsData(_messagingNip, true);
    return true;
  }

  Future<void> setUsedNip(bool isUsingNip44) async {
    await _setPrefsData(_messagingNip, isUsingNip44);
  }

  List<String> getOpenedGifts() {
    return _getPrefsData<List<String>>(_openedGifts) ?? [];
  }

  Future<void> addOpenedGift(String preimage) async {
    final current = getOpenedGifts();
    if (!current.contains(preimage)) {
      current.add(preimage);
      await _setPrefsData(_openedGifts, current);
    }
  }

  // ==================================================
  // NOTIFICATIONS & FLASH NEWS
  // ==================================================

  /// Notifications Management
  Map<String, List<String>> getNotifications(bool isRegistered) {
    final notificationsData = _getPrefsData<String>(
      isRegistered ? _registeredNotifications : _newNotifications,
    );

    if (notificationsData != null) {
      try {
        final map = Map<String, List<dynamic>>.from(
          jsonDecode(notificationsData),
        );
        final Map<String, List<String>> newMap = {};

        map.forEach((key, value) {
          newMap[key] = value.cast<String>();
        });

        return newMap;
      } catch (e) {
        lg.i('Error parsing notifications: $e');
      }
    }

    _setPrefsData(
      isRegistered ? _registeredNotifications : _newNotifications,
      json.encode({}),
    );
    return {};
  }

  Future<void> setNotifications(
    Map<String, List<String>> notifications,
    bool isRegistered,
  ) async {
    await _setPrefsData<String>(
      isRegistered ? _registeredNotifications : _newNotifications,
      jsonEncode(notifications),
    );
  }

  Future<void> clearNotifications() async {
    await prefs.remove(_registeredNotifications);
  }

  /// Flash News Management
  Future<void> clearPendingFlashNews() async {
    await prefs.remove(_pendingFlashNews);
  }

  // ==================================================
  // UTILITY METHODS
  // ==================================================

  /// Clear all data (for testing or reset purposes)
  Future<void> clearAllData() async {
    if (!isDesktopPlatform) {
      try {
        await prefs.clear();
        await secureStorage.deleteAll();
      } catch (e) {
        lg.i('Error clearing all data: $e');
      }
      return;
    }
    await _queueSecureMutation(() async {
      await secureStorage.deleteAll();
      if ((await secureStorage.readAll()).isNotEmpty) {
        throw StateError('Secure storage verification failed');
      }
    });
    if (!await prefs.clear()) {
      throw StateError('Preferences could not be cleared');
    }
  }

  /// Get storage info (for debugging)
  Future<Map<String, dynamic>> getStorageInfo() async {
    try {
      final prefsKeys = prefs.getKeys();
      final secureKeys = await secureStorage.readAll();

      return {
        'prefsKeys': prefsKeys.length,
        'secureKeys': secureKeys.keys.length,
        'totalKeys': prefsKeys.length + secureKeys.keys.length,
      };
    } catch (e) {
      lg.i('Error getting storage info: $e');
      return {};
    }
  }
  // ==================================================
  // CASHU TOKENS
  // ==================================================

  List<String> getCashuTokens(String pubkey) {
    return _getPrefsData<List<String>>('$_cashuTokens$pubkey') ?? [];
  }

  Future<void> setCashuTokens(String pubkey, List<String> tokens) async {
    await _setPrefsData('$_cashuTokens$pubkey', tokens);
  }

  bool getUserWalletType(String pubkey) {
    return _getPrefsData<bool>(
          '$pubkey-$_userWalletType',
          defaultValue: false,
        ) ??
        false;
  }

  Future<void> setUserWalletType(String pubkey, bool isCashu) async {
    await _setPrefsData('$pubkey-$_userWalletType', isCashu);
  }

  String getUserActiveMint(String pubkey) {
    return _getPrefsData<String>(
          '$pubkey-$_userActiveMint',
          defaultValue: '',
        ) ??
        '';
  }

  Future<void> setUserActiveMint(String pubkey, String mintUrl) async {
    await _setPrefsData('$pubkey-$_userActiveMint', mintUrl);
  }
}
