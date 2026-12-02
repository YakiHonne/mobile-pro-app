// ignore_for_file: public_member_api_docs, sort_constructors_first, prefer_foreach
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:nostr_core_enhanced/core/nostr_core_repository.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/models/user_drafts.dart';
import 'package:nostr_core_enhanced/nostr/event_signer/remote_event_signer.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../common/functions/diverse_functions.dart';
import '../common/notifications/notification_helper.dart';
import '../models/media_manager_data.dart';
import '../models/smart_widgets_components.dart';
import '../models/video_model.dart';
import '../routes/navigator.dart';
import '../utils/utils.dart';
import '../views/widgets/response_snackbar.dart';

class NostrDataRepository {
  // Data collections
  Map<String, VideoModel> videos = {};
  Map<String, String> nip04Dms = {};
  Map<String, Set<String>> mutuals = {};
  Map<String, MediaManagerItem> mediaManagerItems = {};
  Map<String, UrlType> registeredUrlType = {};
  Map<String, RemoteEventSigner> remoteSigners = {};
  Map<String, dynamic> previewCache = {};
  Map<String, dynamic> videoThumbnails = {};

  // Sets
  Set<String> unsentEvents = {};
  Set<String> usersMessageNotifications = {};

  // Configuration flags
  bool isCrashlyticsEnabled = true;
  bool isUsingNip44 = true;
  bool showCacheExceedsSize = true;
  bool enableOneTapZap = false;
  bool enableOneTapReaction = false;
  bool wotDataLoaded = false;
  bool isUsingExternalSigner = false;
  bool remoteSignerWebViewOpened = false;

  // Current state
  Metadata currentMetadata = Metadata.empty();
  UserDrafts? userDrafts;
  Timer? draftTimer;

  // Wallet and pricing configuration
  String yakihonneWallet = 'yakihonne_funds@getalby.com';
  num initNotePrice = 21;
  num initRatingPrice = 10;
  num sealedNotePrice = 100;
  num sealedRatingPrice = 90;
  num flashNewsPrice = 800;
  num importantTagPrice = 210;

  // Stream controllers
  final currentSignerController = StreamController<EventSigner?>.broadcast();

  final userDraftChangesController = StreamController<bool?>.broadcast();
  final interestsController = StreamController<List<String>>.broadcast();
  final refreshSelfArticlesController = StreamController<bool>.broadcast();
  final homeViewController = StreamController<bool>.broadcast();
  final userTopicsController = StreamController<List<String>>.broadcast();
  final contactListController = StreamController<List<String>>.broadcast();
  final loadingBookmarksController =
      StreamController<Map<String, Set<String>>>.broadcast();
  final pinnedNotesController = StreamController<Set<String>>.broadcast();
  final deletedNotesController = StreamController<Set<String>>.broadcast();

  // Getters
  // ponytail: navigator context works for dialogs/sheets too; gc (set in
  // main.dart's builder) sits above the Navigator so it can't push routes.
  BuildContext currentContext() => ctx;

  BuildContext get ctx => YNavigator.navigatorKey.currentContext ?? gc;

  // Streams
  Stream<EventSigner?> get currentSignerStream =>
      currentSignerController.stream;
  Stream<bool?> get userDraftChangesStream => userDraftChangesController.stream;
  Stream<List<String>> get interestsStream => interestsController.stream;
  Stream<bool> get refreshSelfArticlesStream =>
      refreshSelfArticlesController.stream;
  Stream<bool> get homeViewStream => homeViewController.stream;
  Stream<List<String>> get userTopicsStream => userTopicsController.stream;
  Stream<List<String>> get contactListStream => contactListController.stream;
  Stream<Map<String, Set<String>>> get loadingBookmarksStream =>
      loadingBookmarksController.stream;
  Stream<Set<String>> get pinnedNotesStream => pinnedNotesController.stream;
  Stream<Set<String>> get deletedNotesStream => deletedNotesController.stream;

  // =============================================================================
  // CURRENT SIGNER AND METADATA
  // =============================================================================

  void setCurrentSignerState(EventSigner? signer) {
    currentSignerController.add(signer);
  }

