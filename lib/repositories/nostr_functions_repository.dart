// ignore_for_file: unintended_html_in_doc_comment, use_build_context_synchronously

// =============================================================================
// IMPORTS
// =============================================================================
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:bolt11_decoder/bolt11_decoder.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr/remote_cache_event.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:uuid/v4.dart';
import 'package:yaki_pro/models/base_model.dart';
import 'package:yaki_pro/models/detailed_note_model.dart';

import '../common/functions/diverse_functions.dart';
import '../models/article_model.dart';
import '../models/curation_model.dart';
import '../models/dvm_pending_pages_result.dart';
import '../models/dvm_schedule_state.dart';
import '../models/schedule_dvm.dart';
import '../models/poll_model.dart';
import '../models/smart_widgets_components.dart';
import '../models/video_model.dart';
import '../utils/bot_toast_util.dart';
import '../utils/utils.dart';

// =============================================================================
// NOSTR FUNCTIONS REPOSITORY: Core Nostr protocol operations and data fetching
// =============================================================================
class NostrFunctionsRepository {
  // =============================================================================
  // CONSTANTS
  // =============================================================================
  static const uuid = UuidV4();

  // Cache repost content → parsed Event to avoid re-parsing the same JSON
  // when the same event arrives from multiple relays simultaneously.

  // =============================================================================
  // CACHE MANAGEMENT
  // =============================================================================

  /// Clear all cached data including gift wraps and cache manager.
  /// Returns true on success, shows error toast on failure.
  static Future<bool> clearCache() async {
    try {
      if (canSign()) {
        localDatabaseRepository.deleteNewestGiftWrap(
          currentSigner!.getPublicKey(),
        );
      }
      await nc.db.clearCache();
      return true;
    } catch (e) {
      BotToastUtils.showError('Error occurred while emptying the cache');
      return false;
    }
  }

  // =============================================================================
  // USER STATISTICS AND PROFILE DATA
  // =============================================================================

  /// Get comprehensive user statistics from remote cache.
  /// Returns follower counts, note counts, and zap statistics.
  static Future<Map<String, num>> getRcUserStats(String pubkey) async {
    final stats = <String, num>{};
    await nc.remoteCacheService.doQuery(
      filter: RemoteCacheFilter(
        type: RemoteCacheEventsType.userProfile,
        pubkey: pubkey,
      ),
      eventCallBack: (e) {
        if (e is RemoteCacheEvent &&
            e.kind == RemoteCacheEventKind.userInfoKind) {
          try {
            final d = jsonDecode(e.data['content']);
            stats.addAll({
              'followings': d['follows_count'] ?? 0,
              'followers': d['followers_count'] ?? 0,
              'notes': d['note_count'] ?? 0,
              'replies': d['reply_count'] ?? 0,
              'zaps_received': d['total_satszapped'] ?? 0,
              'zaps_received_count': d['total_zap_count'] ?? 0,
            });
          } catch (e) {
            lg.w('Error parsing user stats: $e');
          }
        }
      },
    );
    return stats;
  }

  /// Get popular notes for a specific user from remote cache.
  /// Limited to 5 notes, filtered for banned/muted users.
  static Future<List<DetailedNoteModel>> getRcPopularNotes(
    String pubkey,
  ) async {
    final notes = <DetailedNoteModel>[];
    await nc.remoteCacheService.doQuery(
      filter: RemoteCacheFilter(
        type: RemoteCacheEventsType.popularNotes,
        pubkey: pubkey,
        limit: 5,
      ),
      eventCallBack: (e) {
        if (e is Event && e.kind == EventKind.TEXT_NOTE) {
          notes.add(DetailedNoteModel.fromEvent(e));
        }
      },
    );
    return notes;
  }

  /// Get mutual connections between current user and target user.
  /// Saves metadata to cubit and returns set of mutual pubkeys.
  static Future<Set<String>> getRcUserMutuals(String pubkey) async {
    final metadata = <Metadata>[];
    final pubkeys = <String>{};
    if (!canSign()) {
      return pubkeys;
    }
    await nc.remoteCacheService.doQuery(
      filter: RemoteCacheFilter(
        type: RemoteCacheEventsType.userMutuals,
        pubkey: currentSigner!.getPublicKey(),
        userPubkey: pubkey,
      ),
      eventCallBack: (e) {
        if (e is Event && e.kind == EventKind.METADATA) {
          final m = Metadata.fromEvent(e);
          if (m != null) {
            metadata.add(m);
            pubkeys.add(e.pubkey);
          }
        }
      },
    );
    if (metadata.isNotEmpty) {
      metadataCubit.saveMetadatas(metadata);
    }
    return pubkeys;
  }

  // =============================================================================
  // TRENDING AND DISCOVERY DATA
  // =============================================================================

  /// Get trending users from the last 24 hours.
  /// Filters out banned and muted users.
  static Future<List<Metadata>> getRcTrendingUsers24() async {
    final metadatas = <Metadata>[];
    await nc.remoteCacheService.doQuery(
      filter: RemoteCacheFilter(type: RemoteCacheEventsType.trendingUsers24),
      eventCallBack: (e) {
        if (e is Event && e.kind == EventKind.METADATA) {
          final m = Metadata.fromEvent(e);
          if (m != null) {
            metadatas.add(m);
          }
        }
      },
    );
    return metadatas;
  }

  /// Get trending notes from the last hour.
  /// Uses scored events with trending1H selector.
  static Future<List<DetailedNoteModel>> getRcTrendingNotes1H() async {
    final notes = <DetailedNoteModel>[];
    await nc.remoteCacheService.doQuery(
      filter: RemoteCacheFilter(
        type: RemoteCacheEventsType.scored,
        selector: RemoteCacheEventsSelector.trending1H,
      ),
      eventCallBack: (e) {
        if (e is Event && e.kind == EventKind.TEXT_NOTE) {
          notes.add(DetailedNoteModel.fromEvent(e));
        }
      },
    );
    return notes;
  }

  /// Search for notes by tag using remote cache.
  /// Limited to 10 results, filters banned/muted users.
  static Future<List<DetailedNoteModel>> getRcNotesFromTags(String tag) async {
    final notes = <DetailedNoteModel>[];
    await nc.remoteCacheService.doQuery(
      filter: RemoteCacheFilter(
        type: RemoteCacheEventsType.search,
        query: tag,
        limit: 10,
      ),
      eventCallBack: (e) {
        if (e is Event && e.kind == EventKind.TEXT_NOTE) {
          notes.add(DetailedNoteModel.fromEvent(e));
        }
      },
    );
    return notes;
  }

  /// Get basic user information (follower/following counts).
  /// Simplified version of getRcUserStats for basic counts only.
  static Future<Map<String, dynamic>> getRcUserInfos(String pubkey) async {
    final counts = <String, int>{'followings': 0, 'followers': 0};
    await nc.remoteCacheService.doQuery(
      filter: RemoteCacheFilter(
        type: RemoteCacheEventsType.userProfile,
        pubkey: pubkey,
      ),
      eventCallBack: (e) {
        if (e is RemoteCacheEvent &&
            e.kind == RemoteCacheEventKind.userInfoKind) {
          try {
            final d = jsonDecode(e.data['content']);
            counts['followings'] = d['follows_count'] ?? 0;
            counts['followers'] = d['followers_count'] ?? 0;
          } catch (e) {
            lg.w('Error parsing user info: $e');
          }
        }
      },
    );
    return counts;
  }

