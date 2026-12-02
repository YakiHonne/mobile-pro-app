import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../models/analytics_model.dart';
import '../../repositories/localdatabase_repository.dart';
import '../../repositories/nostr_functions_repository.dart';
import '../../utils/utils.dart';

part 'analytics_state.dart';

const _kBatchSize = 100;

/// Idle wait between EOSEs, not a response deadline: the query returns the
/// moment every relay has EOSE'd, and only waits this long on the ones that
/// stay silent. Relays either answer fast or they don't.
const _kFetchTimeoutSec = 2;

const _kRelayWaitSec = 15;

/// History is walked in slices, newest first, and the slice width adapts:
/// 90 days where there is data, doubling up to 2 years across empty stretches.
///
/// Completeness comes from the `until` cursor loop *inside* a slice, not from
/// the slice width — a 2-year slice still drains fully by paging. The grid is
/// only a containment boundary against a silent relay, so widening it over
/// history that turned out to be empty costs nothing and skips the queries.
const _kMinSliceSeconds = 90 * 24 * 3600;
const _kMaxSliceSeconds = 730 * 24 * 3600;

/// Next slice width: double over empty history, snap back to the floor the
/// moment a slice returns anything. The snap-back is the safety rule — as soon
/// as real data shows up we are back to small, well-contained questions.
int nextSliceSpan(int current, int pages) => pages == 0
    ? (current * 2).clamp(_kMinSliceSeconds, _kMaxSliceSeconds)
    : _kMinSliceSeconds;

/// 2021-01-01 — the oldest history worth walking back to.
const _kNostrGenesis = 1609459200;

/// Pages a typical slice takes to drain. Only sets the shape of the curve in
/// [bandPct] — a slice that needs more pages still advances, just in smaller
/// steps, so it can never overrun its band.
const _kPagesPerSlice = 3;

/// Position inside a slice's progress band, driven by pages fetched.
///
/// Total pages can't be known ahead of a fetch (cost is event density, not
/// calendar span), so this approaches the band's end without reaching it:
/// 0 pages → band start, 3 → halfway, 9 → three quarters. The point is that
/// the bar moves on every page, so a dense slice reads as slow rather than
/// stuck — the old code held one value for the whole slice.
///
/// Fractional on purpose: a backfill band is under a point wide, so rounding
/// here would put the stall straight back.
double bandPct(double bandStart, double bandEnd, int pages) {
  final progress = 1 - 1 / (1 + pages / _kPagesPerSlice);
  return (bandStart + (bandEnd - bandStart) * progress).clamp(
    bandStart,
    bandEnd,
  );
}

typedef AnalyticsPageFetcher =
    Future<List<Event>> Function({
      required List<int> kinds,
      List<String>? authors,
      List<String>? pTags,
      required int until,
      int? since,
      required int limit,
    });

/// One data type = one pass. Loaded one after the other, never in parallel, so
/// a slow relay on one type can't starve another and the user always knows
/// exactly what is being loaded.
typedef _SyncStep = ({String label, List<int> kinds, bool authored});

const _kSyncSteps = <_SyncStep>[
  (label: 'following', kinds: [EventKind.CONTACT_LIST], authored: true),
  (label: 'followers', kinds: [EventKind.CONTACT_LIST], authored: false),
  (label: 'notes', kinds: [EventKind.TEXT_NOTE], authored: true),
  // ponytail: drafts aren't published articles and _processEvent ignores
  // them — no point paying for the fetch.
  (label: 'articles', kinds: [EventKind.LONG_FORM], authored: true),
  (label: 'reactions', kinds: [EventKind.REACTION], authored: false),
  (label: 'reposts', kinds: [EventKind.REPOST], authored: false),
  (label: 'zaps', kinds: [EventKind.ZAP], authored: false),
];

/// Half the relays, but never fewer than two (or one, if that's all there is).
int relayQuorum(int total) =>
    total < 2 ? total : (total / 2).ceil().clamp(2, total);

