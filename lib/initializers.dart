import 'dart:async';
import 'dart:io';

import 'package:amberflutter/amberflutter.dart';
import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/contact_list_cubit/contact_list_cubit.dart';
import 'package:yaki_pro/logic/unsent_events_cubit/unsent_events_cubit.dart';
import 'package:yaki_pro/logic/video_controller_manager_cubit/video_controller_manager_cubit.dart';

import 'common/functions/signer_selection.dart';
import 'common/notifications/local_notification_manager.dart';
import 'common/tracker/umami_tracker.dart';
import 'desktop/desktop_profile_lease.dart';
import 'logic/analytics_cubit/analytics_cubit.dart';
import 'logic/bot_utils_loading_progress_cubit/bot_utils_loading_progress_cubit.dart';
import 'logic/checkout_cubit/store_purchases.dart';
import 'logic/media_servers_cubit/media_servers_cubit.dart';
import 'logic/metadata_cubit/metadata_cubit.dart';
import 'logic/relay_info_cubit/relay_info_cubit.dart';
import 'logic/relays_progress_cubit/relays_progress_cubit.dart';
import 'logic/routing_cubit/routing_cubit.dart';
import 'logic/settings_cubit/settings_cubit.dart';
import 'logic/settings_cubit/external_signer_selection.dart';
import 'logic/settings_cubit/identity_storage_failure.dart';
import 'logic/single_event_cubit/single_event_cubit.dart';
import 'logic/theme_cubit/theme_cubit.dart';
import 'logic/subscription_cubit/subscription_cubit.dart';
import 'logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'repositories/connectivity_repository.dart';
import 'repositories/localdatabase_repository.dart';
import 'repositories/nostr_data_repository.dart';
import 'utils/utils.dart';
import 'utils/desktop_platform.dart';

class AppInitializer {
  AppInitializer._();

  static DesktopProfileLease? _profileLease;