  /// Get user followers asynchronously from remote cache.
  /// Saves metadata and returns set of follower pubkeys.
  static Future<Set<String>> getRcUserAsyncFollowers(String pubkey) async {
    final metadata = <Metadata>[];
    final pubkeys = <String>{};
    await nc.remoteCacheService.doQuery(
      filter: RemoteCacheFilter(
        type: RemoteCacheEventsType.userFollowers,
        pubkey: pubkey,
      ),
      eventCallBack: (e) {
        if (e is Event && e.kind == EventKind.METADATA) {
          final m = Metadata.fromEvent(e);
          if (m != null) {
            metadata.add(m);
            pubkeys.add(e.pubkey);
          }
        }
      },
    );
    if (metadata.isNotEmpty) {
      metadataCubit.saveMetadatas(metadata);
    }
    return pubkeys;
  }

  // =============================================================================
  // REMOTE CACHE FEED OPERATIONS
  // =============================================================================

  /// Build leading feed from remote cache based on feed type.
  /// Supports highlights and explore feeds with filtering and scoring.

  static Future<List<Metadata>> getUserSearch({
    required String search,
    int? limit,
  }) async {
    final Map<String, Event> users = {};

    try {
      await nc.remoteCacheService.doQuery(
        filter: RemoteCacheFilter(
          type: RemoteCacheEventsType.userSearch,
          limit: limit,
          query: search,
        ),
        eventCallBack: (event) {
          if (event is Event && event.kind == EventKind.METADATA) {
            users[event.id] = event;
          }
        },
      );
    } catch (e) {
      lg.i('Error building RC leading feed: $e');
    }

    return users.values.map((e) => Metadata.fromEvent(e)!).toList();
  }

  // =============================================================================
  // POLLING AND VOTING OPERATIONS
  // =============================================================================

  /// Fetch zap polls with filtering and sorting capabilities.
  /// Supports filtering by authors, tags, IDs, and time ranges.
  static void getZapPolls({
    required Function(List<PollModel>) onPollsFunc,
    required Function() onDone,
    List<String>? pubkeys,
    List<String>? tags,
    List<String>? ids,
    int? since,
    int? until,
    int? limit,
  }) {
    List<String> currentUncompletedRelays = nc.activeRelays();
    final Map<String, PollModel> pollsToBeEmitted = {};

    final f1 = Filter(
      kinds: [EventKind.POLL],
      authors: pubkeys,
      t: tags,
      ids: ids,
      until: until,
      limit: limit,
    );

    final id = nc.addSubscription(
      [f1],
      [],
      eventCallBack: (event, relay) {
        final poll = PollModel.fromEvent(event);
        final oldPoll = pollsToBeEmitted[poll.id];
        if (oldPoll == null || poll.createdAt.isAfter(oldPoll.createdAt)) {
          pollsToBeEmitted[poll.id] = poll;
        }
      },
      eoseCallBack: (curationRequestId, ok, relay, unCompletedRelays) {
        currentUncompletedRelays = unCompletedRelays;
        if (ok.status && pollsToBeEmitted.isNotEmpty) {
          final updatedPolls = pollsToBeEmitted.values.toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
          onPollsFunc.call(updatedPolls);
        }
        nc.closeSubscription(curationRequestId, relay);
      },
    );

    _startSubscriptionTimer(currentUncompletedRelays, onDone, id);
  }

