import 'dart:convert';
import 'dart:developer';

import 'package:bip340/bip340.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/event_signer/remote_event_signer.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/pomegranate/pomegranate.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:yaki_pro/models/settings_data.dart';

import '../../initializers.dart';
import '../../models/app_client_model.dart';
import '../../repositories/http_functions_repository.dart';
import '../../repositories/localdatabase_repository.dart';
import '../../repositories/nostr_functions_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import 'identity_storage_failure.dart';
import '../second_reader_cubit/second_reader_cubit.dart';

part 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  SettingsCubit({bool? blockLegacyMigration})
    : _blockLegacyMigration = blockLegacyMigration ?? isDesktopPlatform,
      super(
        const SettingsState(
          key: null,
          isExternalKey: false,
          externalKeyType: null,
          refreshSettingData: false,
          appClients: {},
        ),
      );

  final bool _blockLegacyMigration;
  bool _identityRestartRequired = false;
  Future<void> _identityTransitionTail = Future.value();

  Future<void> _queueIdentityTransition(Future<void> Function() action) {
    final transition = _identityTransitionTail.then((_) {
      if (_identityRestartRequired) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.interruptedUpdate,
        );
      }
      return action();
    });
    _identityTransitionTail = transition.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return transition;
  }

  SettingData? _settingData;

  SettingData get settingData => _settingData!;

  // For internal keys: _key is the private key (hex).
  // For external signers: _key is the public key (hex).
  String? _key;
  bool _isExternalSigner = false;
  ExternalKeyType? _externalKeyType;
  PomSetup? _pomegranateSetup;

  String? get key => _key;

  /// The central and operator set this Google account was registered with.
  /// Recovery needs both: other clients commonly use 2-of-3 where we use 4-of-6.
  PomSetup? get pomegranateSetup => _pomegranateSetup;

  String get imageService => _settingData!.imageService;

  bool get backgroundService => _settingData!.backgroundService ?? true;

  bool get linkPreview => _settingData!.linkPreview ?? true;

  bool get useExternalBrowser => _settingData!.useExternalBrowser ?? true;

  bool? get videoPreview => _settingData!.videoPreview ?? true;

  bool? get imagePreview => _settingData!.imagePreview ?? true;

  bool? get gossip => _settingData!.gossip ?? false;

  bool get useCompactReplies => _settingData!.useCompactReplies;

  int? get themeColor => _settingData!.themeColor;

  int get followeesRelayMinCount =>
      _settingData!.followeesRelayMinCount ?? DEFAULT_FOLLOWEES_RELAY_MIN_COUNT;

  int get broadcastToInboxMaxCount =>
      _settingData!.broadcastToInboxMaxCount ??
      DEFAULT_BROADCAST_TO_INBOX_MAX_COUNT;

  bool get isExternalSignerKey => _isExternalSigner;

  bool get isExternalSignerAmber {
    return _externalKeyType == null ||
        _externalKeyType == ExternalKeyType.Amber;
  }

  bool get isExternalGoogle => _externalKeyType == ExternalKeyType.Google;

  String _publicKeyFromKey(String k) => _isExternalSigner ? k : getPublicKey(k);

  String? getSecretKey(String pubkey) {
    try {
      if (_key == null || _isExternalSigner) return null;
      final pk = getPublicKey(_key!);
      return pubkey == pk ? _key : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> init() async {
    if (_blockLegacyMigration) {
      try {
        await _checkDesktopLegacyRecords();
        await localDatabaseRepository.prepareDesktopSnapshot(
          validate: (snapshot) {
            _validateDesktopIdentity([
              snapshot.key,
              snapshot.isExternal.toString(),
              snapshot.externalType,
              snapshot.pomegranateSetup,
            ]);
            final remote = snapshot.remoteSigners;
            if (remote != null) {
              final decoded = jsonDecode(remote);
              if (decoded is! List || decoded.any((item) => item is! String)) {
                throw const IdentityStorageFailure(
                  IdentityStorageFailureReason.unavailable,
                );
              }
            }
          },
        );
        if (!localDatabaseRepository.usesDesktopSnapshot) {
          await localDatabaseRepository.recoverPendingIdentityTransition();
          await localDatabaseRepository.verifyIdentityTransition();
        }
      } on IdentityTransitionIncomplete {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.interruptedUpdate,
        );
      }
    }
    if (!_blockLegacyMigration) {
      await localDatabaseRepository.preparePhoneStorage();
      await _bestEffort(localDatabaseRepository.removeFromKeyMap);
    }
    final settingStr = localDatabaseRepository.getSettings();

    if (StringUtil.isNotBlank(settingStr)) {
      final saved = _decodeSettings(settingStr!);
      if (saved != null) {
        _settingData = saved;

        if (!_blockLegacyMigration &&
            await localDatabaseRepository.resumePhoneIdentityRemoval()) {
          emit(
            state.copyWith(
              settingsData: _settingData,
              refreshSettingData: !state.refreshSettingData,
            ),
          );
          return;
        }

        final data = await Future.wait([
          localDatabaseRepository.getNostrKey(),
          localDatabaseRepository.getNostrKeyIsExternal(),
          localDatabaseRepository.getNostrKeyExternalType(),
          localDatabaseRepository.getPomegranateSetup(),
        ]);

        if (_blockLegacyMigration) {
          _validateDesktopIdentity(data);
        }

        _key = data[0];
        _isExternalSigner = data[1] == 'true';

        if (_isExternalSigner && data[2] != null) {
          _externalKeyType = ExternalKeyType.values.firstWhere(
            (e) => e.name == data[2],
            orElse: () => ExternalKeyType.Amber,
          );
        }

        if (data[3] != null) {
          try {
            _pomegranateSetup = PomSetup.fromJson(
              jsonDecode(data[3]!) as Map<String, dynamic>,
            );
          } catch (_) {}
        }

        if (_key == null &&
            (_blockLegacyMigration || !localDatabaseRepository.ignoresKeyMap)) {
          await _migrateFromKeyMap();
        }

        emit(
          SettingsState(
            key: _key,
            isExternalKey: _isExternalSigner,
            externalKeyType: _externalKeyType,
            appClients: state.appClients,
            settingsData: _settingData,
            refreshSettingData: !state.refreshSettingData,
          ),
        );

        return;
      }
    }

    if (_blockLegacyMigration) {
      final identityRecords = await Future.wait([
        localDatabaseRepository.getNostrKey(),
        localDatabaseRepository.getNostrKeyIsExternal(),
        localDatabaseRepository.getNostrKeyExternalType(),
        localDatabaseRepository.getPomegranateSetup(),
        localDatabaseRepository.getKeysMap(),
        localDatabaseRepository.getKeysExternalStatus(),
        localDatabaseRepository.getExternalKeysType(),
      ]);
      if (identityRecords.any((record) => record != null)) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.unavailable,
        );
      }
    }
    _settingData = SettingData();
  }

  SettingData? _decodeSettings(String encoded) {
    try {
      final jsonMap = json.decode(encoded);
      return jsonMap == null ? null : SettingData.fromJson(jsonMap);
    } catch (_) {
      if (_blockLegacyMigration) rethrow;
      // On a phone this would look like unreadable account storage, and
      // removing the account would not fix it.
      return SettingData();
    }
  }

  Future<void> _checkDesktopLegacyRecords() async {
    final records = await Future.wait([
      localDatabaseRepository.getKeysMap(),
      localDatabaseRepository.getKeysExternalStatus(),
      localDatabaseRepository.getExternalKeysType(),
    ]);
    for (final record in records.whereType<String>()) {
      final decoded = jsonDecode(record);
      if (decoded is! Map) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.unavailable,
        );
      }
      if (decoded.isNotEmpty) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.legacyMigrationBlocked,
        );
      }
    }
  }

  void _validateDesktopIdentity(List<String?> data) {
    final key = data[0];
    final external = data[1];
    final type = data[2];
    final setup = data[3];
    if (key == null) {
      if ((external != null && external != 'false') ||
          type != null ||
          setup != null) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.unavailable,
        );
      }
      return;
    }
    if (!RegExp(r'^[0-9a-fA-F]{64}$').hasMatch(key) ||
        (external != 'true' && external != 'false')) {
      throw const IdentityStorageFailure(
        IdentityStorageFailureReason.unavailable,
      );
    }
    if (external == 'true') {
      if (!ExternalKeyType.values.any((value) => value.name == type)) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.unavailable,
        );
      }
      if (type != ExternalKeyType.Google.name && setup != null) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.unavailable,
        );
      }
    } else {
      if (type != null || setup != null) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.unavailable,
        );
      }
      try {
        getPublicKey(key);
      } catch (_) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.unavailable,
        );
      }
    }
    if (setup != null) {
      try {
        PomSetup.fromJson(jsonDecode(setup) as Map<String, dynamic>);
      } catch (_) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.unavailable,
        );
      }
    }
  }

  // Migrate users who had data in the old map-based key storage.
  Future<void> _migrateFromKeyMap() async {
    final keyMapJson = await localDatabaseRepository.getKeysMap();
    if (keyMapJson == null) return;
    final isExternalJson = await localDatabaseRepository
        .getKeysExternalStatus();
    final externalTypeJson = await localDatabaseRepository
        .getExternalKeysType();

    try {
      final keyMap = jsonDecode(keyMapJson) as Map<String, dynamic>?;
      if (keyMap == null || keyMap.isEmpty) return;

      if (_blockLegacyMigration) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.legacyMigrationBlocked,
        );
      }

      final isExternalMap = isExternalJson != null
          ? jsonDecode(isExternalJson) as Map<String, dynamic>?
          : null;
      final externalTypeMap = externalTypeJson != null
          ? jsonDecode(externalTypeJson) as Map<String, dynamic>?
          : null;

      final firstEntry = keyMap.entries.first;
      _key = firstEntry.value as String;
      _isExternalSigner = isExternalMap?[firstEntry.key] == true;

      if (_isExternalSigner) {
        final typeName = externalTypeMap?[firstEntry.key] as String?;
        _externalKeyType = typeName != null
            ? ExternalKeyType.values.firstWhere(
                (e) => e.name == typeName,
                orElse: () => ExternalKeyType.Amber,
              )
            : ExternalKeyType.Amber;
      }

      await _persistKey();

      log('Migrated key from legacy key map storage');
    } catch (e) {
      // An inaccessible or partially written store is not an empty account.
      // Abort initialization instead of continuing with uncertain identity.
      if (_blockLegacyMigration) rethrow;
      // On a phone the old records are untouched, so the next launch retries.
      // Only the type: a JSON error quotes its input, which holds the key.
      lg.i('Legacy key migration failed: ${e.runtimeType}');
    }
  }

  Future<void> doLogin() async {
    BotToastUtils.showSuccess(t.loggingIn.capitalizeFirst());

    final c = BotToastUtils.showLoading();

    final String key = _key!;
    final String publicKey = _publicKeyFromKey(key);

    currentSigner = _isExternalSigner
        ? isExternalSignerAmber
              ? AmberEventSigner(publicKey)
              : nostrRepository.remoteSigners[publicKey]
        : Bip340EventSigner(key, publicKey);

    nc.setSigner(currentSigner);
    currentUserRelayList.pubkey = currentSigner!.getPublicKey();

    try {
      nostrRepository.setCurrentUserDraft();
      AppInitializer.initRelays();
    } catch (e) {
      lg.i(e);
    }

    if (currentSigner?.canSign() ?? false) {}

    saveAndUpdate();
    c.call();
  }

  Future<void> onLogoutTap({
    bool routerBack = true,
    required Function() onPop,
  }) => _blockLegacyMigration
      ? _queueIdentityTransition(() async {
          final c = BotToastUtils.showLoading();
          currentSigner = null;
          nc.setSigner(currentSigner);
          nostrRepository.setCurrentSignerState(null);
          await nostrRepository.setCurrentUserDraft();
          try {
            await localDatabaseRepository.persistIdentity(
              key: null,
              isExternal: false,
              externalType: null,
              pomegranateSetup: null,
            );
          } catch (_) {
            _identityRestartRequired = true;
            _key = null;
            await saveAndUpdate();
            c.call();
            BotToastUtils.showError(
              identityMutationGuidance(
                LocaleSettings.currentLocale.languageCode,
              ),
            );
            throw const IdentityStorageFailure(
              IdentityStorageFailureReason.interruptedUpdate,
            );
          }
          _key = null;
          _isExternalSigner = false;
          _externalKeyType = null;
          _pomegranateSetup = null;
          BotToastUtils.showSuccess(t.loggingOut.capitalizeFirst());

          saveAndUpdate();

          // ponytail: best-effort network cleanup, must not block the logout
          // itself if a relay/dio call fails or times out
          try {
            await nostrRepository.clearData();
            await HttpFunctionsRepository.yakiProResetDio();
            await _resetUserData();
          } catch (e) {
            lg.i(e);
          }

          c.call();

          if (routerBack) {
            onPop.call();
          }
        })
      : _mobileLogoutTap(routerBack: routerBack, onPop: onPop);

  Future<void> _mobileLogoutTap({
    bool routerBack = true,
    required Function() onPop,
  }) async {
    BotToastUtils.showSuccess(t.loggingOut.capitalizeFirst());

    final c = BotToastUtils.showLoading();
    final account = _currentPubkey;
    var removed = true;

    try {
      _key = null;
      _isExternalSigner = false;
      _externalKeyType = null;
      _pomegranateSetup = null;
      currentSigner = null;
      nc.setSigner(currentSigner);
      nostrRepository.setCurrentSignerState(null);

      removed = await _removePhoneAccount(account);
      nostrRepository.remoteSigners = {};

      saveAndUpdate();

      // Best-effort cleanup: each step runs even if an earlier one fails, so
      // a relay or network error can't leave the previous account's data.
      await _bestEffort(nostrRepository.clearData);
      await _bestEffort(HttpFunctionsRepository.yakiProResetDio);
      await _bestEffort(_resetUserData);
    } finally {
      c.call();
    }

    if (!removed) BotToastUtils.showError(t.logoutKeyNotRemoved);

    if (routerBack) {
      onPop.call();
    }
  }

  Future<void> deleteUserAccount({required Function() onSuccess}) async {
    final c = BotToastUtils.showLoading();

    try {
      final event = await Event.genEvent(
        kind: EventKind.METADATA,
        content: json.encode({'name': 'unknown', 'deleted': true}),
        tags: [],
        signer: currentSigner,
      );

      if (event == null) {
        c.call();
        return;
      }

      final isSuccessful = await NostrFunctionsRepository.sendEvent(
        event: event,
        relays: currentUserRelayList.urls.toList(),
        setProgress: true,
      );

      if (isSuccessful) {
        await metadataCubit.saveMetadata(Metadata.fromEvent(event)!);
        onSuccess.call();
      } else {
        BotToastUtils.showError(t.note_editor_error_sending);
      }
    } catch (e) {
      lg.i(e);
    }

    c.call();
  }

  String? get _currentPubkey {
    final k = _key;
    if (k == null) return null;
    try {
      return _publicKeyFromKey(k);
    } catch (_) {
      return null;
    }
  }

  Future<bool> _bestEffort(Future<void> Function() step) async {
    try {
      await step();
      return true;
    } catch (e) {
      // Only the type: a JSON error quotes its input, which can hold a key.
      lg.i('SettingsCubit: ${e.runtimeType}');
      return false;
    }
  }

  /// Whether the account's key is gone from the phone.
  Future<bool> _removePhoneAccount(String? account) async {
    final isPlanned =
        account == null ||
        await _bestEffort(
          () => localDatabaseRepository.planKeyMapRemoval(account),
        );
    final isRemoved = await _bestEffort(
      localDatabaseRepository.removePhoneIdentity,
    );
    final isForgotten = await _bestEffort(
      localDatabaseRepository.removeFromKeyMap,
    );
    return isPlanned && isRemoved && isForgotten;
  }

  Future<void> onAllLogout() => _blockLegacyMigration
      ? _queueIdentityTransition(() async {
          BotToastUtils.showWarning(t.disconnecting.capitalizeFirst());
          final c = BotToastUtils.showLoading();
          final loggedOutPubkey = _currentPubkey;

          currentSigner = null;
          nc.setSigner(null);
          nostrRepository.setCurrentSignerState(null);
          await nostrRepository.setCurrentUserDraft();
          try {
            await localDatabaseRepository.persistIdentity(
              key: null,
              isExternal: false,
              externalType: null,
              pomegranateSetup: null,
            );
          } catch (_) {
            _identityRestartRequired = true;
            _key = null;
            await saveAndUpdate();
            c.call();
            BotToastUtils.showError(
              identityMutationGuidance(
                LocaleSettings.currentLocale.languageCode,
              ),
            );
            throw const IdentityStorageFailure(
              IdentityStorageFailureReason.interruptedUpdate,
            );
          }
          _key = null;
          _isExternalSigner = false;
          _externalKeyType = null;
          _pomegranateSetup = null;

          await nostrRepository.clearData();
          await HttpFunctionsRepository.yakiProResetDio();
          await _resetUserData();
          if (loggedOutPubkey != null) {
            await _bestEffort(
              () => nostrRepository.removeRemoteSigner(loggedOutPubkey),
            );
          }

          currentSigner = null;
          nc.setSigner(currentSigner);
          nostrRepository.setCurrentSignerState(null);
          nostrRepository.setCurrentUserDraft();

          c.call();
          saveAndUpdate();
        })
      : _mobileAllLogout();

  Future<void> _mobileAllLogout() async {
    BotToastUtils.showWarning(t.disconnecting.capitalizeFirst());
    final c = BotToastUtils.showLoading();
    final account = _currentPubkey;

    _key = null;
    _isExternalSigner = false;
    _externalKeyType = null;
    _pomegranateSetup = null;

    await _removePhoneAccount(account);
    nostrRepository.remoteSigners = {};

    await nostrRepository.clearData();
    await HttpFunctionsRepository.yakiProResetDio();
    await _resetUserData();

    currentSigner = null;
    nc.setSigner(currentSigner);
    nostrRepository.setCurrentSignerState(null);
    nostrRepository.setCurrentUserDraft();

    c.call();
    saveAndUpdate();
  }

  /// Clears every piece of user-scoped state so nothing leaks into the next
  /// account: metadata cache (memory + DB), app clients, drafts, pending
  /// unsent events and the YakiPro backend session. Device-level preferences
  /// (theme, language, upload settings) are intentionally kept.
  Future<void> _resetUserData() async {
    await metadataCubit.clear();

    emit(state.copyWith(appClients: {}));

    await nostrRepository.setCurrentUserDraft();

    unsentEventsCubit.clearUnsentEvents();

    yakiProAuthCubit.reset();
    subscriptionCubit.reset();
    analyticsCubit.reset();
    mediaServersCubit.reset();
    await SecondReaderCubit.clearAllReactions();
  }

  Future<void> addAndChangeKey(
    String key,
    bool isExternalSigner, {
    bool fetchData = false,
    ExternalKeyType externalKeyType = ExternalKeyType.Bunker,
    RemoteEventSigner? remoteSigner,
    PomSetup? pomegranateSetup,
    bool Function()? isCurrentAttempt,
  }) => _blockLegacyMigration
      ? _queueIdentityTransition(() async {
          if (isCurrentAttempt?.call() == false) {
            throw StateError('Signer attempt is no longer current');
          }
          final candidateSetup = externalKeyType == ExternalKeyType.Google
              ? pomegranateSetup
              : null;
          final publicKey = isExternalSigner ? key : getPublicKey(key);
          final candidateSigner = isExternalSigner
              ? (externalKeyType == ExternalKeyType.Bunker ||
                        externalKeyType == ExternalKeyType.Google)
                    ? remoteSigner
                    : AmberEventSigner(publicKey)
              : Bip340EventSigner(key, publicKey);
          if (candidateSigner == null ||
              candidateSigner.getPublicKey() != publicKey) {
            throw StateError('Signer identity is unavailable or mismatched');
          }
          currentSigner = null;
          nc.setSigner(null);
          nostrRepository.setCurrentSignerState(null);
          await nostrRepository.setCurrentUserDraft();
          await nostrRepository.clearData();
          await HttpFunctionsRepository.yakiProResetDio();
          await _resetUserData();
          final previousRemoteSigners = nostrRepository.remoteSigners;
          final candidateRemoteSigners = candidateSigner is RemoteEventSigner
              ? {...nostrRepository.remoteSigners, publicKey: candidateSigner}
              : null;
          try {
            await localDatabaseRepository.persistIdentity(
              key: key,
              isExternal: isExternalSigner,
              externalType: isExternalSigner ? externalKeyType.name : null,
              pomegranateSetup: candidateSetup == null
                  ? null
                  : jsonEncode(candidateSetup.toJson()),
              remoteSignerData: candidateRemoteSigners == null
                  ? null
                  : jsonEncode(
                      candidateRemoteSigners.values
                          .map((e) => e.toJson())
                          .toList(),
                    ),
            );
            await localDatabaseRepository.verifyPersistedIdentity();
          } catch (error) {
            if (kDebugMode) {
              debugPrint(
                'Desktop identity login failed during secure storage.',
              );
              if (error is PlatformException &&
                  error.code == 'Unexpected security result code' &&
                  error.details is int) {
                debugPrint('Keychain status: ${error.details as int}');
              }
            }
            _identityRestartRequired = true;
            _key = null;
            await saveAndUpdate();
            throw const IdentityStorageFailure(
              IdentityStorageFailureReason.interruptedUpdate,
            );
          }

          try {
            _key = key;
            _isExternalSigner = isExternalSigner;
            _externalKeyType = isExternalSigner ? externalKeyType : null;
            _pomegranateSetup = candidateSetup;
            if (candidateRemoteSigners != null) {
              nostrRepository.remoteSigners = candidateRemoteSigners;
            }
            currentSigner = candidateSigner;
            nc.setSigner(currentSigner);
            await nostrRepository.setCurrentUserDraft();
            nostrRepository.setCurrentSignerState(currentSigner);
            await saveAndUpdate(updateUI: fetchData);
            if (currentSigner != null) {
              await mediaServersCubit.loadMediaManager();
            }
          } catch (_) {
            if (kDebugMode) {
              debugPrint('Desktop identity login failed after secure storage.');
            }
            _identityRestartRequired = true;
            _key = null;
            _isExternalSigner = false;
            _externalKeyType = null;
            _pomegranateSetup = null;
            currentSigner = null;
            nostrRepository.remoteSigners = previousRemoteSigners;
            try {
              nc.setSigner(null);
            } finally {
              nostrRepository.setCurrentSignerState(null);
            }
            await saveAndUpdate();
            throw const IdentityStorageFailure(
              IdentityStorageFailureReason.interruptedUpdate,
            );
          }

          if (fetchData) {}
        })
      : _mobileAddAndChangeKey(
          key,
          isExternalSigner,
          fetchData: fetchData,
          externalKeyType: externalKeyType,
          remoteSigner: remoteSigner,
          pomegranateSetup: pomegranateSetup,
        );

  Future<void> _mobileAddAndChangeKey(
    String key,
    bool isExternalSigner, {
    bool fetchData = false,
    ExternalKeyType externalKeyType = ExternalKeyType.Bunker,
    RemoteEventSigner? remoteSigner,
    PomSetup? pomegranateSetup,
  }) async {
    // Switching accounts must tear down the previous one as thoroughly as a
    // logout does: relays, caches, drafts and the backend session.
    await nostrRepository.clearData();
    await HttpFunctionsRepository.yakiProResetDio();
    await _resetUserData();

    _key = key;
    _isExternalSigner = isExternalSigner;
    _externalKeyType = isExternalSigner ? externalKeyType : null;
    _pomegranateSetup = externalKeyType == ExternalKeyType.Google
        ? pomegranateSetup
        : null;

    final publicKey = _publicKeyFromKey(key);

    final signer = isExternalSigner
        ? (externalKeyType == ExternalKeyType.Bunker ||
                  externalKeyType == ExternalKeyType.Google)
              ? remoteSigner
              : AmberEventSigner(publicKey)
        : Bip340EventSigner(key, publicKey);

    try {
      await localDatabaseRepository.removePhoneIdentity();
      // Otherwise adding this signer would write older accounts' secrets back.
      nostrRepository.remoteSigners = {};
      if (signer is RemoteEventSigner) {
        await nostrRepository.addRemoteSigner(signer);
      }
      await _mobilePersistKey();
    } catch (_) {
      _key = null;
      _isExternalSigner = false;
      _externalKeyType = null;
      _pomegranateSetup = null;
      currentSigner = null;
      nc.setSigner(null);
      nostrRepository.setCurrentSignerState(null);
      nostrRepository.remoteSigners = {};
      await _bestEffort(localDatabaseRepository.removePhoneIdentity);
      rethrow;
    }

    saveAndUpdate(updateUI: fetchData);

    currentSigner = signer;
    nc.setSigner(currentSigner);
    nostrRepository.setCurrentSignerState(currentSigner);

    if (currentSigner != null) {
      await mediaServersCubit.loadMediaManager();
    }

    if (fetchData) {}
  }

  Future<void> _mobilePersistKey() => localDatabaseRepository.savePhoneIdentity(
    key: _key!,
    isExternal: _isExternalSigner,
    externalType: _isExternalSigner ? _externalKeyType?.name : null,
    pomegranateSetup: _pomegranateSetup == null
        ? null
        : jsonEncode(_pomegranateSetup!.toJson()),
  );

  Future<void> _persistKey() async {
    if (!_blockLegacyMigration) {
      return _mobilePersistKey();
    }
    await localDatabaseRepository.persistIdentity(
      key: _key,
      isExternal: _isExternalSigner,
      externalType: _isExternalSigner ? _externalKeyType?.name : null,
      pomegranateSetup: _pomegranateSetup == null
          ? null
          : jsonEncode(_pomegranateSetup!.toJson()),
    );
  }

  set settingData(SettingData o) {
    _settingData = o;
    saveAndUpdate();
  }

  set linkPreview(bool o) {
    _settingData!.linkPreview = o;
    saveAndUpdate();
  }

  set useExternalBrowser(bool o) {
    _settingData!.useExternalBrowser = o;
    saveAndUpdate();
  }

  set useCompactReplies(bool o) {
    _settingData!.useCompactReplies = o;
    saveAndUpdate();
  }

  set videoPreview(bool? o) {
    _settingData!.videoPreview = o;
    saveAndUpdate();
  }

  set imageService(String o) {
    _settingData!.imageService = o;
    saveAndUpdate();
  }

  set imagePreview(bool? o) {
    _settingData!.imagePreview = o;
    saveAndUpdate();
  }

  set backgroundService(bool? o) {
    _settingData!.backgroundService = o;
    saveAndUpdate();
  }

  set gossip(bool? o) {
    _settingData!.gossip = o;
    saveAndUpdate();
  }

  set followeesRelayMinCount(int? o) {
    _settingData!.followeesRelayMinCount = o;
    saveAndUpdate();
  }

  set broadcastToInboxMaxCount(int? o) {
    _settingData!.broadcastToInboxMaxCount = o;
    saveAndUpdate();
  }

  Future<void> saveAndUpdate({bool updateUI = true}) async {
    _settingData!.updatedTime = DateTime.now().millisecondsSinceEpoch;
    final m = _settingData!.toJson();
    final jsonStr = json.encode(m);
    localDatabaseRepository.setSettings(jsonStr);

    // updateUI: false persists without emitting — lets a caller install a key
    // and only flip _RootPage once the account is fully ready.
    if (!updateUI) {
      return;
    }

    emit(
      SettingsState(
        key: _key,
        isExternalKey: _isExternalSigner,
        externalKeyType: _externalKeyType,
        appClients: state.appClients,
        settingsData: _settingData,
        refreshSettingData: !state.refreshSettingData,
      ),
    );
  }

  //* Apps clients

  Future<void> getAppClient(String client) async {
    try {
      if (client.startsWith(EventKind.APPLICATION_INFO.toString())) {
        final eventCoordinate = Nip33.getEventCoordinates(['a', client, '']);

        if (eventCoordinate != null &&
            state.appClients[eventCoordinate.identifier] != null) {
          return;
        }

        final appClients = Map<String, AppClientModel>.from(state.appClients);

        nc.doQuery(
          [
            Filter(
              kinds: [EventKind.APPLICATION_INFO],
              d: [eventCoordinate!.identifier],
            ),
          ],
          currentUserRelayList.writes,
          eventCallBack: (event, relay) {
            try {
              if (event.kind == EventKind.APPLICATION_INFO) {
                final appClient = AppClientModel.fromEvent(event);
                final oldAppClient = appClients[appClient.identifier];

                if (oldAppClient == null ||
                    oldAppClient.createdAt.compareTo(appClient.createdAt) < 1) {
                  appClients[appClient.identifier] = appClient;
                  if (appClients.isNotEmpty) {
                    emit(state.copyWith(appClients: appClients));
                  }
                }
              }
            } catch (e, stack) {
              lg.i(stack);
              lg.i(e);
            }
          },
        );
      }
    } catch (e) {
      lg.i(e);
    }
  }

  Future<void> getYakiHonneApp() async {
    final appClients = Map<String, AppClientModel>.from(state.appClients);

    await nc.doQuery(
      [
        Filter(kinds: [EventKind.APPLICATION_INFO], authors: [yakihonneHex]),
      ],
      currentUserRelayList.writes,
      timeOut: 1,
      eventCallBack: (event, relay) {
        if (event.kind == EventKind.APPLICATION_INFO) {
          final appClient = AppClientModel.fromEvent(event);

          final oldAppClient = appClients[appClient.identifier];

          if (oldAppClient == null ||
              oldAppClient.createdAt.compareTo(appClient.createdAt) < 1) {
            appClients[appClient.identifier] = appClient;
          }
        }
      },
    );

    if (appClients.isNotEmpty) {
      emit(state.copyWith(appClients: appClients));
    }
  }
}
