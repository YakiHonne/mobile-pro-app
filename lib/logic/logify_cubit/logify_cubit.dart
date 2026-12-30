// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:io';

import 'package:amberflutter/amberflutter.dart' as amb;
import 'package:bip340/bip340.dart';

import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/event_signer/remote_event_signer.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:nostr_core_enhanced/pomegranate/pomegranate.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:yaki_pro/views/widgets/response_snackbar.dart';

import '../../common/media_handler/media_handler.dart';
import '../../initializers.dart';
import '../../desktop/remote_signer_attempt.dart';

import '../../repositories/nostr_functions_repository.dart';
import '../../routes/navigator.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import '../settings_cubit/identity_storage_failure.dart';

part 'logify_state.dart';

class LogifyCubit extends Cubit<LogifyState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  LogifyCubit() : super(_newAccount());

  static LogifyState _newAccount() => LogifyState(
    about: '',
    interests: const [],
    name: '',
    private: Keychain.generate().private,
    pubkeys: const {},
    refresh: false,
    isSettingAccount: false,
    includeWallet: true,
    wallet: '',
    lightningAddress: '',
  );

  String? _installedKey;

  /// This cubit lives as long as the app. After a logout, a second sign-up with
  /// the same key would overwrite the profile of the first account.
  void prepareSignup() {
    if (_installedKey == state.private && settingsCubit.key != state.private) {
      emit(_newAccount());
    }
  }

  RemoteEventSigner? remoteSigner;
  RemoteEventSigner? tempNC;
  RemoteEventSigner? tempB;
  String? remoteSignerSubscriptionId;
  bool isFetchingPubkey = false;
  bool isLoggingIn = false;
  int _remoteAttempt = 0;

  final dTags = [
    'streamersFollowPackh8Kz3P2q',
    'szxs0ra5tqzu',
    '6715ef40-2d95-4f86-8277-bd4efb0fa56b',
    'tp9hnqpnccco',
    'b2c75381-0335-48bd-a579-553df86903af',
    'b56c8b24-e33b-4c32-8ca0-63a1bb7577b4',
    '7g0zvf7gv59j',
    'ardt92mr1e2i',
    'm36yukpd5kts',
    'y156932o9xfh',
    'cioc58duuftq',
    'cld28teq2js4',
    'xv7j4mgavera',
    'h308e7fzkjff',
  ];

  /// Whether the account actually ended up logged in — callers announce
  /// success from this, not from the call returning.
  Future<bool> login({
    required String key,
    required bool newKey,
    required Function() onSuccess,
    required bool isExternalSigner,
    required BuildContext context,
    ExternalKeyType externalKeyType = ExternalKeyType.Bunker,
    PomSetup? pomegranateSetup,
    bool Function()? isCurrentAttempt,
    RemoteEventSigner? attemptSigner,
  }) async {
    try {
      String hex = '';

      if (!isExternalSigner) {
        if (key.startsWith('nsec')) {
          try {
            hex = Nip19.decodePrivkey(key.trim());
          } catch (_) {}

          if (hex.isEmpty) {
            BotToastUtils.showError(t.invalidPrivateKey.capitalizeFirst());
            return false;
          }
        } else if (key.length == 64) {
          hex = key;
        } else {
          BotToastUtils.showError(t.invalidHexKey.capitalizeFirst());
          return false;
        }
      } else {
        hex = key;
      }

      final pubkey = isExternalSigner ? hex : getPublicKey(hex);
      lg.i(pubkey);
      final metadata = await metadataCubit.getFutureMetadata(
        pubkey,
        forceTimeout: true,
      );

      if (isDesktopPlatform && isCurrentAttempt?.call() == false) return false;
      if ((metadata?.isDeleted ?? false) && gc.mounted) {
        showCupertinoAccountDeletedDialogue(
          context: context,
          onClicked: () {
            YNavigator.pop(context);
          },
        );

        return false;
      }

      // fetchData/quiet keep SettingsState unemitted: the key is persisted but
      // _RootPage doesn't swap yet. Backend login runs first, then a single
      // saveAndUpdate() flips the UI once, straight to its final screen.
      await settingsCubit.addAndChangeKey(
        hex,
        isExternalSigner,
        externalKeyType: externalKeyType,
        remoteSigner: attemptSigner ?? remoteSigner,
        pomegranateSetup: pomegranateSetup,
        isCurrentAttempt: isCurrentAttempt,
      );

      if (isDesktopPlatform &&
          attemptSigner != null &&
          !identical(currentSigner, attemptSigner)) {
        return false;
      }
      await initRelayManager(pubkey, newKey, quiet: true);

      // Returns a Future for the callers that log in to the backend here.
      if (isDesktopPlatform &&
          attemptSigner != null &&
          !identical(currentSigner, attemptSigner)) {
        return false;
      }
      await onSuccess.call();
      await settingsCubit.saveAndUpdate();
      // The login card says why our server did not sign the account in.
      return yakiProAuthCubit.state.failure == null;
    } catch (e, stack) {
      lg.i(stack);
      if (isCurrentAttempt?.call() != false) {
        BotToastUtils.showError(
          e is IdentityStorageFailure
              ? identityMutationGuidance(
                  LocaleSettings.currentLocale.languageCode,
                )
              : t.somethingWentWrong.capitalizeFirst(),
        );
      }
      return false;
    }
  }

  void setIncludeWallet(bool? status) {
    emit(state.copyWith(includeWallet: status));
  }

  // `quiet` skips the fullscreen toast overlay — signup shows its own inline
  // spinner and shouldn't be covered by it.
  Future<void> initRelayManager(
    String publicKey,
    bool newKey, {
    bool quiet = false,
  }) async {
    if (!quiet) {
      BotToastUtils.showWarning(t.relayingStuff.capitalizeFirst());
    }
    nostrRepository.setCurrentUserDraft();

    final c = quiet ? () {} : BotToastUtils.showLoading();

    currentUserRelayList = UserRelayList(
      pubkey: currentSigner?.getPublicKey() ?? '',
      relays: {
        for (final url in DEFAULT_BOOTSTRAP_RELAYS)
          url: ReadWriteMarker.readWrite,
      },
      createdAt: Helpers.now,
      refreshedTimestamp: Helpers.now,
    );

    unawaited(AppInitializer.initRelays(newKey: newKey));

    settingsCubit.saveAndUpdate(updateUI: !quiet);

    c.call();
  }

  Future<void> loginWithAmber({
    required BuildContext context,
    required Function() onSuccess,
  }) async {
    final amber = amb.Amberflutter();

    final bool isInstalled = await amber.isAppInstalled();

    if (!isInstalled) {
      BotToastUtils.showError(t.amberNotInstalled.capitalizeFirst());
      return;
    }

    try {
      Map? val;

      try {
        val = await amber.getPublicKey(
          permissions: [
            const amb.Permission(type: 'sign_event'),
            const amb.Permission(type: 'nip04_encrypt'),
            const amb.Permission(type: 'nip04_decrypt'),
            const amb.Permission(type: 'nip44_encrypt'),
            const amb.Permission(type: 'nip44_decrypt'),
          ],
        );
      } catch (e) {
        lg.i(e);
      }

      if (val == null) {
        BotToastUtils.showError(t.errorAmber.capitalizeFirst());

        return;
      }

      final pubkeyRaw = val['signature'];

      if (pubkeyRaw != null && (pubkeyRaw as String).isNotEmpty) {
        final pubkey = pubkeyRaw.startsWith('npub1')
            ? Nip19.decodePubkey(pubkeyRaw)
            : pubkeyRaw;

        if (settingsCubit.key == pubkey) {
          BotToastUtils.showWarning(t.alreadyLoggedIn.capitalizeFirst());

          onSuccess.call();
          return;
        }

        final loggedIn = await login(
          key: pubkey,
          newKey: true,
          context: context,
          onSuccess: onSuccess,
          isExternalSigner: true,
          externalKeyType: ExternalKeyType.Amber,
        );

        if (loggedIn) {
          BotToastUtils.showSuccess(t.loggedIn.capitalizeFirst());
        }
      } else {
        BotToastUtils.showError(t.attemptConnectAmber.capitalizeFirst());
      }
    } catch (e) {
      lg.i(e);
    }
  }

  // REMOTE SIGNER
  Future<String> initRemoteSignerFromNostrConnect({
    required Function() onSuccess,
    required BuildContext context,
  }) async {
    final completer = Completer<String>();

    getNostrConnectSigner(
      onSuccess: onSuccess,
      context: context,
      onConnectionUrlReady: (url) {
        if (!completer.isCompleted) completer.complete(url);
      },
    ).then(
      (_) {
        if (!completer.isCompleted) {
          completer.completeError(
            StateError('Nostr Connect ended without a connection URL'),
          );
        }
      },
      onError: (Object e, StackTrace stack) {
        lg.i(e);
        if (!completer.isCompleted) completer.completeError(e, stack);
      },
    );

    return completer.future;
  }

  Future<void> getNostrConnectSigner({
    required Function() onSuccess,
    required BuildContext context,
    required Function(String) onConnectionUrlReady,
  }) async {
    final attempt = ++_remoteAttempt;
    final repository = nostrRepository;
    final guard = RemoteSignerAttempt<EventSigner>(
      currentSigner: () => currentSigner,
      revision: () => repository.signerRevision,
      isActive: () =>
          !isClosed &&
          attempt == _remoteAttempt &&
          identical(repository, nostrRepository),
    );
    bool current() => !isDesktopPlatform || guard.isCurrent;
    final signer = await RemoteEventSigner.fromURI(
      onConnectionUrlReady: (url) {
        if (current()) onConnectionUrlReady(url);
      },
      onAuth: (url, p1) {
        if (current()) launchRemoteSignerAuth(url: url);
      },
      nc: nc,
    );

    if (signer != null) {
      if (!current()) {
        await signer.close();
        return;
      }
      await signer.getPublicKeyAsync();
      if (!current()) {
        await signer.close();
        return;
      }
      await loadRemotePubkeyAndLogin(
        isCurrentAttempt: current,
        remoteSigner: signer,
        onSuccess: onSuccess,
        context: context,
      );
      guard.adopt(signer);
    }
  }

  Future<void> initRemoteSignerFromBunkerUrl({
    required String bunkerUrl,
    required Function() onSuccess,
    required BuildContext context,
    ExternalKeyType externalKeyType = ExternalKeyType.Bunker,
    PomSetup? pomegranateSetup,
  }) async {
    final bunkerPointer = RemoteEventSigner.parseBunkerInput(bunkerUrl);

    if (bunkerPointer == null) {
      BotToastUtils.showError('Invalid bunker URL');
      return;
    }

    final keys = Keychain.generate();

    final attempt = ++_remoteAttempt;
    final repository = nostrRepository;
    final guard = RemoteSignerAttempt<EventSigner>(
      currentSigner: () => currentSigner,
      revision: () => repository.signerRevision,
      isActive: () =>
          !isClosed &&
          attempt == _remoteAttempt &&
          identical(repository, nostrRepository),
    );
    bool current() => !isDesktopPlatform || guard.isCurrent;
    final signer = await RemoteEventSigner.fromBunker(
      keys.private,
      bunkerPointer,
      onAuth: (url, p1) {
        if (current()) launchRemoteSignerAuth(url: url);
      },
      nc: nc,
    );

    if (signer != null) {
      if (!current()) {
        await signer.close();
        return;
      }
      await signer.getPublicKeyAsync();
      if (!current()) {
        await signer.close();
        return;
      }
      await loadRemotePubkeyAndLogin(
        isCurrentAttempt: current,
        remoteSigner: signer,
        onSuccess: onSuccess,
        context: context,
        externalKeyType: externalKeyType,
        pomegranateSetup: pomegranateSetup,
      );
      guard.adopt(signer);
    }
  }

  Future<void> loadRemotePubkeyAndLogin({
    required RemoteEventSigner remoteSigner,
    required BuildContext context,
    required Function() onSuccess,
    ExternalKeyType externalKeyType = ExternalKeyType.Bunker,
    PomSetup? pomegranateSetup,
    bool Function()? isCurrentAttempt,
  }) async {
    final pubkey = remoteSigner.publicKey;
    await remoteSigner.close();
    if (isDesktopPlatform && isCurrentAttempt?.call() == false) return;

    if (pubkey.isNotEmpty) {
      this.remoteSigner = remoteSigner;

      if (settingsCubit.key == pubkey) {
        BotToastUtils.showWarning(t.alreadyLoggedIn.capitalizeFirst());

        onSuccess.call();
        return;
      }

      final loggedIn = await login(
        key: pubkey,
        newKey: true,
        context: context,
        onSuccess: onSuccess,
        isExternalSigner: true,
        externalKeyType: externalKeyType,
        pomegranateSetup: pomegranateSetup,
        isCurrentAttempt: isCurrentAttempt,
        attemptSigner: remoteSigner,
      );

      if (loggedIn) {
        BotToastUtils.showSuccess(t.loggedIn.capitalizeFirst());
      }
    }
  }

  Future<void> loginWithGoogle({
    required BuildContext context,
    required Function() onSuccess,
    required String bunkerUrl,
    required String pubkey,
    PomSetup? pomegranateSetup,
  }) async {
    try {
      await initRemoteSignerFromBunkerUrl(
        bunkerUrl: bunkerUrl,
        context: context,
        onSuccess: onSuccess,
        externalKeyType: ExternalKeyType.Google,
        pomegranateSetup: pomegranateSetup,
      );
    } catch (e) {
      lg.i(e);
      BotToastUtils.showError(t.somethingWentWrong.capitalizeFirst());
    }
  }

  Future<void> selectPicture() async {
    final media = await MediaHandler.selectMedia(MediaType.image);

    if (media != null) {
      // `picture` is not in LogifyState.props, hence the refresh toggle.
      emit(state.copyWith(picture: media, refresh: !state.refresh));
    }
  }

  void setName(String name) => emit(state.copyWith(name: name));

  /// Creates a brand new account from a locally generated key: publishes
  /// metadata, a contact list and a relay list, then authenticates with the
  /// backend — all under one `isSettingAccount` spinner, so the signup card
  /// stays put until _RootPage can swap straight to HomeScreen.
  // ponytail: name + picture only — no wallet/interests/follow-packs steps.
  Future<void> setupAccount() async {
    if (state.isSettingAccount) return;
    emit(state.copyWith(isSettingAccount: true));
    _installedKey = state.private;

    try {
      await settingsCubit.addAndChangeKey(state.private, false);

      // Sets currentUserRelayList and connects, same as the login path.
      await initRelayManager(getPublicKey(state.private), true, quiet: true);

      // Uploading needs a signer for the auth event, so it happens after the
      // key is installed.
      String picture = '';
      if (state.picture != null) {
        picture =
            (await mediaServersCubit.uploadMedia(
              file: state.picture!,
            ))['url'] ??
            '';

        // A failed avatar is not worth aborting the account over.
        if (picture.isEmpty) {
          BotToastUtils.showError(t.errorUploadingImage.capitalizeFirst());
        }
      }

      final metadataEvent = (await Event.genEvent(
        kind: EventKind.METADATA,
        signer: currentSigner,
        tags: [],
        content: Metadata.empty()
            .copyWith(
              name: state.name,
              displayName: state.name,
              picture: picture,
            )
            .toJson(),
      ))!;

      final contactListEvent = (await Event.genEvent(
        kind: EventKind.CONTACT_LIST,
        signer: currentSigner,
        tags: [
          ['p', yakihonneHex],
        ],
        content: '',
      ))!;

      final relaySetEvent = (await Event.genEvent(
        kind: EventKind.RELAY_LIST_METADATA,
        signer: currentSigner,
        tags: [
          for (final r in DEFAULT_BOOTSTRAP_RELAYS) ['r', r],
        ],
        content: '',
      ))!;

      final sent = await Future.wait([
        for (final event in [metadataEvent, contactListEvent, relaySetEvent])
          NostrFunctionsRepository.sendEvent(
            event: event,
            setProgress: false,
            relays: DEFAULT_BOOTSTRAP_RELAYS,
          ),
      ]);
      lg.i('signup events sent: $sent');

      metadataCubit.saveMetadata(Metadata.fromEvent(metadataEvent)!);
      contactListCubit.saveContactList(ContactList.fromEvent(contactListEvent));
      await nc.db.saveUserRelayList(
        UserRelayList.fromNip65(Nip65.fromEvent(relaySetEvent)),
      );

      // Nothing above emitted a SettingsState, so _RootPage is still showing
      // the signup card with its spinner. Backend login lands first, then one
      // settings emit flips straight to HomeScreen — no intermediate splash.
      await yakiProAuthCubit.loginToBackend();
      await settingsCubit.saveAndUpdate();

      emit(state.copyWith(isSettingAccount: false));
    } catch (e, stack) {
      lg.i(stack);
      BotToastUtils.showError(t.somethingWentWrong.capitalizeFirst());
      // The key may already be persisted at this point; emit so the UI matches
      // what's on disk instead of silently diverging from it.
      await settingsCubit.saveAndUpdate();
      emit(state.copyWith(isSettingAccount: false));
    }
  }

  void offloadRemoteSigner() {
    remoteSigner = null;
    tempNC = null;
    tempB = null;

    isFetchingPubkey = false;
    isLoggingIn = false;
  }
}