  static void _startSubscriptionTimer(
    List<String> currentUncompletedRelays,
    Function() onDone,
    String id,
  ) {
    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (currentUncompletedRelays.isEmpty || timer.tick > timerTicks) {
        timer.cancel();
        onDone.call();
        nc.closeRequests([id]);
      }
    });
  }
  // =============================================================================
  // SMART WIDGETS OPERATIONS
  // =============================================================================

  /// Publish a cloned smart widget to the network.
  /// Handles widget creation, tagging, and relay publishing.
  static Future<void> publishClonedSmartWidget({
    required SmartWidget sm,
    required Function(SmartWidget) onSuccess,
  }) async {
    final cancel = BotToastUtils.showLoading();
    try {
      final event = await Event.genEvent(
        content: sm.title,
        kind: EventKind.SMART_WIDGET_ENH,
        signer: currentSigner,
        tags: [
          getClientTag(),
          ['d', sm.identifier],
          ['image', sm.smartWidgetBox.image.url],
          if (sm.smartWidgetBox.inputField != null)
            ['input', sm.smartWidgetBox.inputField!.placeholder],
          ...sm.smartWidgetBox.buttons.map(
            (e) => ['button', e.text, e.type.name.toLowerCase(), e.url],
          ),
        ],
      );

      if (event == null) {
        cancel.call();
        return;
      }

      final isSuccessful = await sendEvent(
        event: event,
        relays: currentUserRelayList.writes,
        setProgress: true,
      );

      if (isSuccessful) {
        onSuccess.call(SmartWidget.fromEvent(event));
      }
    } catch (e) {
      lg.e('Error publishing smart widget: $e');
    } finally {
      cancel.call();
    }
  }

  // =============================================================================
  // VIDEOS FUNCTIONS
  // =============================================================================

  static Future<void> getVideos({
    required bool loadHorizontal,
    required bool loadVertical,
    required Function(List<VideoModel>) onHorizontalVideos,
    required Function(List<VideoModel>) onVerticalVideos,
    Function(List<VideoModel>)? onAllVideos,
    required Function() onDone,
    int? since,
    int? until,
    int? limit,
    String? relay,
    List<String>? pubkeys,
    List<String>? videosIds,
  }) async {
    List<String> currentUncompletedRelays = nc.activeRelays();
    final Map<String, VideoModel> horizontalEvents = {};
    final Map<String, VideoModel> verticalEvents = {};
    final Map<String, VideoModel> allEvents = {};

    final f1 = Filter(
      kinds: [EventKind.VIDEO_HORIZONTAL],
      since: since,
      until: until,
      d: videosIds,
      limit: limit,
      authors: pubkeys,
    );

    final f2 = Filter(
      kinds: [EventKind.VIDEO_VERTICAL],
      since: since,
      until: until,
      d: videosIds,
      limit: limit,
      authors: pubkeys,
    );

    final id = nc.addSubscription(
      [if (loadHorizontal) f1, if (loadVertical) f2],
      StringUtil.isBlank(relay) ? [] : [relay!],
      eventCallBack: (event, relay) {
        if (event.kind == EventKind.VIDEO_HORIZONTAL ||
            event.kind == EventKind.VIDEO_VERTICAL) {
          final isHorizontal = event.kind == EventKind.VIDEO_HORIZONTAL;
          final video = VideoModel.fromEvent(event, relay: relay);

          if (video.url.isNotEmpty) {
            final old = isHorizontal
                ? horizontalEvents[video.id]
                : verticalEvents[video.id];

            final chosen = filterVideoModel(
              oldVideoModel: old,
              newVideoModel: video,
            );

            allEvents[chosen.id] = chosen;

            if (isHorizontal) {
              horizontalEvents[chosen.id] = chosen;
            } else {
              verticalEvents[chosen.id] = chosen;
            }
          }
        }
      },
      eoseCallBack: (requestId, ok, relay, unCompletedRelays) {
        currentUncompletedRelays = unCompletedRelays;
        if (allEvents.isNotEmpty) {
          onAllVideos?.call(allEvents.values.toList());
        }
        if (horizontalEvents.isNotEmpty) {
          onHorizontalVideos.call(horizontalEvents.values.toList());
        }
        if (verticalEvents.isNotEmpty) {
          onVerticalVideos.call(verticalEvents.values.toList());
        }
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (currentUncompletedRelays.isEmpty || timer.tick > timerTicks) {
        timer.cancel();
        onDone.call();
        nc.closeRequests([id]);
      }
    });
  }

  static VideoModel filterVideoModel({
    required VideoModel? oldVideoModel,
    required VideoModel newVideoModel,
  }) {
    return _filterModel<VideoModel>(
      oldModel: oldVideoModel,
      newModel: newVideoModel,
      isNewer: (old, fresh) => old.createdAt.isBefore(fresh.createdAt),
      mergeRelays: (target, source) => target.relays.addAll(source.relays),
    );
  }

  // =============================================================================
  // DMS FUNCTIONS
  // =============================================================================

  static Future<Map<String, List<Event>>> getUserDmsAsync({
    int? since,
    int? until,
  }) async {
    final directMessages = <String, Event>{};
    final giftWraps = <String, Event>{};
    final pubkey = currentSigner!.getPublicKey();

    final f1 = Filter(
      kinds: [EventKind.DIRECT_MESSAGE],
      p: [pubkey],
      since: since,
      until: until,
    );

    final f3 = Filter(
      kinds: [EventKind.DIRECT_MESSAGE],
      authors: [pubkey],
      since: since,
      until: until,
    );

    final f2 = Filter(
      kinds: [EventKind.GIFT_WRAP],
      p: [pubkey],
      since: since,
      until: until,
    );

    await nc.doQuery(
      [f1, f2, f3],
      [],
      source: EventsSource.relays,
      timeOut: 2,
      eventCallBack: (event, relay) {
        if (event.kind == EventKind.GIFT_WRAP) {
          if (giftWraps[event.id] == null) {
            giftWraps[event.id] = event;
          }
        } else if (event.kind == EventKind.DIRECT_MESSAGE) {
          if (directMessages[event.id] == null) {
            directMessages[event.id] = event;
          }
        }
      },
    );

    return {
      'directMessages': directMessages.values.toList(),
      'giftWraps': giftWraps.values.toList(),
    };
  }

  static String getUserDms({
    int? since,
    int? since1059,
    required Function(Event) kind1059Events,
    required Function(Event) kind4Events,
  }) {
    final Set<String> dms = {};
    final pubkey = currentSigner!.getPublicKey();

    final f1 = Filter(
      kinds: [EventKind.DIRECT_MESSAGE],
      p: [pubkey],
      since: since,
    );

    final f3 = Filter(
      kinds: [EventKind.DIRECT_MESSAGE],
      authors: [pubkey],
      since: since,
    );

    final f2 = Filter(
      kinds: [EventKind.GIFT_WRAP],
      since: since1059 != null ? since1059 - 172800 : null,
      p: [pubkey],
    );

    return nc.addSubscription(
      [f1, f2, f3],
      [],
      eventCallBack: (event, relay) async {
        if (!dms.contains(event.id)) {
          dms.add(event.id);
          if (event.kind == EventKind.GIFT_WRAP) {
            kind1059Events.call(event);
          } else if (event.kind == EventKind.DIRECT_MESSAGE) {
            kind4Events.call(event);
          }
        }
      },
      eoseCallBack: (curationRequestId, ok, relay, unCompletedRelays) {},
    );
  }

  // =============================================================================
  // NOTIFICATIONS FUNCTIONS
  // =============================================================================

  // * app curations /
  // =============================================================================
  // CURATIONS FUNCTIONS
  // =============================================================================

  static Stream<List<Curation>> getCurationsByPubkeys({
    required List<String> pubkeys,
  }) {
    final controller = StreamController<List<Curation>>();
    List<String> currentUncompletedRelays = nc.activeRelays();
    final Map<String, Curation> curationsToBeEmitted = {};

    nc.addSubscription(
      [
        Filter(
          kinds: [EventKind.CURATION_ARTICLES, EventKind.CURATION_VIDEOS],
          authors: pubkeys,
        ),
      ],
      [],
      eventCallBack: (event, relay) {
        if (event.kind == EventKind.CURATION_ARTICLES ||
            event.kind == EventKind.CURATION_VIDEOS) {
          final curation = Curation.fromEvent(event, relay);

          final oldCuration = curationsToBeEmitted[curation.identifier];

          curationsToBeEmitted[curation.identifier] = filterCuration(
            oldCuration: oldCuration,
            newCuration: curation,
          );
        }
      },
      eoseCallBack: (curationRequestId, ok, relay, unCompletedRelays) {
        currentUncompletedRelays = unCompletedRelays;
        if (curationsToBeEmitted.isNotEmpty) {
          final values = curationsToBeEmitted.values.toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

          if (!controller.isClosed) {
            controller.add(values);
          }
        }

        nc.closeSubscription(curationRequestId, relay);
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (currentUncompletedRelays.isEmpty || timer.tick > timerTicks) {
        controller.close();
        timer.cancel();
      }
    });

    return controller.stream;
  }

  static void getCurations({
    required Function(List<Curation>) onCurations,
    required Function() onDone,
  }) {
    final Map<String, Curation> curationsToBeEmitted = {};
    List<String> currentUncompletedRelays = nc.activeRelays();

    nc.addSubscription(
      [
        Filter(kinds: [EventKind.CURATION_ARTICLES, EventKind.CURATION_VIDEOS]),
      ],
      [],
      eventCallBack: (event, relay) {
        if (event.kind == EventKind.CURATION_ARTICLES ||
            event.kind == EventKind.CURATION_VIDEOS) {
          try {
            final curation = Curation.fromEvent(event, relay);
            if (curation.eventsIds.isNotEmpty) {
              final oldCuration = curationsToBeEmitted[curation.identifier];

              curationsToBeEmitted[curation.identifier] = filterCuration(
                oldCuration: oldCuration,
                newCuration: curation,
              );
            }
          } catch (_) {}
        }
      },
      eoseCallBack: (curationRequestId, ok, relay, unCompletedRelays) {
        currentUncompletedRelays = unCompletedRelays;
        if (curationsToBeEmitted.isNotEmpty) {
          final updatedCurations = curationsToBeEmitted.values.toList();

          updatedCurations.sort((a, b) => b.createdAt.compareTo(a.createdAt));

          onCurations.call(updatedCurations);
        }

        nc.closeSubscription(curationRequestId, relay);
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (currentUncompletedRelays.isEmpty || timer.tick > timerTicks) {
        onDone.call();
        timer.cancel();
      }
    });
  }

  static Curation filterCuration({
    required Curation? oldCuration,
    required Curation newCuration,
  }) {
    return _filterModel<Curation>(
      oldModel: oldCuration,
      newModel: newCuration,
      isNewer: (old, fresh) => old.createdAt.compareTo(fresh.createdAt) < 1,
      mergeRelays: (target, source) => target.relays.addAll(source.relays),
    );
  }

  // * get events * /
  static Stream<Event> getEvents({
    List<String>? ids,
    List<String>? dTags,
    List<String>? pubkeys,
    List<String>? tags,
    List<String>? aTags,
    List<String>? eTags,
    List<String>? pTags,
    List<int>? kinds,
    int? limit,
    String? relay,
    int? until,
  }) {
    final controller = StreamController<Event>();
    List<String> currentUncompletedRelays = nc.activeRelays();
    final List<String> selectedRelays = relay != null
        ? [relay]
        : pubkeys?.isNotEmpty ?? false
        ? []
        : [];

    final seenIds = <String>{};

    nc.addSubscription(
      [
        if (dTags != null && dTags.isNotEmpty)
          Filter(
            d: dTags,
            authors: pubkeys,
            t: tags,
            p: pTags,
            limit: limit,
            until: until,
          ),
        Filter(
          ids: ids,
          authors: pubkeys,
          e: eTags,
          t: tags,
          p: pTags,
          limit: limit,
          kinds: kinds,
          until: until,
        ),
      ],
      selectedRelays,
      eventCallBack: (event, relay) {
        if (!controller.isClosed && seenIds.add(event.id)) {
          controller.add(event);
        }
      },
      eoseCallBack: (curationRequestId, ok, relay, unCompletedRelays) {
        currentUncompletedRelays = unCompletedRelays;
        nc.closeSubscription(curationRequestId, relay);
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (currentUncompletedRelays.isEmpty || timer.tick > timerTicks) {
        controller.close();
        timer.cancel();
      }
    });

    return controller.stream;
  }

  static Future<List<Event>> getEventsAsync({
    List<String>? ids,
    List<String>? dTags,
    List<String>? pubkeys,
    List<String>? tags,
    List<String>? aTags,
    List<String>? eTags,
    List<String>? pTags,
    List<String>? kTags,
    List<String>? lTags,
    List<int>? kinds,
    int? limit,
    List<String>? relays,
    int? until,
    int? since,
    bool compareById = true,
    bool relyOnLongestTags = false,
    bool includeExpired = true,
    bool includeIds = true,
    NostrCore? core,
    EventsSource? source,
    int? timeout,
  }) async {
    final events = <String, Event>{};
    final selectedRelays =
        relays ??
        (core != null ? <String>[] : currentUserRelayList.urls.toList());

    Filter? f1;
    Filter? f2;

    if (dTags != null) {
      f1 = Filter(
        d: dTags,
        authors: pubkeys,
        t: tags,
        p: pTags,
        limit: limit,
        until: until,
        k: kTags,
        kinds: kinds,
        since: since,
        l: lTags,
      );
    }

    f2 = Filter(
      ids: ids,
      authors: pubkeys,
      p: pTags,
      e: eTags,
      t: tags,
      limit: limit,
      kinds: kinds,
      k: kTags,
      l: lTags,
      until: until,
      since: since,
    );

    await (core ?? nc).doQuery(
      [?f1, if (includeIds) f2],
      selectedRelays,
      timeOut: timeout ?? 1,
      includeExpired: includeExpired,
      source: source ?? EventsSource.cacheFirst,
      eventCallBack: (event, relay) {
        // if (kinds?.contains(Nip51List.FOLLOW_SET) ?? false) {
        //   lg.i('$relay => ${event.toJson()}');
        // }

        if (compareById) {
          if (events[event.id] == null) {
            events[event.id] = event;
          }
        } else {
          if (event.dTag != null) {
            final e = events[event.dTag];
            if (e == null) {
              events[event.dTag!] = event;
            } else {
              if (relyOnLongestTags) {
                if (e.tags.length < event.tags.length) {
                  events[event.dTag!] = event;
                }
              } else {
                if (e.createdAt < event.createdAt) {
                  events[event.dTag!] = event;
                }
              }
            }
          }
        }
      },
    );

    final evs = events.values.toList();

    evs.sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return evs;
  }

  static Stream<Event> getCurrentUserRelatedData() {
    final controller = StreamController<Event>();
    List<String> currentUncompletedRelays = nc.activeRelays();

    final pubkey = currentSigner!.getPublicKey();

    nc.doQuery(
      [
        Filter(
          kinds: [
            if (canSign()) ...[EventKind.MUTE_LIST, EventKind.PINNED_NOTES],
            EventKind.CATEGORIZED_BOOKMARK,
          ],
          authors: [pubkey],
        ),
        Filter(
          kinds: [EventKind.DM_RELAYS, EventKind.SEARCH_RELAYS],
          authors: [pubkey],
        ),
        Filter(kinds: [EventKind.INTEREST_SET], authors: [pubkey]),
      ],
      currentUserRelayList.urls.toList(),
      source: EventsSource.relays,
      eventCallBack: (event, relay) {
        if (!controller.isClosed) {
          controller.add(event);
        }
      },
      eoseCallBack: (curationRequestId, ok, relay, unCompletedRelays) {
        currentUncompletedRelays = unCompletedRelays;
        nc.closeSubscription(curationRequestId, relay);
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (currentUncompletedRelays.isEmpty || timer.tick > timerTicks) {
        controller.close();
        timer.cancel();
      }
    });

    return controller.stream;
  }

  static Stream<Event> getContentStats({
    required List<String> noteIds,
    required List<String> aTags,
    List<String>? pubkeys,
    int? since,
    int? until,
    bool includeComments = false,
  }) {
    final controller = StreamController<Event>();
    List<String> currentUncompletedRelays = nc.activeRelays();

    final filters = <Filter>[];
    final nds = List<String>.from(noteIds);
    final atgs = List<String>.from(aTags);

    if (nds.isNotEmpty) {
      final f1 = Filter(
        e: nds,
        authors: pubkeys,
        kinds: [
          EventKind.TEXT_NOTE,
          EventKind.REACTION,
          EventKind.REPOST,
          if (includeComments) EventKind.COMMENT,
        ],
        since: since,
        until: until,
      );

      final f2 = Filter(
        q: nds,
        authors: pubkeys,
        kinds: [EventKind.TEXT_NOTE],
        since: since,
        until: until,
      );

      final f3 = Filter(
        e: nds,
        since: since,
        until: until,
        kinds: [EventKind.ZAP],
      );

      filters.addAll([f1, f2, f3]);
    }

    if (atgs.isNotEmpty) {
      final f1 = Filter(
        a: atgs,
        authors: pubkeys,
        kinds: [
          EventKind.TEXT_NOTE,
          EventKind.REACTION,
          EventKind.REPOST,
          if (includeComments) EventKind.COMMENT,
        ],
        since: since,
        until: until,
      );

      final f2 = Filter(
        q: aTags,
        authors: pubkeys,
        kinds: [EventKind.TEXT_NOTE],
        since: since,
        until: until,
      );

      final f3 = Filter(
        a: atgs,
        since: since,
        until: until,
        kinds: [EventKind.ZAP],
      );

      filters.addAll([f1, f2, f3]);
    }

    final seenIds = <String>{};

    nc.addSubscription(
      filters,
      [],
      eventCallBack: (event, relay) {
        if (!controller.isClosed && seenIds.add(event.id)) {
          if (cleanEvent(event: event, noteIds: nds, aTags: atgs)) {
            if ((event.kind == EventKind.TEXT_NOTE &&
                    !event.isUncensoredNote()) ||
                event.kind != EventKind.TEXT_NOTE) {
              controller.add(event);
            }
          }
        }
      },
      eoseCallBack: (curationRequestId, ok, relay, unCompletedRelays) {
        currentUncompletedRelays = unCompletedRelays;
        nc.closeSubscription(curationRequestId, relay);
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (currentUncompletedRelays.isEmpty || timer.tick > timerTicks) {
        controller.close();
        timer.cancel();
      }
    });

    return controller.stream;
  }

  static bool cleanEvent({
    required Event event,
    required List<String> noteIds,
    required List<String> aTags,
  }) {
    final hasEtag = event.eTags.any((element) => noteIds.contains(element));

    if (hasEtag) {
      return true;
    }

    final hasAtag = event.aTags.any((element) => aTags.contains(element));

    if (hasAtag) {
      return true;
    }

    final q = event.getQtag(getDTag: false);

    return q != null && (noteIds.contains(q.key) || aTags.contains(q.key));
  }

  static Stream<Event> getForwardingEvents({
    List<String>? ids,
    List<String>? dTags,
    List<String>? pubkeys,
    List<int>? kinds,
    List<String>? relays,
  }) {
    final controller = StreamController<Event>();
    List<String> currentUncompletedRelays = nc.relays();

    final filter = Filter(d: dTags, authors: pubkeys, ids: ids, kinds: kinds);

    final seenIds = <String>{};

    nc.addSubscription(
      [filter],
      relays ?? [],
      eventCallBack: (event, relay) {
        if (!controller.isClosed && seenIds.add(event.id)) {
          controller.add(event);
        }
      },
      eoseCallBack: (curationRequestId, ok, relay, unCompletedRelays) {
        currentUncompletedRelays = unCompletedRelays;
        nc.closeSubscription(curationRequestId, relay);
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (currentUncompletedRelays.isEmpty || timer.tick > timerTicks) {
        controller.close();
        timer.cancel();
      }
    });

    return controller.stream;
  }

  // =============================================================================
  // BOOKMARKS FUNCTIONS
  // =============================================================================

  // * get user stats /
  static void getUserFollowers({
    required String pubkey,
    required Function(Set<String>) onFollowers,
    required Function(Set<String>) onDone,
  }) {
    final Set<String> followers = {};
    List<String> currentUncompletedRelays = nc.activeRelays();

    nc.addSubscription(
      [
        Filter(kinds: [EventKind.CONTACT_LIST], p: [pubkey]),
      ],
      [],
      eventCallBack: (event, relay) async {
        if (event.kind == EventKind.CONTACT_LIST && event.pubkey != pubkey) {
          if (!followers.contains(event.pubkey)) {
            followers.add(event.pubkey);
          }
        }
      },
      eoseCallBack: (authorRequestId, ok, relay, unCompletedRelays) {
        currentUncompletedRelays = unCompletedRelays;
        nc.closeSubscription(authorRequestId, relay);
      },
    );

    Timer.periodic(const Duration(seconds: 1), (timer) {
      if (currentUncompletedRelays.isEmpty || timer.tick > timerTicks) {
        timer.cancel();
        onDone.call(followers);
      } else {
        onFollowers.call(followers);
      }
    });
  }

  // * connect to relay /
  static Future<bool> connectToRelay(String relay) async {
    try {
      final r = {...currentUserRelayList.relays};

      r[relay] = ReadWriteMarker.readWrite;

      final userRelaySet = await nc.setNip65Relays(
        r,
        currentUserRelayList.urls.toList(),
        currentSigner!,
        (ok, relay, unCompletedRelays) {},
      );

      if (userRelaySet != null) {
        currentUserRelayList = userRelaySet;
        nc.connectNonConnectedRelays(userRelaySet.urls.toSet());
        return true;
      } else {
        BotToastUtils.showError("Couldn't update relays' list.");
        return false;
      }
    } catch (e) {
      return false;
    }
  }

  // * get events stats /

  static Stream<Metadata> getUserMetaData({required String pubkey}) {
    final controller = StreamController<Metadata>();
    List<String> currentUncompletedRelays = nc.activeRelays();

    int authorCreatedAt = 0;

    nc.addSubscription(
      [
        Filter(kinds: [EventKind.METADATA], authors: [pubkey]),
      ],
      [],
      eventCallBack: (event, relay) {
        if (event.kind == EventKind.METADATA) {
          final author = Metadata.fromMap(
            jsonDecode(event.content),
            pubkey: event.pubkey,
            createdAt: event.createdAt,
            tags: event.tags,
          );

          if (authorCreatedAt.compareTo(author.createdAt) < 1) {
            authorCreatedAt = author.createdAt;
            controller.add(author);
          }
        }
      },
      eoseCallBack: (curationRequestId, ok, relay, unCompletedRelays) {
        currentUncompletedRelays = unCompletedRelays;
        nc.closeSubscription(curationRequestId, relay);
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (currentUncompletedRelays.isEmpty || timer.tick > timerTicks) {
        controller.close();
        timer.cancel();
      }
    });

    return controller.stream;
  }

  static Future<void> setCustomTopics(String topic) async {
    final cancel = BotToastUtils.showLoading();

    final List<String> currentTopics = List<String>.from([]);

    if (currentTopics.contains(topic.trim())) {
      currentTopics.remove(topic.trim());
    } else {
      currentTopics.add(topic);
    }

    final event = await Event.genEvent(
      kind: EventKind.APP_CUSTOM,
      tags: [
        ['d', yakihonneTopicTag],
        ...currentTopics.map((e) => ['t', e]),
      ],
      content: '',
      signer: currentSigner,
    );

    if (event == null) {
      cancel.call();
      return;
    }

    final isSuccessful = await NostrFunctionsRepository.sendEvent(
      event: event,
      relays: currentUserRelayList.writes,
      setProgress: true,
    );

    if (isSuccessful) {
      BotToastUtils.showSuccess('Your topics have been updated');
    }

    cancel.call();
  }

  // * get home page data /

  static Future<List<BaseEventModel>> getDiscoverAlgoData({
    List<String>? relays,
    List<String>? pubkeys,
    int? until,
    int? since,
    int? limit,
    List<int>? kinds,
  }) async {
    final list = <BaseEventModel>[];

    final events = await getEventsAsync(
      kinds: kinds,
      until: until,
      since: since,
      limit: limit,
      relays: relays,
      pubkeys: pubkeys,
      core: nc,
    );

    for (final e in events) {
      if (e.kind == EventKind.LONG_FORM) {
        list.add(Article.fromEvent(e));
      }

      if (e.kind == EventKind.CURATION_ARTICLES ||
          e.kind == EventKind.CURATION_VIDEOS) {
        list.add(Curation.fromEvent(e, ''));
      }

      if (e.kind == EventKind.VIDEO_HORIZONTAL ||
          e.kind == EventKind.VIDEO_VERTICAL) {
        list.add(VideoModel.fromEvent(e));
      }
    }

    return list;
  }

  static Future<List<Event>> getLeadingRelayData({
    required List<String> relays,
    bool includeExpired = true,
    List<String>? pubkeys,
    int? until,
    int? since,
    int? limit,
  }) async {
    return getEventsAsync(
      kinds: [EventKind.TEXT_NOTE],
      until: until,
      since: since,
      limit: limit,
      relays: relays,
      core: nc,
      source: EventsSource.all,
      pubkeys: pubkeys,
      includeExpired: includeExpired,
    );
  }

  static Future<List<Event>> getLeadingPacksData({
    required List<String> pubkeys,
    int? until,
    int? since,
    int? limit,
    bool includeExpired = true,
  }) async {
    return getEventsAsync(
      kinds: [EventKind.TEXT_NOTE],
      until: until,
      since: since,
      limit: limit,
      includeExpired: includeExpired,
      core: nc,
      source: EventsSource.all,
      pubkeys: pubkeys,
    );
  }

  static Future<List<Event>> getMediaRelayData({
    required List<String> relays,
    int? until,
    int? since,
    int? limit,
  }) async {
    return getEventsAsync(
      kinds: [
        EventKind.VIDEO_HORIZONTAL,
        EventKind.VIDEO_VERTICAL,
        EventKind.LEGACY_VIDEO_HORIZONTAL,
        EventKind.LEGACY_VIDEO_VERTICAL,
        EventKind.PICTURE,
      ],
      until: until,
      since: since,
      limit: limit,
      relays: relays,
      core: nc,
      source: EventsSource.all,
    );
  }

  static Future<List<Event>> getMediaPacksData({
    required List<String> pubkeys,
    int? until,
    int? since,
    int? limit,
  }) async {
    return getEventsAsync(
      kinds: [
        EventKind.VIDEO_HORIZONTAL,
        EventKind.VIDEO_VERTICAL,
        EventKind.LEGACY_VIDEO_HORIZONTAL,
        EventKind.LEGACY_VIDEO_VERTICAL,
        EventKind.PICTURE,
      ],
      until: until,
      since: since,
      limit: limit,
      core: nc,
      source: EventsSource.all,
      pubkeys: pubkeys,
    );
  }

  static List<BaseEventModel> orderedList(List<BaseEventModel> list) {
    final values = list..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    return values;
  }

  // =============================================================================
  // FLASH NEWS FUNCTIONS
  // =============================================================================

  // =============================================================================
  // VOTES FUNCTIONS
  // =============================================================================

  // * add voting event /
  static Future<String?> addVote({
    required String eventId,
    required bool upvote,
    required bool isEtag,
    required String eventPubkey,
    String? identifier,
    int? kind,
  }) async {
    final event = await Event.genEvent(
      kind: 7,
      content: upvote ? '+' : '-',
      signer: currentSigner,
      verify: true,
      tags: [
        if (isEtag)
          ['e', eventId]
        else
          Nip33.coordinatesToTag(
            EventCoordinates(kind!, eventPubkey, identifier!, ''),
          ),
        ['p', eventPubkey],
      ],
    );

    if (event == null) {
      return null;
    } else {
      final relays = await broadcastRelays(eventPubkey);

      final isSuccessful = await sendEvent(
        event: event,
        relays: relays,
        setProgress: true,
      );

      return isSuccessful ? event.id : null;
    }
  }

  static Future<Event?> getEventById({
    required bool isIdentifier,
    String? eventId,
    String? author,
    List<int>? kinds,
    List<String>? relays,
    EventsSource? source,
  }) async {
    Event? event;

    final f1 = Filter(
      authors: author != null ? [author] : null,
      ids: isIdentifier || eventId == null ? null : [eventId],
      d: isIdentifier && eventId != null ? [eventId] : null,
      kinds: kinds,
    );

    await nc.doQuery(
      [f1],
      relays ?? [],
      eventCallBack: (newEvent, relay) {
        if (event == null || event!.createdAt < newEvent.createdAt) {
          event = newEvent;
        }
      },
      eoseCallBack: (requestId, ok, relay, unCompletedRelays) {
        nc.closeSubscription(requestId, relay);
      },
      timeOut: 2,
      source: source ?? EventsSource.cacheFirst,
    );

    return event;
  }

  static Future<Event?> getZapEvent({
    required String eventId,
    required String pTag,
    required bool isIdentifier,
    int? since,
  }) async {
    Event? event;
    final completer = Completer<Event?>();
    List<String> uncompletedRelays = nc.relays();

    final f1 = Filter(
      e: isIdentifier ? null : [eventId],
      a: !isIdentifier ? null : [eventId],
      p: [pTag],
      kinds: [EventKind.ZAP],
    );

    nc.addSubscription(
      [f1],
      [],
      eventCallBack: (newEvent, relay) {
        if (newEvent.kind == EventKind.ZAP) {
          if (event == null ||
              (event != null &&
                  event!.createdAt.compareTo(newEvent.createdAt) == -1)) {
            event = newEvent;
          }
        }
      },
      eoseCallBack: (requestId, ok, relay, unCompletedRelays) {
        uncompletedRelays = unCompletedRelays;
        nc.closeSubscription(requestId, relay);
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (uncompletedRelays.isEmpty ||
          event != null ||
          timer.tick > timerTicks * 2) {
        completer.complete(event);
        timer.cancel();
      }
    });

    return completer.future;
  }

  // * flash news invoice
  static Future<bool> checkPayment(
    String eventId, {
    bool skipDelay = false,
  }) async {
    if (!skipDelay) {
      await Future.delayed(const Duration(seconds: 2));
    }

    final completer = Completer<bool>();

    bool isChecked = false;

    nc.addSubscription(
      [
        Filter(kinds: [EventKind.ZAP], p: [yakihonneHex], e: [eventId]),
      ],
      [],
      eventCallBack: (event, relay) {
        if (event.kind == EventKind.ZAP) {
          for (final t in event.tags) {
            if (t[0] == 'e' && t.length >= 2 && t[1] == eventId) {
              isChecked = true;
            }
          }
        }
      },
      eoseCallBack: (requestId, ok, relay, unCompletedRelays) {
        nc.closeSubscription(requestId, relay);
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (isChecked) {
        timer.cancel();
        completer.complete(true);
      } else if (timer.tick > 20) {
        timer.cancel();
        completer.complete(false);
      }
    });

    return completer.future;
  }

  static Future<Event?> checkInvoicePayment({
    required String id,
    required bool isIdentifier,
    String? p,
  }) async {
    await Future.delayed(const Duration(seconds: 2));

    final completer = Completer<Event?>();
    Event? ev;

    final f = Filter(
      kinds: [EventKind.ZAP],
      p: p != null ? [p] : null,
      e: !isIdentifier && id.isNotEmpty ? [id] : null,
      a: isIdentifier && id.isNotEmpty ? [id] : null,
    );

    nc.addSubscription(
      [f],
      [],
      eventCallBack: (event, relay) {
        if (event.kind == EventKind.ZAP) {
          for (final t in event.tags) {
            if (isIdentifier && t.length >= 2 && t[0] == 'a' && t[1] == id) {
              ev = event;
            } else if (!isIdentifier &&
                t.length >= 2 &&
                t[0] == 'e' &&
                t[1] == id) {
              ev = event;
            }
          }
        }
      },
      eoseCallBack: (requestId, ok, relay, unCompletedRelays) {
        nc.closeSubscription(requestId, relay);
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (ev != null) {
        timer.cancel();
        completer.complete(ev);
      } else if (timer.tick > 20) {
        timer.cancel();
        completer.complete(null);
      }
    });

    return completer.future;
  }

  // * report event /
  static Future<bool> report({
    required String reason,
    required String comment,
    required bool isEtag,
    required String eventPubkey,
    String? identifier,
    String? eventId,
    int? kind,
  }) async {
    final completer = Completer<bool>();

    final event = await Event.genEvent(
      kind: 1984,
      tags: [
        if (isEtag) ['e', eventId!, reason],
        if (!isEtag)
          Nip33.coordinatesToTag(
            EventCoordinates(kind!, eventPubkey, identifier!, reason),
          ),
        ['p', eventPubkey],
      ],
      content: comment,
      signer: currentSigner,
    );

    if (event == null) {
      completer.complete(false);
    } else {
      bool isSuccessful = false;

      nc.sendEvent(
        event,
        [],
        sendCallBack: (ok, relay, unCompletedRelays) {
          if (ok.status && !isSuccessful) {
            isSuccessful = true;
          }
        },
      );

      Timer.periodic(const Duration(milliseconds: 500), (timer) {
        if (isSuccessful || timer.tick > timerTicks) {
          completer.complete(isSuccessful);
          timer.cancel();
        }
      });
    }

    return completer.future;
  }

  static Future<bool> setFollowingEvent({
    required bool isFollowingAuthor,
    required String targetPubkey,
  }) async {
    if (isFollowingAuthor) {
      await contactListCubit.removeContact(targetPubkey);
    } else {
      await contactListCubit.addContact(targetPubkey);
    }

    nostrRepository.contactListController.sink.add(contactListCubit.contacts);

    return true;
  }

  static Future<void> queryEvents(
    List<Filter> filters,
    List<String> relays, {
    int timeOut = 5,
    int? startingTimeout,
    bool includeExpired = true,
    bool closeRelaysOnFinish = true,
    Duration? connectTimeout,
    EventsSource source = EventsSource.cacheFirst,
    NostrCore? core,
    void Function(Event, String)? eventCallBack,
    void Function(String, OKEvent, String, List<String>)? eoseCallBack,
  }) async {
    final targetRelays = relays.map((e) => Relay.clean(e) ?? e).toList();
    final client = core ?? nc;
    final missingRelays = client.missingRelays(targetRelays);

    if (missingRelays.isNotEmpty) {
      final connectFuture = client.connectRelays(
        missingRelays,
        waitForAuth: true,
      );
      if (connectTimeout != null) {
        await connectFuture.timeout(connectTimeout, onTimeout: () {});
      } else {
        await connectFuture;
      }
    }

    try {
      await client.doQuery(
        filters,
        targetRelays,
        timeOut: timeOut,
        startingTimeout: startingTimeout,
        includeExpired: includeExpired,
        source: source,
        eventCallBack: eventCallBack,
        eoseCallBack: eoseCallBack,
      );
    } catch (e) {
      lg.e('Error querying events: $e');
    } finally {
      if (closeRelaysOnFinish && missingRelays.isNotEmpty) {
        unawaited(client.closeConnect(missingRelays));
      }
    }
  }

  // =============================================================================
  // EVENT MANAGEMENT
  // =============================================================================

  /// Helper method to handle event operations with timer-based completion
  ///
  /// This reduces code duplication between sendEvent and deleteEvent functions
  static Future<bool> _handleEventOperation({
    required Event event,
    required List<String> relays,
    required int timeout,
    required Function(bool success) onComplete,
    bool relyOnUnsentEvents = true,
    String? destinationPubkey,
    void Function(String)? onAccepted,
  }) async {
    final completer = Completer<bool>();
    bool isSuccessful = false;

    final missingRelays = nc.missingRelays(relays);

    await _connectMissingRelays(missingRelays);

    nc.sendEvent(
      event,
      relays,
      sendCallBack: (ok, relay, unCompletedRelays) {
        if (ok.status && !isSuccessful) {
          isSuccessful = true;
          onAccepted?.call(relay);
        }
      },
    );

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      // Handle offline case (like setProgress does)
      if (!connectivityService.isConnected && relyOnUnsentEvents) {
        if (missingRelays.isNotEmpty) {
          nc.closeConnect(missingRelays);
        }

        timer.cancel();
        unsentEventsCubit.addUnsentEvent(event, pubkey: destinationPubkey);
        nc.db.saveEvent(event);
        completer.complete(true);
        return;
      }

      // Handle success or timeout
      if (isSuccessful || timer.tick > timeout) {
        timer.cancel();

        if (missingRelays.isNotEmpty) {
          nc.closeConnect(missingRelays);
        }

        if (isSuccessful) {
          // Remove from unsent events if successful (like setProgress does)
          if (relyOnUnsentEvents) {
            unsentEventsCubit.removeUnsentEvent(event.id);
          }

          nc.db.saveEvent(event);
          onComplete(true);
        } else if (relyOnUnsentEvents) {
          unsentEventsCubit.addUnsentEvent(event);
          nc.db.saveEvent(event);
        }

        completer.complete(relyOnUnsentEvents || isSuccessful);
      }
    });

    return completer.future;
  }

  static Future<String?> sendEventToRelay({
    required Event event,
    required List<String> relays,
  }) async {
    String? acceptedRelay;
    await _handleEventOperation(
      event: event,
      relays: relays.map((url) => Relay.clean(url) ?? url).toSet().toList(),
      timeout: timerTicks,
      onComplete: (_) {},
      relyOnUnsentEvents: false,
      onAccepted: (relay) => acceptedRelay = relay,
    );
    return acceptedRelay;
  }

  /// Sends an event to the specified relays and tracks its progress
  ///
  /// Returns a Future<bool> that completes when the event is successfully sent
  /// or when the timeout is reached
  static Future<bool> sendEvent({
    required Event event,
    required bool setProgress,
    List<String>? relays,
    int? timeout,
    bool relyOnUnsentEvents = true,
    String? destinationPubkey,
  }) async {
    final id = uuid.generate();
    final ur = currentUserRelayList.urls.toList();

    final targetRelays =
        (relays ?? (ur.isNotEmpty ? ur : DEFAULT_BOOTSTRAP_RELAYS))
            .map((e) => Relay.clean(e) ?? e)
            .toList();
    final actualTimeout = timeout ?? timerTicks;

    if (setProgress) {
      return _sendEventWithProgress(
        event: event,
        requestId: id,
        relays: targetRelays,
        timeout: actualTimeout,
        relyOnUnsentEvents: relyOnUnsentEvents,
        destinationPubkey: destinationPubkey,
      );
    } else {
      return _handleEventOperation(
        event: event,
        relays: targetRelays,
        timeout: actualTimeout,
        onComplete: (success) {},
        relyOnUnsentEvents: relyOnUnsentEvents,
        destinationPubkey: destinationPubkey,
      );
    }
  }

  /// An unreachable relay must not hold the publish spinner past the send
  /// timeout, so connecting is capped and failures fall through to the send.
  static Future<void> _connectMissingRelays(List<String> missingRelays) async {
    if (missingRelays.isEmpty) return;
    try {
      await nc
          .connectRelays(missingRelays)
          .timeout(const Duration(seconds: 3), onTimeout: () {});
    } catch (e) {
      lg.i('connectRelays failed: $e');
    }
  }

  /// Sends event with progress tracking
  static Future<bool> _sendEventWithProgress({
    required Event event,
    required String requestId,
    required List<String> relays,
    required int timeout,
    required bool relyOnUnsentEvents,
    String? destinationPubkey,
  }) async {
    final completer = Completer<bool>();
    bool isSuccessful = false;

    final missingRelays = nc.missingRelays(relays);

    await _connectMissingRelays(missingRelays);

    nc.sendEvent(
      event,
      relays,
      sendCallBack: (ok, relay, unCompletedRelays) {
        if (ok.status) {
          relaysProgressCubit?.setRelays(
            requestId: requestId,
            incompleteRelays: unCompletedRelays,
            chosenTotalRelays: relays,
          );

          isSuccessful = true;
        }
      },
    );

    // Check for completion periodically
    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      // Handle offline case
      if (!connectivityService.isConnected && relyOnUnsentEvents) {
        if (missingRelays.isNotEmpty) {
          nc.closeConnect(missingRelays);
        }

        timer.cancel();
        unsentEventsCubit.addUnsentEvent(event, pubkey: destinationPubkey);

        nc.db.saveEvent(event);
        completer.complete(true);
        return;
      }

      // Handle success or timeout
      if (isSuccessful || timer.tick > timeout) {
        timer.cancel();

        if (missingRelays.isNotEmpty) {
          nc.closeConnect(missingRelays);
        }

        if (isSuccessful) {
          if (relyOnUnsentEvents) {
            unsentEventsCubit.removeUnsentEvent(event.id);
          }

          nc.db.saveEvent(event);
        } else if (relyOnUnsentEvents) {
          unsentEventsCubit.addUnsentEvent(
            event,
            pubkey: destinationPubkey,
          );
          nc.db.saveEvent(event);
        }

        completer.complete(isSuccessful);
      }
    });

    return completer.future;
  }

  // =============================================================================
  // EVENT MANAGEMENT
  // =============================================================================

  /// Deletes an event by publishing a deletion event (kind 5)
  ///
  /// Parameters:
  /// - eventId: The ID of the event to delete
  /// - label: Optional label for the deletion
  /// - type: Optional type for the deletion
  /// - relays: Optional list of relays to send the deletion to
  static Future<bool> deleteEvent({
    required String eventId,
    String? aTag,
    String? lable,
    String? type,
    String? pTag,
    List<String>? relays,
    bool relyOnUnsentEvents = true,
  }) async {
    final event = await Event.genEvent(
      kind: EventKind.EVENT_DELETION,
      tags: [
        if (eventId.isNotEmpty) ['e', eventId],
        if (aTag != null && aTag.isNotEmpty) ['a', aTag],
        if (lable != null && lable.isNotEmpty) ['l', lable, type!],
        if (pTag != null && pTag.isNotEmpty) ['p', pTag],
      ],
      content: 'this event is to be deleted',
      signer: currentSigner,
    );

    if (event == null) {
      return false;
    }

    return _handleEventOperation(
      event: event,
      relays: relays ?? [],
      timeout: timerTicks,
      onComplete: (_) {
        nc.db.removeEvent(eventId);
      },
      relyOnUnsentEvents: relyOnUnsentEvents,
    );
  }

  static Future<bool> deleteEvents({
    required List<String> eventIds,
    List<String>? relays,
    bool relyOnUnsentEvents = true,
  }) async {
    final event = await Event.genEvent(
      kind: EventKind.EVENT_DELETION,
      tags: eventIds.map((e) => ['e', e]).toList(),
      content: 'these events are to be deleted',
      signer: currentSigner,
    );

    if (event == null) {
      return false;
    }

    return _handleEventOperation(
      event: event,
      relays: relays ?? [],
      timeout: timerTicks,
      onComplete: (_) {
        nc.db.removeEvents(eventIds);
      },
      relyOnUnsentEvents: relyOnUnsentEvents,
    );
  }

  // =============================================================================
  // FILTERS
  // =============================================================================
  static void filterComments({
    required Comment comment,
    required Map<String, Comment> comments,
    StreamController? controller,
  }) {
    final canBeAdded =
        comments[comment.id] == null ||
        comments[comment.id]!.createdAt.compareTo(comment.createdAt) < 1;

    if (canBeAdded) {
      comments[comment.id] = comment;
      if (controller != null && !controller.isClosed) {
        controller.add(comments);
      }
    }
  }

  static void filterReports({
    required String report,
    required Set<String> reports,
    StreamController? controller,
  }) {
    reports.add(report);
    if (controller != null && !controller.isClosed) {
      controller.add(reports);
    }
  }

  static void filterZaps({
    required List<String> zapsEventIds,
    required Map<String, double> zaps,
    required Event event,
    required bool isEtag,
    String? identifier,
    StreamController? controller,
  }) {
    final isATagAvailable = event.tags.where((element) {
      if (isEtag) {
        return element.first == 'e';
      } else {
        if (element.first == 'a') {
          final c = Nip33.getEventCoordinates(element);
          return c != null && c.identifier == identifier;
        } else {
          return false;
        }
      }
    });

    if (isATagAvailable.isEmpty) {
      return;
    }

    if (!zapsEventIds.contains(event.id)) {
      final receipt = Nip57.getZapReceipt(event);
      final req = Bolt11PaymentRequest(receipt.bolt11);

      zapsEventIds.add(event.id);
      final zapPubkey = getZapPubkey(event.tags).first;
      final usedPubkey = zapPubkey.isNotEmpty ? zapPubkey : event.pubkey;

      if (zaps[usedPubkey] == null) {
        zaps[usedPubkey] = (req.amount.toDouble() * 100000000)
            .round()
            .toDouble();
      } else {
        zaps[usedPubkey] =
            ((zaps[usedPubkey] ?? 0) + (req.amount.toDouble() * 100000000))
                .round()
                .toDouble();
      }

      if (controller != null && !controller.isClosed) {
        controller.add(zaps);
      }
    }
  }

  // =============================================================================
  // ARTICLES FUNCTIONS
  // =============================================================================

  /// Generic filter method for models with relays and createdAt properties
  /// This helps reduce code duplication across multiple filter methods
  static T _filterModel<T>({
    required T? oldModel,
    required T newModel,
    required bool Function(T oldModel, T newModel) isNewer,
    required void Function(T target, T source) mergeRelays,
  }) {
    if (oldModel != null) {
      final shouldUseNew = isNewer(oldModel, newModel);

      if (shouldUseNew) {
        mergeRelays(newModel, oldModel);
        return newModel;
      } else {
        mergeRelays(oldModel, newModel);
        return oldModel;
      }
    } else {
      return newModel;
    }
  }

  static Article filterArticle({
    required Article? oldArticle,
    required Article newArticle,
  }) {
    return _filterModel<Article>(
      oldModel: oldArticle,
      newModel: newArticle,
      isNewer: (old, fresh) => old.createdAt.isBefore(fresh.createdAt),
      mergeRelays: (target, source) => target.relays.addAll(source.relays),
    );
  }

  // ── Scheduled notes (DVM) ─────────────────────────────────────────────────

  static Future<DvmMasterResponse?> getDvmMasterResponse() async {
    final events = await getEventsAsync(
      pTags: [currentSigner!.getPublicKey()],
      tags: [DEFAULT_SCHEDULE_DVM_MASTER_TAG],
      kinds: [EventKind.GIFT_WRAP],
    );

    if (events.isNotEmpty) {
      final unwrapped = await currentSigner!.decrypt44Event(events.first);
      if (unwrapped != null) {
        return DvmMasterResponse.fromJson(unwrapped.content);
      }
      return null;
    } else {
      return requestDvmMaster();
    }
  }

  static Future<DvmMasterResponse?> requestDvmMaster() async {
    final event = Event.withoutSignature(
      pubkey: currentSigner!.getPublicKey(),
      kind: EventKind.DVM_SCHEDULE_MASTER_REQUEST,
      tags: [
        ['p', DEFAULT_SCHEDULE_DVM_PUBKEY],
        ['k', '3'],
      ],
      content: jsonEncode({'t': DEFAULT_SCHEDULE_DVM_MASTER_REQUEST, 'v': 3}),
    );

    final wrapped = await currentSigner!.encrypt44Event(
      event,
      DEFAULT_SCHEDULE_DVM_PUBKEY,
    );
    if (wrapped == null) return null;

    await sendEvent(event: wrapped, setProgress: false);

    final f = Filter(
      p: [currentSigner!.getPublicKey()],
      t: [DEFAULT_SCHEDULE_DVM_MASTER_TAG],
      kinds: [EventKind.GIFT_WRAP],
    );
    final response = await _getDvmResponseEvents(f);

    if (response.isNotEmpty) {
      final unwrapped = await currentSigner!.decrypt44Event(response.first);
      if (unwrapped != null) {
        return DvmMasterResponse.fromJson(unwrapped.content);
      }
    }
    return null;
  }

  static Future<List<DvmPendingItem>> getScheduledNotes() async {
    try {
      final master = await getDvmMasterResponse();
      if (master == null) return [];

      final indexEvents = await getEventsAsync(
        kinds: [EventKind.APP_CUSTOM],
        pubkeys: [DEFAULT_SCHEDULE_DVM_PUBKEY],
        dTags: ['pidgeon:v3:mb:${master.mb}:index'],
        includeIds: false,
        compareById: false,
      );
      if (indexEvents.isEmpty) return [];

      final decryptedIndex = await Nip44v2.decrypt(
        indexEvents.first.content,
        master.mailboxKey,
      );
      final scheduleState = DvmScheduleState.fromJson(decryptedIndex);
      if (scheduleState.pendingPages.isEmpty) return [];

      final dTags = scheduleState.pendingPages.map((e) => e.d).toList();
      final pageEvents = await getEventsAsync(
        kinds: [EventKind.APP_CUSTOM],
        dTags: dTags,
        pubkeys: [DEFAULT_SCHEDULE_DVM_PUBKEY],
        compareById: false,
        includeIds: false,
      );
      if (pageEvents.isEmpty) return [];

      final decryptedPage = await Nip44v2.decrypt(
        pageEvents.first.content,
        master.mailboxKey,
      );
      final result = DvmPendingPagesResult.fromJson(decryptedPage);

      if (result.rev != scheduleState.rev) return [];

      return result.pending.where((e) => e.jobType == 'note').toList();
    } catch (e) {
      lg.i(e);
      return [];
    }
  }

  static Future<List<Event>> _getDvmResponseEvents(Filter f) async {
    final list = <Event>[];
    final completer = Completer<List<Event>>();
    late String subId;
    try {
      subId = await nc.doSubscribe(
        [f],
        [],
        eventCallBack: (event, relay) {
          if (f.kinds?.contains(event.kind) ?? false) list.add(event);
        },
        eoseCallBack: (p0, p1, p2, p3) {},
      );
    } catch (_) {
      completer.complete(list);
      return completer.future;
    }

    Timer.periodic(const Duration(milliseconds: 500), (timer) {
      if (list.isNotEmpty || timer.tick > 20) {
        completer.complete(list);
        timer.cancel();
        nc.closeSubscriptions(subId);
      }
    });

    return completer.future;
  }
}