  Future<void> loadCurrentSignerMetadata({
    bool checkAccountStatus = false,
  }) async {
    if (currentSigner == null) {
      currentMetadata = Metadata.empty();
    } else {
      currentMetadata =
          await metadataCubit.getFutureMetadata(
            currentSigner!.getPublicKey(),
          ) ??
          Metadata.empty().copyWith(pubkey: currentSigner!.getPublicKey());

      if (checkAccountStatus) {
        if (currentMetadata.isDeleted && settingsCubit.key != null) {
          if (gc.mounted) {
            showCupertinoAccountDeletedDialogue(
              context: ctx,
              onClicked: () {
                settingsCubit.onLogoutTap(
                  onPop: () {
                    YNavigator.pop(gc);
                  },
                );
              },
            );
          }
        }
      }

      if (currentMetadata.nip05.isNotEmpty) {
        metadataCubit.isNip05Valid(currentMetadata);
      }
    }

    currentSignerController.add(currentSigner);
  }

  Future<void> loadRemoteSigners() async {
    final List<String> decoded;
    try {
      final signers = await localDatabaseRepository.getRemoteSigners();
      if (signers == null) return;
      decoded = List<String>.from(jsonDecode(signers));
    } catch (e) {
      lg.i(e);
      return;
    }

    final loaded = <String, RemoteEventSigner>{};
    for (final entry in decoded) {
      try {
        final signer = RemoteEventSigner.fromJson(
          jsonString: entry,
          nc: nc,
          onAuth: (url, isAuthOpen) {
            launchRemoteSignerAuth(
              url: url,
              onDismissed: () {
                isAuthOpen = false;
              },
            );
          },
        );
        loaded[signer.publicKey] = signer;
      } catch (e) {
        lg.i(e);
      }
    }
    remoteSigners = loaded;
  }

  Future<void> addRemoteSigner(RemoteEventSigner signer) async {
    remoteSigners[signer.publicKey] = signer;
    await _persistRemoteSigners();
  }

  /// Drops the signer's bunker credentials from memory and secure storage so a
  /// logged-out account's secret doesn't outlive its session.
  Future<void> removeRemoteSigner(String pubkey) async {
    if (remoteSigners.remove(pubkey) == null) return;
    await _persistRemoteSigners();
  }

  Future<void> _persistRemoteSigners() => localDatabaseRepository
      .setRemoteSigners(
        jsonEncode(remoteSigners.values.map((e) => e.toJson()).toList()),
      );

  CommonFeedTypes getCommonFeedType(String type) {
    return CommonFeedTypes.values.firstWhere(
      (element) => element.name == type,
      orElse: () => CommonFeedTypes.highlights,
    );
  }

  // =============================================================================
  // MEDIA MANAGER
  // =============================================================================

  void loadMediaManager() {
    try {
      final list = localDatabaseRepository.getMediaManager();
      mediaManagerItems = {for (final item in list) item.pubkey: item};
    } catch (e) {
      lg.i(e);
    }
  }

  MediaManagerItem getMediaManagerItem(String pubkey) {
    return mediaManagerItems[pubkey] ??
        MediaManagerItem(
          pubkey: pubkey,
          activeRegularServer: MediaServer.nostrBuild.displayName,
          isBlossomEnabled: false,
          isMirroringEnabled: false,
        );
  }

  void setMediaManager({
    required String pubkey,
    required String activeRegularServer,
    required bool isBlossomActive,
    required bool enableMirroring,
  }) {
    mediaManagerItems[pubkey] = MediaManagerItem(
      pubkey: pubkey,
      activeRegularServer: activeRegularServer,
      isBlossomEnabled: isBlossomActive,
      isMirroringEnabled: enableMirroring,
    );

    localDatabaseRepository.setMediaManager(mediaManagerItems.values.toList());
  }

  //
  // =============================================================================
  // USER DRAFTS MANAGEMENT
  // =============================================================================

  Future<void> setCurrentUserDraft() async {
    if (canSign()) {
      final pubkey = currentSigner!.getPublicKey();
      final ud = await nc.db.loadUserDrafts(pubkey);

      if (ud != null) {
        userDrafts = ud;
      } else {
        userDrafts = UserDrafts(
          pubkey: pubkey,
          articleDraft: '',
          noteDraft: '',
          replies: {},
          smartWidgetsDraft: {},
        );

        nc.db.saveUserDrafts(userDrafts!);
      }
    } else {
      userDrafts = null;
    }
  }

  void saveUserDraft() {
    if (draftTimer != null) {
      draftTimer!.cancel();
    }

    draftTimer = Timer(const Duration(milliseconds: 500), () async {
      nc.db.saveUserDrafts(userDrafts!);
    });
  }