/// Polls [ready] until it's true or [timeout] elapses. Returns whether it
/// became ready. Polling beats a connect-status listener here: if the sockets
/// are already open when we start, a listener would simply never fire.
Future<bool> pollUntil({
  required bool Function() ready,
  required Duration timeout,
  Duration interval = const Duration(milliseconds: 250),
  void Function()? onTick,
}) async {
  final deadline = DateTime.now().add(timeout);
  while (!ready()) {
    if (DateTime.now().isAfter(deadline)) return false;
    onTick?.call();
    await Future.delayed(interval);
  }
  return true;
}

class _StaleAnalyticsRequest implements Exception {}

class AnalyticsCubit extends Cubit<AnalyticsState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  AnalyticsCubit({
    String? Function()? pubkeyProvider,
    Future<void> Function()? relayWait,
    Future<void> Function()? beforeFetch,
    AnalyticsPageFetcher? fetchPage,
  }) : _pubkeyProvider =
           pubkeyProvider ?? (() => currentSigner?.getPublicKey()),
       _relayWait = relayWait,
       _beforeFetch = beforeFetch,
       _fetchPageFn = fetchPage ?? _defaultFetchPage,
       super(const AnalyticsState());

  final String? Function() _pubkeyProvider;
  final Future<void> Function()? _relayWait;
  final Future<void> Function()? _beforeFetch;
  final AnalyticsPageFetcher _fetchPageFn;

  static Future<List<Event>> _defaultFetchPage({
    required List<int> kinds,
    List<String>? authors,
    List<String>? pTags,
    required int until,
    int? since,
    required int limit,
  }) {
    return NostrFunctionsRepository.getEventsAsync(
      kinds: kinds,
      pubkeys: authors,
      pTags: pTags,
      until: until,
      since: since,
      limit: limit,
      source: EventsSource.all,
      timeout: _kFetchTimeoutSec,
    );
  }

  int _generation = 0;
  bool _isCurrent(int generation) =>
      !isClosed && generation == _generation && _pubkeyProvider() == _pubkey;
  void _checkCurrent(int generation) {
    if (!_isCurrent(generation)) throw _StaleAnalyticsRequest();
  }

  String? _liveSubId;
  String? _pubkey;
  int _lastKind3CreatedAt = 0;

  ProfileStats? _profile;
  final Map<String, ContentStat> _content = {};
  final Set<String> _processedIds = {};
  final Set<String> _followerPubkeys = {};

  // ponytail: prefs keys are per-pubkey so switching accounts can't leak
  // cached stats from one account into another.
  String get _kProfileStatsKey => 'analytics_profile_stats_$_pubkey';
  String get _kContentStatsKey => 'analytics_content_stats_$_pubkey';
  String get _kProcessedEventsKey => 'analytics_processed_events_$_pubkey';
  String get _kCursorAuthoredKey => 'analytics_cursor_authored_$_pubkey';
  String get _kLastSyncedAtKey => 'analytics_last_synced_at_$_pubkey';

  /// Drops the previous account's stats and its live relay subscription.
  void reset() {
    _generation++;
    _closeLive();
    _pubkey = null;
    _profile = null;
    _content.clear();
    _processedIds.clear();
    _followerPubkeys.clear();
    _lastKind3CreatedAt = 0;
    emit(const AnalyticsState());
  }

  Future<void> initialize() async {
    final newPubkey = _pubkeyProvider();
    if (newPubkey == null || newPubkey.isEmpty) return;
    if (_pubkey != newPubkey) reset();
    final generation = ++_generation;
    _closeLive();
    _pubkey = newPubkey;
    try {
      await _loadFromPrefs();
      _checkCurrent(generation);
      _emitLoaded();
      await _awaitRelays(generation);
      _checkCurrent(generation);
      final cursorAuthored = prefs.getInt(_kCursorAuthoredKey);
      if (cursorAuthored == null || _processedIds.isEmpty) {
        await _fullBackfill(generation);
      } else {
        await _deltaSync(cursorAuthored, generation);
      }
      _checkCurrent(generation);
      _openLiveSubscription(generation);
    } on _StaleAnalyticsRequest {
      return;
    } catch (_) {
      if (_isCurrent(generation)) {
        emit(state.copyWith(phase: SyncPhase.error));
      }
    }
  }

  Future<void> refresh() async {
    final pubkey = _pubkeyProvider();
    if (pubkey == null || pubkey.isEmpty) return;
    if (_pubkey != pubkey) reset();
    final generation = ++_generation;
    _pubkey = pubkey;
    _closeLive();
    try {
      await _clearStorage(generation);
      _checkCurrent(generation);
      _profile = null;
      _content.clear();
      _processedIds.clear();
      _followerPubkeys.clear();
      _lastKind3CreatedAt = 0;
      emit(const AnalyticsState(phase: SyncPhase.connecting));
      await _awaitRelays(generation);
      _checkCurrent(generation);
      await _fullBackfill(generation);
      _checkCurrent(generation);
      _openLiveSubscription(generation);
    } on _StaleAnalyticsRequest {
      return;
    } catch (_) {
      if (_isCurrent(generation)) {
        emit(state.copyWith(phase: SyncPhase.error));
      }
    }
  }

  /// Blocks until enough of the user's relays have an open socket, so a
  /// backfill can't run against a half-connected pool and then mark itself
  /// complete. On timeout we proceed anyway — dead relays never open.
  ///
  /// ponytail: a backfill that runs with only *some* relays up still writes
  /// the cursor, so the missing relays' history is never re-fetched. The
  /// quorum shrinks that window; it can't close it without hanging forever.
  Future<void> _awaitRelays(int generation) async {
    if (_relayWait != null) {
      await _relayWait();
      _checkCurrent(generation);
      return;
    }
    final urls = currentUserRelayList.urls.toList();
    if (urls.isEmpty) return;

    final quorum = relayQuorum(urls.length);
    int open() => urls.where(nc.isWebSocketOpen).length;

    await pollUntil(
      ready: () => open() >= quorum,
      timeout: const Duration(seconds: _kRelayWaitSec),
      onTick: () {
        _checkCurrent(generation);
        _emitStatus(
          phase: SyncPhase.connecting,
          pct: 0,
          msg: 'Connecting to relays… ${open()}/$quorum',
        );
      },
    );
  }

  @override
  Future<void> close() async {
    _generation++;
    _closeLive();
    return super.close();
  }

  void _closeLive() {
    if (_liveSubId != null) {
      nc.closeSubscriptions(_liveSubId!);
      _liveSubId = null;
    }
  }

  // ---------------------------------------------------------------------------
  // Sync engine
  // ---------------------------------------------------------------------------

  Future<void> _fullBackfill(int generation) => _runSteps(
    phase: SyncPhase.backfill,
    windowStart: _kNostrGenesis,
    generation: generation,
  );

  Future<void> _deltaSync(int since, int generation) => _runSteps(
    phase: SyncPhase.delta,
    windowStart: since,
    generation: generation,
  );

  /// Runs every step in [_kSyncSteps] one at a time, each with its own
  /// progress band and message. Nothing is fetched in parallel — completeness
  /// is worth more here than speed.
  Future<void> _runSteps({
    required SyncPhase phase,
    required int windowStart,
    required int generation,
  }) async {
    _checkCurrent(generation);
    final pubkey = _pubkey!;
    final now = Helpers.now;

    for (var i = 0; i < _kSyncSteps.length; i++) {
      _checkCurrent(generation);
      final step = _kSyncSteps[i];

      await _slicedFetch(
        kinds: step.kinds,
        authors: step.authored ? [pubkey] : null,
        pTags: step.authored ? null : [pubkey],
        windowStart: windowStart,
        windowEnd: now,
        stepLabel: step.label,
        phase: phase,
        pctStart: i * 100 / _kSyncSteps.length,
        pctEnd: (i + 1) * 100 / _kSyncSteps.length,
        generation: generation,
      );

      // Persist after each step so a kill mid-sync doesn't lose the earlier ones
      _checkCurrent(generation);
      await _flushToPrefs(generation);
      _checkCurrent(generation);
      _emitLoaded(phase: phase, pct: (i + 1) * 100 / _kSyncSteps.length);
    }

    _checkCurrent(generation);
    final cursorKey = _kCursorAuthoredKey;
    final syncedKey = _kLastSyncedAtKey;
    await prefs.setInt(cursorKey, now);
    _checkCurrent(generation);
    await prefs.setInt(syncedKey, now);
    _checkCurrent(generation);
    await _flushToPrefs(generation);
    _checkCurrent(generation);
    _emitLoaded(phase: SyncPhase.live, lastSyncedAt: now);
  }

  /// Walks the window in slices (newest first), and inside each slice pages
  /// with an `until` cursor until the slice is drained.
  ///
  /// The `until` walk is what makes a slice complete; the slice grid is what
  /// keeps a truncated or silent answer from cutting off the history below it,
  /// the way a single open-ended cursor walk would. Slice width therefore only
  /// buys containment granularity, so it grows over empty stretches
  /// ([nextSliceSpan]) — an account that started in 2025 stops paying ~20
  /// slices per step to walk 2021-2024 nothing.
  Future<void> _slicedFetch({
    required List<int> kinds,
    List<String>? authors,
    List<String>? pTags,
    required int windowStart,
    required int windowEnd,
    required String stepLabel,
    required SyncPhase phase,
    required double pctStart,
    required double pctEnd,
    required int generation,
  }) async {
    final windowSpan = windowEnd - windowStart;
    int sliceSpan = _kMinSliceSeconds;

    for (int sliceEnd = windowEnd; sliceEnd > windowStart;) {
      final sliceStart = (sliceEnd - sliceSpan).clamp(windowStart, sliceEnd);
      // Each slice owns the band matching the calendar it covers. Slice width
      // is calendar time, but cost is event density, so the band edges are the
      // only part known up front — within a band the bar is driven by pages.
      final bandStart =
          pctStart +
          ((windowEnd - sliceEnd) / windowSpan) * (pctEnd - pctStart);
      final bandEnd =
          pctStart +
          ((windowEnd - sliceStart) / windowSpan) * (pctEnd - pctStart);
      // final year = DateTime.fromMillisecondsSinceEpoch(sliceStart * 1000).year;

      int until = sliceEnd;
      int emptyTries = 0;
      int pages = 0;

      while (true) {
        _checkCurrent(generation);
        _emitStatus(
          phase: phase,
          pct: bandPct(bandStart, bandEnd, pages),
          msg: 'Loading $stepLabel',
        );

        if (_beforeFetch != null) {
          await _beforeFetch();
          _checkCurrent(generation);
        }
        final batch = await _fetchPage(
          kinds: kinds,
          authors: authors,
          pTags: pTags,
          since: sliceStart,
          until: until,
          limit: _kBatchSize,
        );

        _checkCurrent(generation);

        // lg.i('$stepLabel slice $year (${sliceSpan ~/ 86400}d): ${batch.length}');

        // An empty page can mean "nothing here" or "the relay was slow" —
        // retry once before writing the slice off.
        if (batch.isEmpty) {
          if (emptyTries++ >= 1) break;
          continue;
        }
        emptyTries = 0;
        pages++;

        for (final e in batch) {
          _processEvent(e);
        }
        _emitLoaded(phase: phase, pct: bandPct(bandStart, bandEnd, pages));

        // Step the cursor below the oldest event of this page. A page where
        // every event shares one timestamp would stall it, so force it down.
        final oldest = batch
            .map((e) => e.createdAt)
            .reduce((a, b) => a < b ? a : b);
        until = (oldest - 1 < until) ? oldest - 1 : until - 1;

        if (until < sliceStart) break;
      }

      if (sliceStart <= windowStart) break;
      sliceSpan = nextSliceSpan(sliceSpan, pages);
      sliceEnd = sliceStart - 1;
    }
  }

  /// Single-page fetch — wraps getEventsAsync.
  ///
  /// `EventsSource.all` on purpose: the default `cacheFirst` bumps the
  /// filter's `since` past whatever is already cached, which for a backwards
  /// walk means the relays are never asked for the older events at all.
  Future<List<Event>> _fetchPage({
    required List<int> kinds,
    List<String>? authors,
    List<String>? pTags,
    required int until,
    int? since,
    int limit = _kBatchSize,
  }) {
    return _fetchPageFn(
      kinds: kinds,
      authors: authors,
      pTags: pTags,
      until: until,
      since: since,
      limit: limit,
    );
  }

  void _emitStatus({
    SyncPhase phase = SyncPhase.backfill,
    required double pct,
    required String msg,
  }) {
    if (isClosed) return;
    emit(state.copyWith(phase: phase, syncPercent: pct, syncMessage: msg));
  }

  void _openLiveSubscription(int generation) {
    _checkCurrent(generation);
    _closeLive();
    final pubkey = _pubkey;
    if (pubkey == null || pubkey.isEmpty) return;
    final now = Helpers.now;

    _liveSubId = nc.addSubscription(
      [
        Filter(
          kinds: [
            EventKind.TEXT_NOTE,
            EventKind.REPOST,
            EventKind.REACTION,
            EventKind.LONG_FORM,
            EventKind.LONG_FORM_DRAFT,
          ],
          authors: [pubkey],
          since: now,
        ),
        Filter(
          kinds: [
            EventKind.CONTACT_LIST,
            EventKind.REPOST,
            EventKind.REACTION,
            EventKind.ZAP,
          ],
          p: [pubkey],
          since: now,
        ),
      ],
      currentUserRelayList.urls.toList(),
      eventCallBack: (event, _) async {
        try {
          _checkCurrent(generation);
          _processEvent(event);
          await _flushToPrefs(generation);
          _checkCurrent(generation);
          _emitLoaded(phase: SyncPhase.live);
        } on _StaleAnalyticsRequest {
          return;
        } catch (_) {
          if (_isCurrent(generation)) {
            emit(state.copyWith(phase: SyncPhase.error));
          }
        }
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Event processors
  // ---------------------------------------------------------------------------

  void _processEvent(Event event) {
    // A late backfill/live callback can land after reset()/refresh() nulled the
    // pubkey; without an owner there is no profile to attribute stats to.
    if (_pubkey == null) return;
    if (_processedIds.contains(event.id)) return;
    _processedIds.add(event.id);
    final dateKey = _dateKey(event.createdAt);

    switch (event.kind) {
      case EventKind.TEXT_NOTE:
        _processNote(event, dateKey);
      case EventKind.LONG_FORM:
        _processArticle(event);
      case EventKind.REACTION:
        _processReaction(event, dateKey);
      case EventKind.REPOST:
        _processRepost(event, dateKey);
      case EventKind.ZAP:
        _processZap(event, dateKey);
      case EventKind.CONTACT_LIST:
        if (event.pubkey == _pubkey) {
          _processContactList(event, dateKey);
        } else {
          _processFollowerEvent(event, dateKey);
        }
    }
  }

  void _processNote(Event event, String dateKey) {
    if (event.pubkey != _pubkey) return;
    _upsertContent(
      event.id,
      kind: 1,
      publishedAt: event.createdAt,
      title: '',
      summary: event.content.substring(0, event.content.length.clamp(0, 120)),
    );
    final p = _getOrCreateProfile();
    p.notesCount++;
    appendToTimeSeries(p.dailyNotes, dateKey, 1);
  }

  void _processArticle(Event event) {
    if (event.pubkey != _pubkey) return;
    final titleTag = event.tags.firstWhere(
      (t) => t.isNotEmpty && t[0] == 'title',
      orElse: () => [],
    );
    final title = titleTag.length >= 2 ? titleTag[1] : '';
    _upsertContent(
      event.id,
      kind: 30023,
      publishedAt: event.createdAt,
      title: title,
      summary: event.content.substring(0, event.content.length.clamp(0, 120)),
    );
    _getOrCreateProfile().articlesCount++;
  }

  void _processReaction(Event event, String dateKey) {
    // Only count reactions received by the user (from others)
    if (event.pubkey == _pubkey) return;
    // Update per-content stats if we have that content indexed
    final eTag = _getETag(event);
    final p = _getOrCreateProfile();
    if (eTag != null && _content.containsKey(eTag)) {
      _content[eTag]!.reactionsCount++;
      _addEngagementRecord(
        p,
        EngagementRecord(
          contentId: eTag,
          type: 'reaction',
          createdAt: event.createdAt,
        ),
      );
    }
    // Always increment profile-level totals regardless of content index state
    p.reactionsReceived++;
    appendToTimeSeries(p.dailyReactions, dateKey, 1);
  }

  void _processRepost(Event event, String dateKey) {
    // Only count reposts received by the user (from others)
    if (event.pubkey == _pubkey) return;
    final eTag = _getETag(event);
    if (eTag != null && _content.containsKey(eTag)) {
      _content[eTag]!.repostsCount++;
    }
    _getOrCreateProfile().repostsReceived++;
  }

  void _processZap(Event event, String dateKey) {
    final sats = _parseSats(event);
    // Zaps can reference content via e-tag or just the profile via p-tag
    final eTag = _getETag(event);
    final p = _getOrCreateProfile();
    if (eTag != null && _content.containsKey(eTag)) {
      _content[eTag]!.zapsCount++;
      _content[eTag]!.zapsSats += sats;
      _addEngagementRecord(
        p,
        EngagementRecord(
          contentId: eTag,
          type: 'zap',
          createdAt: event.createdAt,
          sats: sats,
        ),
      );
    }
    p.zapsReceivedCount++;
    p.zapsReceivedSats += sats;
    appendToTimeSeries(p.dailyZapsSats, dateKey, sats.toDouble());
  }

  static const _kMaxEngagementRecords = 5000;

  /// ponytail: soft-capped FIFO — oldest drilldown data is the least useful
  /// (charts only ever look back 3 years), so trimming it first is fine.
  void _addEngagementRecord(ProfileStats p, EngagementRecord record) {
    p.engagementRecords.add(record);
    if (p.engagementRecords.length > _kMaxEngagementRecords) {
      p.engagementRecords.removeAt(0);
    }
  }

  void _processContactList(Event event, String dateKey) {
    // Only the user's own kind-3 (their following list). Followers are counted
    // from other people's p-tagged kind-3 events — see _processFollowerEvent.
    if (event.pubkey != _pubkey) return;
    if (event.createdAt <= _lastKind3CreatedAt) return;
    _lastKind3CreatedAt = event.createdAt;
    final following = event.tags
        .where((t) => t.isNotEmpty && t[0] == 'p')
        .length;
    _getOrCreateProfile().followingCount = following;
  }

  /// A kind-3 event p-tagging us: [event.pubkey] follows us. Plotted on the
  /// followers-growth chart by the event's created_at. If we've already seen
  /// this author, it's just a list update (they were already following us),
  /// not a new follow — skip it so growth isn't double-counted.
  void _processFollowerEvent(Event event, String dateKey) {
    if (!_followerPubkeys.add(event.pubkey)) return;
    final p = _getOrCreateProfile();
    p.followersCount = _followerPubkeys.length;
    appendToTimeSeries(p.dailyFollowers, dateKey, 1);
    p.followerRecords.add(
      FollowerRecord(pubkey: event.pubkey, followedAt: event.createdAt),
    );
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  ProfileStats _getOrCreateProfile() {
    _profile ??= ProfileStats(pubkey: _pubkey!);
    return _profile!;
  }

  void _upsertContent(
    String id, {
    required int kind,
    required int publishedAt,
    required String title,
    required String summary,
  }) {
    _content.putIfAbsent(
      id,
      () => ContentStat(
        eventId: id,
        kind: kind,
        publishedAt: publishedAt,
        title: title,
        summary: summary,
      ),
    );
  }

  String? _getETag(Event event) {
    final tag = event.tags.firstWhere(
      (t) => t.isNotEmpty && t[0] == 'e',
      orElse: () => [],
    );
    return tag.length >= 2 ? tag[1] : null;
  }

  int _parseSats(Event event) {
    try {
      final bolt11Tag = event.tags.firstWhere(
        (t) => t.isNotEmpty && t[0] == 'bolt11',
        orElse: () => [],
      );
      if (bolt11Tag.length < 2) return 0;
      final invoice = bolt11Tag[1].toLowerCase();
      final match = RegExp(r'^ln\w+?(\d+)([munp]?)').firstMatch(invoice);
      if (match == null) return 0;
      final amount = int.parse(match.group(1)!);
      final multiplier = match.group(2) ?? '';
      final int millisats;
      switch (multiplier) {
        case 'm':
          millisats = amount * 100000000;
        case 'u':
          millisats = amount * 100000;
        case 'n':
          millisats = amount * 100;
        case 'p':
          millisats = (amount * 0.1).round();
        default:
          millisats = amount * 100000000000;
      }
      return (millisats / 1000).floor();
    } catch (_) {
      return 0;
    }
  }

  String _dateKey(int unixTs) {
    final d = DateTime.fromMillisecondsSinceEpoch(unixTs * 1000, isUtc: true);
    return '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';
  }

  // ---------------------------------------------------------------------------
  // Persistence
  // ---------------------------------------------------------------------------

  Future<void> _loadFromPrefs() async {
    final profileJson = prefs.getString(_kProfileStatsKey);
    if (profileJson != null) {
      try {
        _profile = ProfileStats.fromJsonString(profileJson);
        _followerPubkeys.addAll(_profile!.followerRecords.map((r) => r.pubkey));
      } catch (_) {}
    }
    final contentJson = prefs.getString(_kContentStatsKey);
    if (contentJson != null) {
      try {
        final list = jsonDecode(contentJson) as List;
        for (final item in list) {
          final cs = ContentStat.fromJson(item as Map<String, dynamic>);
          _content[cs.eventId] = cs;
        }
      } catch (_) {}
    }
    final processedJson = prefs.getString(_kProcessedEventsKey);
    if (processedJson != null) {
      try {
        _processedIds.addAll(
          (jsonDecode(processedJson) as List).cast<String>(),
        );
      } catch (_) {}
    }
  }

  Future<void> _flushToPrefs(int generation) async {
    _checkCurrent(generation);
    final profileKey = _kProfileStatsKey;
    final contentKey = _kContentStatsKey;
    final processedKey = _kProcessedEventsKey;
    final profile = _profile?.toJsonString();
    final content = jsonEncode(_content.values.map((c) => c.toJson()).toList());
    final ids = _processedIds.toList();
    final storedIds = jsonEncode(
      ids.length > 5000 ? ids.sublist(ids.length - 5000) : ids,
    );
    if (profile != null) {
      await prefs.setString(profileKey, profile);
      _checkCurrent(generation);
    }
    await prefs.setString(contentKey, content);
    _checkCurrent(generation);
    await prefs.setString(processedKey, storedIds);
    _checkCurrent(generation);
  }

  Future<void> _clearStorage(int generation) async {
    final keys = [
      _kProfileStatsKey,
      _kContentStatsKey,
      _kProcessedEventsKey,
      _kCursorAuthoredKey,
      _kLastSyncedAtKey,
    ];
    for (final key in keys) {
      _checkCurrent(generation);
      await prefs.remove(key);
    }
    _checkCurrent(generation);
  }

  void _emitLoaded({
    SyncPhase phase = SyncPhase.live,
    double pct = 100,
    int? lastSyncedAt,
  }) {
    if (isClosed) return;
    final topContent = _content.values.toList()
      ..sort((a, b) => b.reactionsCount.compareTo(a.reactionsCount));
    emit(
      state.copyWith(
        phase: phase,
        syncPercent: pct,
        // Keep the step message visible between batches; only clear when done.
        syncMessage: phase == SyncPhase.live ? '' : state.syncMessage,
        stats: _profile,
        topContent: topContent.take(10).toList(),
        allContent: topContent,
        lastSyncedAt: lastSyncedAt ?? prefs.getInt(_kLastSyncedAtKey) ?? 0,
      ),
    );
  }
}