  static Future<void> initApp() async {
    SentryWidgetsFlutterBinding.ensureInitialized();

    // Initialize core dependencies
    await _initializeCoreDependencies();

    if (isDesktopPlatform) {
      try {
        if (_profileLease != null) throw StateError('Profile already open');
        final directory = await getApplicationSupportDirectory();
        await directory.create(recursive: true);
        _profileLease = await DesktopProfileLease.acquire(directory);
      } catch (_) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.profileInUse,
        );
      }
    }

    // Initialize Firebase and database
    _initializeLocalDatabase();
    // Initialize Nostr core

    await _initializeNostrCore();

    await finishInit();
  }

  /// Everything from the first read of account storage on. Runs again when the
  /// user retries after a storage failure.
  static Future<void> finishInit() async {
    // Setup cubits and global state

    await _setupCubitsAndGlobals();

    // Initialize notifications (critical: must be right after cubits)
    _initializeNotifications();

    // Configure system UI
    _configureSystemUI();

    // Start background services
    _startBackgroundServices();
  }

  /// Initialize core dependencies in parallel
  static Future<void> _initializeCoreDependencies() async {
    final results = await Future.wait<dynamic>([
      SharedPreferences.getInstance(),
      dotenv.load(),
    ]);

    prefs = results[0];
  }

  /// Initialize Firebase services
  static void _initializeLocalDatabase() {
    localDatabaseRepository = LocalDatabaseRepository();
  }

  /// Initialize Nostr core
  static Future<void> _initializeNostrCore() async {
    nc = NostrCore(loadRemoteCache: false);
    await Future.wait([
      _initRemoteCache().timeout(const Duration(seconds: 2), onTimeout: () {}),
      nc.db.init(),
    ]);
  }

  /// Nothing needs the cache connected before runApp: a slow or offline cache
  /// finishes connecting in the background.
  static Future<void> _initRemoteCache() async {
    try {
      await nc.initRemoteCache();
      nc.remoteCacheService.connectCache();
    } catch (e) {
      if (kDebugMode) {
        print('Remote cache init failed: $e');
      }
    }
  }

  /// Setup all cubits and global state
  static Future<void> _setupCubitsAndGlobals() async {
    // Initialize basic services

    _initializeBasicServices();

    // Initialize core settings

    await _initializeSettings();

    // Initialize repositories

    await _initializeRepositories();

    // Initialize all cubits

    _initializeCubits();
    storePurchases.start();

    // Setup authentication and signing
    await _setupAuthAndSigning();

    // Initialize relay system
    await _initializeRelaySystem();

    // Restore YakiPro backend session if a signer exists
    if (currentSigner != null) {
      // Usage feeds the AI feature gates app-wide, not just the subscription
      // screen, so it has to be loaded before those surfaces first paint.
      unawaited(
        yakiProAuthCubit.checkSession().then((_) {
          if (yakiProAuthCubit.state.isLoggedIn) {
            unawaited(subscriptionCubit.loadViewData());
          }
        }),
      );
    } else {
      // No signer to restore: nothing would ever clear the `unknown` status,
      // and _RootPage holds on the splash screen until it does.
      yakiProAuthCubit.resolveUnknownStatus();
    }

    _initFeedCubits();
  }

  /// Initialize basic services
  static Future<void> _initializeBasicServices() async {
    botToastBuilder = BotToastInit();
    _initializeActionsSigner();

    // Initialize analytics (non-critical)
    try {
      umamiAnalytics = UmamiAnalytics();
      unawaited(umamiAnalytics.init());
    } catch (e) {
      if (kDebugMode) {
        print('Analytics initialization failed: $e');
      }
    }
  }

  /// Initialize settings cubit first (other cubits depend on it)
  static Future<void> _initializeSettings() async {
    settingsCubit = SettingsCubit();
    try {
      await settingsCubit.init();
    } on IdentityStorageFailure {
      rethrow;
    } catch (_) {
      throw const IdentityStorageFailure(
        IdentityStorageFailureReason.unavailable,
      );
    }
  }

  /// Initialize repositories
  static Future<void> _initializeRepositories() async {
    nostrRepository = NostrDataRepository();

    try {
      await nostrRepository.loadRemoteSigners();
    } catch (e) {
      final needsRemoteSigner =
          settingsCubit.isExternalSignerKey &&
          !settingsCubit.isExternalSignerAmber;
      if (isDesktopPlatform || needsRemoteSigner) {
        throw const IdentityStorageFailure(
          IdentityStorageFailureReason.unavailable,
        );
      }
      lg.i(e);
    }

    // After the step that can fail, so a retry does not start it twice.
    connectivityService = ConnectivityService();
    connectivityService.startPeriodicChecks();
  }

  /// Initialize all cubits
  static void _initializeCubits() {
    botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();

    // Initialize unsent events cubit

    // Initialize all other cubits
    metadataCubit = MetadataCubit();
    themeCubit = ThemeCubit();
    singleEventCubit = SingleEventCubit();

    relayInfoCubit = RelayInfoCubit();
    routingCubit = RoutingCubit();
    contactListCubit = ContactListCubit();
    routingCubit.routingViewInit();

    relaysProgressCubit = RelaysProgressCubit();
    mediaServersCubit = MediaServersCubit();
    yakiProAuthCubit = YakiProAuthCubit();
    analyticsCubit = AnalyticsCubit();
    subscriptionCubit = SubscriptionCubit();

    videoControllerManagerCubit = VideoControllerManagerCubit();
    unsentEventsCubit = UnsentEventsCubit();
  }

  static void _initFeedCubits() {}

  /// Setup authentication and signing
  static Future<void> _setupAuthAndSigning() async {
    // Check for external signer
    isExternalSignerInstalled =
        Platform.isAndroid && await Amberflutter().isAppInstalled();

    // Setup user signer if key exists
    final key = settingsCubit.key;
    if (StringUtil.isNotBlank(key)) {
      try {
        final isExternal = settingsCubit.isExternalSignerKey;
        final publicKey = !isExternal ? Keychain.getPublicKey(key!) : key!;

        final remoteSigner = nostrRepository.remoteSigners[publicKey];
        if (isExternal && isDesktopPlatform) {
          final selection = selectExternalSigner(
            isAmber: settingsCubit.isExternalSignerAmber,
            amberAvailable: isExternalSignerInstalled,
            remoteAvailable: remoteSigner != null,
          );
          currentSigner = switch (selection) {
            ExternalSignerSelection.amber => AmberEventSigner(publicKey),
            ExternalSignerSelection.remote => remoteSigner,
            ExternalSignerSelection.unavailable => null,
          };
        } else {
          switch (selectRestoredSigner(
            isExternal: isExternal,
            isAmberAccount: settingsCubit.isExternalSignerAmber,
            amberInstalled: isExternalSignerInstalled,
            hasRemoteSigner: remoteSigner != null,
          )) {
            case RestoredSignerKind.amber:
              currentSigner = AmberEventSigner(publicKey);
            case RestoredSignerKind.remote:
              currentSigner = remoteSigner;
            case RestoredSignerKind.local:
              currentSigner = Bip340EventSigner(key, publicKey);
            case RestoredSignerKind.none:
              break;
          }
        }

        if (isDesktopPlatform && currentSigner == null) {
          throw const IdentityStorageFailure(
            IdentityStorageFailureReason.signerUnavailable,
          );
        }
        if (isDesktopPlatform) {
          await localDatabaseRepository.verifyPersistedIdentity();
        }
        nc.setSigner(currentSigner);
      } on IdentityStorageFailure {
        rethrow;
      } catch (e) {
        if (isDesktopPlatform) {
          currentSigner = null;
          nc.setSigner(null);
          throw const IdentityStorageFailure(
            IdentityStorageFailureReason.signerUnavailable,
          );
        }
        if (kDebugMode) {
          print('Signer setup failed: $e');
        }
      }
    }
  }

  /// Initialize relay system
  static Future<void> _initializeRelaySystem() async {
    // Setup default relay list
    final pubkey = currentSigner?.getPublicKey() ?? '';
    UserRelayList? relayList;

    if (pubkey.isNotEmpty) {
      relayList = await nc.db.loadUserRelayList(pubkey);
    }

    currentUserRelayList =
        relayList ??
        UserRelayList(
          pubkey: currentSigner?.getPublicKey() ?? '',
          relays: {
            for (final String url in DEFAULT_BOOTSTRAP_RELAYS)
              url: ReadWriteMarker.readWrite,
          },
          createdAt: Helpers.now,
          refreshedTimestamp: Helpers.now,
        );

    if (isDesktopPlatform) {
      await nostrRepository.setCurrentUserDraft();
    } else {
      nostrRepository.setCurrentUserDraft();
    }

    // Connect to relays

    if (currentSigner != null) {
      currentUserRelayList.pubkey = currentSigner!.getPublicKey();

      unawaited(initRelays());
      _scheduleDelayedDataLoading();
    } else {
      nc.connectRelays(currentUserRelayList.urls.toList());
    }
  }

  /// Initialize notifications (critical timing: right after cubits)
  static void _initializeNotifications() {
    LocalNotificationManager.instance.initNotifications();

    // notificationsCubit.loadNotifications();
  }

  /// Configure system UI settings
  static void _configureSystemUI() {
    final view = PlatformDispatcher.instance.views.first;
    final physicalSize = view.physicalSize;
    final devicePixelRatio = view.devicePixelRatio;
    final logicalShortestSide = physicalSize.shortestSide / devicePixelRatio;
    final isTablet = logicalShortestSide >= 600;

    if (isTablet) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    }

    final imageCache = PaintingBinding.instance.imageCache;
    imageCache.maximumSize = 100; // adjust for your feed
    imageCache.maximumSizeBytes = 100 << 20; // 100MB
  }

  /// Start background services
  static void _startBackgroundServices() {
    onStart();
  }

  /// Schedule delayed loading of user data
  static void _scheduleDelayedDataLoading() {
    Future.delayed(const Duration(seconds: 2)).then((_) {
      settingsCubit.getYakiHonneApp();
    });
  }

  /// Initialize actions signer
  static void _initializeActionsSigner() {
    final keys = Keychain.generate();
    actionsSigner = Bip340EventSigner(keys.private, keys.public);
  }

  /// Initialize relays with enhanced error handling
  static Future<void> initRelays({bool newKey = false}) async {
    try {
      // Load metadata for existing users
      if (!newKey) {
        nostrRepository.loadCurrentSignerMetadata();
      }

      // Connect to relays
      await nc.connectRelays(currentUserRelayList.urls.toList());

      // Get user relay list for existing users
      if (!newKey) {
        final userRelayList = await nc.getSingleUserRelayList(
          currentSigner!.getPublicKey(),
          forceRefresh: true,
        );
        if (userRelayList != null) {
          currentUserRelayList = userRelayList;
        }
      }

      // Connect to additional relays
      await nc.connectNonConnectedRelays(currentUserRelayList.urls.toSet());

      // Fetch blossom servers now that relays are connected
      unawaited(mediaServersCubit.fetchBlossomServers());

      // Load contact list and setup gossip
      await _setupContactListAndGossip(newKey);
    } catch (e, stackTrace) {
      if (kDebugMode) {
        print('Relay initialization failed: $e');
        print('Stack trace: $stackTrace');
      }
    }
  }

  /// Setup contact list and gossip functionality
  static Future<void> _setupContactListAndGossip(bool newKey) async {
    if (newKey) {
      return;
    }

    try {
      if (kDebugMode) {
        print('Loading contact list...');
      }

      final contactList = await nc.loadContactList(
        currentSigner!.getPublicKey(),
        forceRefresh: true,
      );

      if (contactList != null) {
        if (settingsCubit.gossip ?? false) {
          feedRelaySet = await nc.getRelaySet(
            'feed',
            currentSigner!.getPublicKey(),
          );

          if (feedRelaySet == null) {
            feedRelaySet = await nc.calculateRelaySet(
              name: 'feed',
              ownerPubKey: currentSigner!.getPublicKey(),
              pubKeys: contactList.contacts,
              direction: RelayDirection.outbox,
              relayMinCountPerPubKey: 2,
            );

            await nc.saveRelaySet(feedRelaySet!);
          }

          await nc.connectNonConnectedRelays(
            feedRelaySet!.relaysMap.keys.toSet(),
          );
        } else {
          if (contactList.contacts.isNotEmpty) {
            nc.loadMissingRelayListsFromNip65OrNip02(contactList.contacts);
          }
        }
      }
    } catch (e, stack) {
      lg.i(stack);
      if (kDebugMode) {
        print('Contact list setup failed: $e');
      }
    }
  }

  /// Background service entry point
  @pragma('vm:entry-point')
  static Future<void> onStart() async {
    Timer.periodic(const Duration(seconds: 10), (timer) {
      try {
        nc.relaysAutoReconnect();
      } catch (e) {
        if (kDebugMode) {
          print('Relay reconnection failed: $e');
        }
      }
    });
  }
}