  // Smart widget draft methods
  void saveSmartWidgetDraft({required SWAutoSaveModel swsm}) {
    userDrafts!.smartWidgetsDraft[swsm.id] = swsm.toJson();
    userDraftChangesController.sink.add(true);
    saveUserDraft();
  }

  void deleteSmartWidgetDraft({required String id}) {
    userDrafts!.smartWidgetsDraft.remove(id);
    saveUserDraft();
  }

  // Article draft methods
  void saveArticleDraft({required String article}) {
    userDrafts!.articleDraft = article;
    userDraftChangesController.sink.add(true);
    saveUserDraft();
  }

  void deleteArticleDraft() {
    userDrafts!.articleDraft = '';
    saveUserDraft();
  }

  // Note draft methods
  void saveNote({required String note}) {
    userDrafts!.noteDraft = note;
    userDraftChangesController.sink.add(true);
    saveUserDraft();
  }

  void deleteNoteDraft() {
    userDrafts!.noteDraft = '';
    saveUserDraft();
  }

  // Reply draft methods
  void saveNoteReply({required String note, required String replyId}) {
    userDrafts!.replies[replyId] = note;
    userDraftChangesController.sink.add(true);
    saveUserDraft();
  }

  void deleteNoteReplyDraft({required String id}) {
    userDrafts!.replies.remove(id);
    saveUserDraft();
  }

  // =============================================================================
  // VIDEOS
  // =============================================================================

  List<VideoModel> getVideoSuggestions(String? currentIdentifier) {
    if (videos.isEmpty) {
      return [];
    }
    final filtered = videos.values
        .where((element) => element.id != currentIdentifier)
        .toList();

    return getRandomVideos(list: filtered);
  }

  List<VideoModel> getRandomVideos({required List<VideoModel> list}) {
    List<VideoModel> randomList = [];

    if (list.length >= 3) {
      list.shuffle();
      randomList = list.sublist(0, 3);
    }

    return randomList;
  }

  // =============================================================================
  // BOOKMARKS
  // =============================================================================

  // =============================================================================
  // GLOBAL WALLETS
  // =============================================================================

  Future<void> loadGlobalWallets() async {
    localDatabaseRepository.getWallets();
  }

  // =============================================================================
  // RELAYS AND NETWORK
  // =============================================================================

  // Future<List<String>> fetchRelays({int? nip}) async {
  //   try {
  //     final response = await HttpFunctionsRepository.get(
  //       '$cacheUrl${nip == null ? 'relays' : 'relays/nips/$nip'}',
  //     );

  //     if (response != null) {
  //       return List.from(response['data'] ?? []);
  //     } else {
  //       return [];
  //     }
  //   } catch (e) {
  //     Logger().i(e);
  //     return [];
  //   }
  // }

  // Future<List<Event>> fetchRelaysMetadata(List<String> relays) async {
  //   try {
  //     final response = await HttpFunctionsRepository.post(
  //       '${cacheUrl}relays/metadata',
  //       {'urls': relays},
  //     );

  //     if (response != null && response['relays'] != null) {
  //       return List.from(
  //         (response['relays'] as List).map((e) => Event.fromJson(e)),
  //       );
  //     } else {
  //       return [];
  //     }
  //   } catch (e) {
  //     Logger().i(e);
  //     return [];
  //   }
  // }

  // =============================================================================
  // CLEANUP AND LOGOUT
  // =============================================================================

  Future<void> clearData() async {
    if (currentSigner is RemoteEventSigner) {
      NotificationHelper.sharedInstance.logout();
    } else {
      await NotificationHelper.sharedInstance.logout();
    }

    localDatabaseRepository.removeTopicsStatus();
    localDatabaseRepository.clearPendingFlashNews();
    isUsingExternalSigner = false;
    userTopicsController.add([]);
    contactListCubit.clear();
    currentMetadata = Metadata.empty();
    relayInfoCubit.reset();
    relayInfoCubit.clear();

    currentUserRelayList = UserRelayList(
      pubkey: currentSigner?.getPublicKey() ?? '',
      relays: {
        for (final String url in DEFAULT_BOOTSTRAP_RELAYS)
          url: ReadWriteMarker.readWrite,
      },
      createdAt: Helpers.now,
      refreshedTimestamp: Helpers.now,
    );

    await nc.closeConnect(nc.relays());
    // Closing the sockets orphans the old account's pending requests; their
    // callbacks capture cubits that are being reset right now.
    nc.requestsMap.clear();
    nc.sendsMap.clear();

    await nc.connectRelays(currentUserRelayList.urls.toList());
  }
}
