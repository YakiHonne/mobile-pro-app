import 'dart:convert';
import 'dart:developer';

import 'package:bip340/bip340.dart';
import 'package:equatable/equatable.dart';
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
import '../../repositories/nostr_functions_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';
import '../second_reader_cubit/second_reader_cubit.dart';

part 'settings_state.dart';

class SettingsCubit extends Cubit<SettingsState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  SettingsCubit()
    : super(
        const SettingsState(
          key: null,
          isExternalKey: false,
          externalKeyType: null,
          refreshSettingData: false,
          appClients: {},
        ),
      );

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
    final settingStr = localDatabaseRepository.getSettings();

    if (StringUtil.isNotBlank(settingStr)) {
      final jsonMap = json.decode(settingStr!);
      if (jsonMap != null) {
        _settingData = SettingData.fromJson(jsonMap);

        final data = await Future.wait([
          localDatabaseRepository.getNostrKey(),
          localDatabaseRepository.getNostrKeyIsExternal(),
          localDatabaseRepository.getNostrKeyExternalType(),
          localDatabaseRepository.getPomegranateSetup(),
        ]);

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

        if (_key == null) {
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

    _settingData = SettingData();
  }

  // Migrate users who had data in the old map-based key storage.
  Future<void> _migrateFromKeyMap() async {
    try {
      final keyMapJson = await localDatabaseRepository.getKeysMap();
      if (keyMapJson == null) return;

      final keyMap = jsonDecode(keyMapJson) as Map<String, dynamic>?;
      if (keyMap == null || keyMap.isEmpty) return;

      final isExternalJson = await localDatabaseRepository
          .getKeysExternalStatus();
      final externalTypeJson = await localDatabaseRepository
          .getExternalKeysType();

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
      log('Key map migration failed: $e');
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
  }) async {
    BotToastUtils.showSuccess(t.loggingOut.capitalizeFirst());

    final c = BotToastUtils.showLoading();

    try {
      final loggedOutPubkey = _currentPubkey;

      _key = null;
      _isExternalSigner = false;
      _externalKeyType = null;
      _pomegranateSetup = null;
      currentSigner = null;
      nc.setSigner(currentSigner);
      nostrRepository.setCurrentSignerState(null);

      await localDatabaseRepository.deleteNostrKey();
      await localDatabaseRepository.setNostrKeyIsExternal(false);
      await localDatabaseRepository.deleteNostrKeyExternalType();
      await localDatabaseRepository.deletePomegranateSetup();

      saveAndUpdate();

      // Best-effort cleanup: each step runs even if an earlier one fails, so
      // a relay or network error can't leave the previous account's data.
      await _bestEffort(nostrRepository.clearData);
      await _bestEffort(HttpFunctionsRepository.yakiProResetDio);
      await _bestEffort(_resetUserData);
      if (loggedOutPubkey != null) {
        await _bestEffort(
          () => nostrRepository.removeRemoteSigner(loggedOutPubkey),
        );
      }
    } finally {
      c.call();
    }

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

  Future<void> _bestEffort(Future<void> Function() step) async {
    try {
      await step();
    } catch (e) {
      lg.i(e);
    }
  }

  Future<void> onAllLogout() async {
    BotToastUtils.showWarning(t.disconnecting.capitalizeFirst());
    final c = BotToastUtils.showLoading();

    final loggedOutPubkey = _currentPubkey;

    _key = null;
    _isExternalSigner = false;
    _externalKeyType = null;
    _pomegranateSetup = null;

    await localDatabaseRepository.deleteNostrKey();
    await localDatabaseRepository.setNostrKeyIsExternal(false);
    await localDatabaseRepository.deleteNostrKeyExternalType();
    await localDatabaseRepository.deletePomegranateSetup();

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
  }) async {
    // Switching accounts must tear down the previous one as thoroughly as a
    // logout does: relays, caches, drafts and the backend session.
    final previousPubkey = _currentPubkey;

    await nostrRepository.clearData();
    await HttpFunctionsRepository.yakiProResetDio();
    await _resetUserData();

    if (previousPubkey != null && previousPubkey != _publicKeyFromKey(key)) {
      await _bestEffort(
        () => nostrRepository.removeRemoteSigner(previousPubkey),
      );
    }

    _key = key;
    _isExternalSigner = isExternalSigner;
    _externalKeyType = isExternalSigner ? externalKeyType : null;
    _pomegranateSetup = externalKeyType == ExternalKeyType.Google
        ? pomegranateSetup
        : null;

    await _persistKey();

    saveAndUpdate(updateUI: fetchData);

    final publicKey = _publicKeyFromKey(key);

    currentSigner = isExternalSigner
        ? (externalKeyType == ExternalKeyType.Bunker ||
                  externalKeyType == ExternalKeyType.Google)
              ? remoteSigner
              : AmberEventSigner(publicKey)
        : Bip340EventSigner(key, publicKey);

    if (currentSigner is RemoteEventSigner) {
      nostrRepository.addRemoteSigner(currentSigner! as RemoteEventSigner);
    }

    nc.setSigner(currentSigner);
    nostrRepository.setCurrentSignerState(currentSigner);

    if (currentSigner != null) {
      await mediaServersCubit.loadMediaManager();
    }

    if (fetchData) {}
  }

  Future<void> _persistKey() async {
    if (_key != null) {
      await localDatabaseRepository.setNostrKey(_key!);
    }
    await localDatabaseRepository.setNostrKeyIsExternal(_isExternalSigner);
    if (_isExternalSigner && _externalKeyType != null) {
      await localDatabaseRepository.setNostrKeyExternalType(
        _externalKeyType!.name,
      );
    } else {
      await localDatabaseRepository.deleteNostrKeyExternalType();
    }
    if (_pomegranateSetup != null) {
      await localDatabaseRepository.setPomegranateSetup(
        jsonEncode(_pomegranateSetup!.toJson()),
      );
    } else {
      await localDatabaseRepository.deletePomegranateSetup();
    }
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
