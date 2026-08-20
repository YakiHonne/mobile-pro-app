import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../common/functions/diverse_functions.dart';
import '../../logic/relay_info_cubit/relay_info_cubit.dart';
import '../../repositories/http_functions_repository.dart';
import '../../repositories/nostr_functions_repository.dart';
import '../../utils/utils.dart';

part 'subscribers_state.dart';

class SubscribersCubit extends Cubit<SubscribersState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  SubscribersCubit() : super(const SubscribersState());

  StreamSubscription<RelayInfoState>? _relayInfoSub;

  static const int _kGatewayAccess = 1163;
  static const String _kNip63RelaysUrl = '${cacheUrl}relays/nips/63';

  // ── Premium relay resolution ────────────────────────────────────────────────

  List<String> _premiumRelays() {
    final infos = relayInfoCubit.state.relayInfos;
    final userUrls = currentUserRelayList.urls.toList();

    final premium = userUrls
        .where((url) => infos[url]?.nips.contains('63') == true)
        .toList();
    return premium.isNotEmpty ? premium : yakiProDefaultRelays;
  }

  // ── Load ────────────────────────────────────────────────────────────────────

  Future<void> load() async {
    emit(state.copyWith(status: SubscribersStatus.loading));
    try {
      final pubkey = currentSigner?.getPublicKey() ?? '';
      if (pubkey.isEmpty) {
        emit(state.copyWith(status: SubscribersStatus.loaded));
        return;
      }

      final userRelayUrls = currentUserRelayList.urls.toList();

      // Fetch relay infos first so we can identify NIP-63 relays.
      // Without this, relayInfos is empty and _premiumRelays() always
      // falls back to yakiProDefaultRelays which don't support NIP-63.
      await relayInfoCubit.getRelayInfoMetadata(userRelayUrls);

      final relays = _premiumRelays();
      lg.i('Subscriber load — pubkey: $pubkey, relays: $relays');
      lg.i(
        Nip19.encodePubkey(
          'ac330d1d2bcdf6a709f24b066e9c44c53944d923b003817280a0d1bd05fa7e36',
        ),
      );

      final results = await Future.wait([
        // gateway kind-30000 follow list (#d = userPubkey) — relay-only, no cache
        NostrFunctionsRepository.getEventsAsync(
          kinds: [Nip51List.FOLLOW_SET],
          pubkeys: [yakiProGatewayPubkey],
          dTags: [pubkey],
          relays: relays,
          source: EventsSource.relays,
        ),
        // user's kind-1163 events (access grant + direct subscriber grants) — relay-only
        NostrFunctionsRepository.getEventsAsync(
          kinds: [_kGatewayAccess],
          pubkeys: [pubkey],
          relays: relays,
          source: EventsSource.relays,
        ),
        HttpFunctionsRepository.yakiProGetAllowedRelays(),
        HttpFunctionsRepository.yakiProGetPaymentHistory(),
      ]);

      final followEvents = results[0] as List<Event>;
      final userGatewayEvents = results[1] as List<Event>;
      final allowedRelaysData = results[2] as Map<String, dynamic>?;

      // Pre-sorted newest-first by the backend — don't re-sort.
      final historyData = results[3] as Map<String, dynamic>?;
      final payments = ((historyData?['payments'] as List<dynamic>?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map(PaymentEntry.fromMap)
          .toList();
      final summaries = ((historyData?['subscribers'] as List<dynamic>?) ?? [])
          .whereType<Map<String, dynamic>>()
          .map(SubscriberSummary.fromMap)
          .toList();

      // kind 30000 from gateway → delegated follow list
      followEvents.removeWhere((element) => element.dTag != pubkey);
      final followEvent = followEvents.fold<Event?>(
        null,
        (prev, e) => prev == null || e.createdAt > prev.createdAt ? e : prev,
      );

      for (final element in followEvents) {
        lg.i(element.toDetailedJson());
      }

      final followList = followEvent?.pTags ?? [];

      // kind 1163 from user: split by tag type
      // - has #a → own gateway access declaration
      // - has #p → direct subscriber grant
      final accessEvent = userGatewayEvents.firstWhere(
        (e) => e.tags.any((t) => t.length >= 2 && t[0] == 'a'),
        orElse: () =>
            Event.withoutSignature(pubkey: '', kind: 0, tags: [], content: ''),
      );
      final hasAccess = accessEvent.pubkey.isNotEmpty;

      final directSubscribers = userGatewayEvents
          .where((e) => e.tags.any((t) => t.length >= 2 && t[0] == 'p'))
          .expand(
            (e) => e.tags
                .where((t) => t.length >= 2 && t[0] == 'p')
                .map((t) => DirectSubscriber(id: e.id, pubkey: t[1])),
          )
          .toList();

      final delegationList =
          (allowedRelaysData?['delegation_list'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [];

      final rows = userRelayUrls
          .map(
            (url) =>
                RelayRow(url: url, isDelegated: delegationList.contains(url)),
          )
          .toList();

      emit(
        state.copyWith(
          status: SubscribersStatus.loaded,
          hasAccessEvent: hasAccess,
          gatewayFollowList: followList,
          directSubscribers: directSubscribers,
          payments: payments,
          subscriberSummaries: summaries,
          relayRows: rows,
          allowedRelaysList: delegationList,
        ),
      );

      // Check membership for any relays whose info is already available,
      // then re-check whenever new relay info arrives for the rest.
      _checkMemberships(rows);
      _relayInfoSub?.cancel();
      _relayInfoSub = relayInfoCubit.stream.listen((relayInfoState) {
        final unchecked = state.relayRows
            .where(
              (r) =>
                  r.memberStatus == RelayMemberStatus.unknown &&
                  relayInfoState.relayInfos.containsKey(r.url),
            )
            .toList();
        if (unchecked.isNotEmpty) _checkMemberships(unchecked);
      });
    } catch (e) {
      lg.e('SubscribersCubit.load: $e');
      emit(
        state.copyWith(
          status: SubscribersStatus.error,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  // ── Membership checks ───────────────────────────────────────────────────────

  Future<void> _checkMemberships(List<RelayRow> rows) async {
    final pubkey = currentSigner?.getPublicKey() ?? '';
    if (pubkey.isEmpty) return;

    for (final row in rows) {
      final info = relayInfoCubit.state.relayInfos[row.url];
      // A failed relay-info fetch is cached (and persisted) as a placeholder
      // with empty nips, so "not premium" here can just mean "fetch failed".
      // The premium relay is known premium — never skip it on that basis.
      final isPremium =
          row.url == yakiProPremiumDefaultRelay ||
          info?.nips.contains('63') == true ||
          info?.nips.contains('43') == true;
      if (!isPremium) continue;

      _updateRelayRow(row.url, RelayMemberStatus.checking, null);

      final isMember = await _isMember(row.url, pubkey);
      _updateRelayRow(
        row.url,
        isMember ? RelayMemberStatus.member : RelayMemberStatus.notMember,
        null,
      );
    }
  }

  /// Rebuilds the row list off a new relay-list, keeping the membership status
  /// already resolved for relays that survived — rebuilding from scratch resets
  /// every other row to "join" until the next load.
  List<RelayRow> _rowsFor(Iterable<String> urls) {
    final byUrl = {for (final r in state.relayRows) r.url: r};
    return urls
        .map(
          (url) =>
              byUrl[url] ??
              RelayRow(
                url: url,
                isDelegated: state.allowedRelaysList.contains(url),
              ),
        )
        .toList();
  }

  Future<void> _pollMembership(String url) async {
    final pubkey = currentSigner?.getPublicKey() ?? '';
    if (pubkey.isEmpty) return;

    _updateRelayRow(url, RelayMemberStatus.checking, null);
    for (var i = 0; i < 3; i++) {
      if (await _isMember(url, pubkey)) {
        _updateRelayRow(url, RelayMemberStatus.member, null);
        return;
      }
      await Future.delayed(const Duration(milliseconds: 1500));
    }
    _updateRelayRow(url, RelayMemberStatus.notMember, null);
  }

  void _updateRelayRow(
    String url,
    RelayMemberStatus? memberStatus,
    bool? isDelegated,
  ) {
    List<RelayRow> apply(List<RelayRow> rows) => rows.map((r) {
      if (r.url != url) return r;
      return r.copyWith(memberStatus: memberStatus, isDelegated: isDelegated);
    }).toList();

    emit(
      state.copyWith(
        relayRows: apply(state.relayRows),
        discoveryRows: apply(state.discoveryRows),
      ),
    );
  }

  // ── Add relay to user list (kind 10002) ─────────────────────────────────────

  Future<bool> addRelay(String relayUrl) async {
    if (currentSigner == null) return false;
    try {
      final existing = Map<String, ReadWriteMarker>.from(
        currentUserRelayList.relays,
      );
      if (existing.containsKey(relayUrl)) return false;
      existing[relayUrl] = ReadWriteMarker.readWrite;

      final updated = await nc.setNip65Relays(
        existing,
        currentUserRelayList.urls.toList(),
        currentSigner!,
        (ok, relay, _) {},
      );
      if (updated != null) {
        currentUserRelayList = updated;
        emit(state.copyWith(relayRows: _rowsFor(updated.urls)));

        // The relay's membership list lags a fresh join, so poll rather than
        // leave the row reading "join" until the next app start.
        unawaited(_pollMembership(relayUrl));
        return true;
      }
      return false;
    } catch (e) {
      lg.e('SubscribersCubit.addRelay: $e');
      return false;
    }
  }

  // ── Remove relay from user list (kind 10002) ────────────────────────────────

  Future<bool> removeRelay(String relayUrl) async {
    if (currentSigner == null) return false;
    try {
      final existing = Map<String, ReadWriteMarker>.from(
        currentUserRelayList.relays,
      );
      if (!existing.containsKey(relayUrl)) return false;
      existing.remove(relayUrl);

      final updated = await nc.setNip65Relays(
        existing,
        currentUserRelayList.urls.toList(),
        currentSigner!,
        (ok, relay, _) {},
      );
      if (updated != null) {
        currentUserRelayList = updated;
        emit(state.copyWith(relayRows: _rowsFor(updated.urls)));
        return true;
      }
      return false;
    } catch (e) {
      lg.e('SubscribersCubit.removeRelay: $e');
      return false;
    }
  }

  // ── Join relay (kind 28934) ─────────────────────────────────────────────────

  Future<bool> joinRelay(String relayUrl, String inviteCode) async {
    if (currentSigner == null) return false;
    try {
      // A discovered relay isn't in the user's list yet, so there is no open
      // socket and the claim would silently go nowhere. Connect first, and let
      // the NIP-42 challenge settle before sending.
      await nc.connect(relayUrl, waitForAuth: true);

      final event = await Event.genEvent(
        kind: EventKind.RELAY_JOIN_REQUEST,
        tags: [
          ['-'],
          ['claim', inviteCode],
        ],
        content: '',
        signer: currentSigner,
      );

      if (event == null) return false;
      return nc.sendEventAsync(
        event: event,
        relays: [relayUrl],
        setProgress: false,
      );
    } catch (e) {
      lg.e('SubscribersCubit.joinRelay: $e');
      return false;
    }
  }

  // ── Allow delegation ────────────────────────────────────────────────────────

  Future<bool> allowDelegation(String relayUrl) async {
    try {
      // Fetch delegation code (kind 28935) from the relay
      final info = relayInfoCubit.state.relayInfos[relayUrl];
      if (info == null) return false;

      final codeEvents = await NostrFunctionsRepository.getEventsAsync(
        pubkeys: [info.pubkey],
        kinds: [EventKind.RELAY_INVITE_REQUEST],
        relays: [relayUrl],
        limit: 1,
        timeout: 10,
      );

      String? accessCode;
      if (codeEvents.isNotEmpty) {
        final claimTag = codeEvents.first.tags.firstWhere(
          (t) => t.length >= 2 && t[0] == 'claim',
          orElse: () => [],
        );
        if (claimTag.isNotEmpty) accessCode = claimTag[1];
      }

      final ok = await HttpFunctionsRepository.yakiProAddAllowedRelays(
        relaysList: currentUserRelayList.urls.toList(),
        delegatedRelay: relayUrl,
        delegatedRelayAccessCode: accessCode,
      );

      if (ok) {
        final updated = [...state.allowedRelaysList, relayUrl];
        _updateRelayRow(relayUrl, null, true);
        emit(state.copyWith(allowedRelaysList: updated));
      }
      return ok;
    } catch (e) {
      lg.e('SubscribersCubit.allowDelegation: $e');
      return false;
    }
  }

  // ── Premium relay onboarding ────────────────────────────────────────────────

  /// Get code → join → delegate, as one chain, driven by the featured card's
  /// Join button. Each step is skipped when already satisfied. Never throws.
  ///
  /// Static because it only touches globals — nothing here needs cubit state.
  ///
  /// Concurrent callers share one run so two setNip65Relays writes can't race
  /// against currentUserRelayList.
  static Future<bool>? _forcedRelayRun;

  static Future<bool> ensureForcedRelay() {
    return _forcedRelayRun ??= _ensureForcedRelay().whenComplete(() {
      _forcedRelayRun = null;
    });
  }

  static Future<bool> _ensureForcedRelay() async {
    const relayUrl = yakiProPremiumDefaultRelay;
    if (currentSigner == null) return false;

    // Joining the premium relay is a paid-subscriber perk: never for a trial.
    // Reads state directly — the only caller is a button tap, long after the
    // session resolves. Re-check that if this is ever called at launch again.
    if (yakiProAuthCubit.state.user?.isActivePaidSub != true) return false;

    try {
      final pubkey = currentSigner!.getPublicKey();

      final latest = await nc.getSingleUserRelayList(
        pubkey,
        forceRefresh: true,
      );
      if (latest == null) {
        lg.e('ensureForcedRelay: relay list unconfirmed, skipping');
        return false;
      }
      currentUserRelayList = latest;

      // 1. Relay must be in the user's kind-10002 list before delegation, since
      // the delegation POST sends the whole list to the backend.
      if (!currentUserRelayList.relays.containsKey(relayUrl)) {
        final existing = Map<String, ReadWriteMarker>.from(
          currentUserRelayList.relays,
        );
        existing[relayUrl] = ReadWriteMarker.readWrite;
        final updated = await nc.setNip65Relays(
          existing,
          currentUserRelayList.urls.toList(),
          currentSigner!,
          (ok, relay, _) {},
        );
        if (updated == null) return false;
        currentUserRelayList = updated;
        await nc.connectNonConnectedRelays(updated.urls.toSet());
      }

      // The delegation code lookup needs info.pubkey, empty on a cold start.
      var info = relayInfoCubit.state.relayInfos[relayUrl];
      if (info == null) {
        await relayInfoCubit.getRelayInfoMetadata([relayUrl]);
        info = relayInfoCubit.state.relayInfos[relayUrl];
      }
      if (info == null) return false;

      // 2. Join only if not already a member.
      if (!await _isMember(relayUrl, pubkey)) {
        final code = await HttpFunctionsRepository.yakiProGetRelayInviteCode();
        if (code == null || code.isEmpty) {
          lg.e('ensureForcedRelay: no invite code for $relayUrl');
          return false;
        }

        final join = Event.withoutSignature(
          kind: EventKind.RELAY_JOIN_REQUEST,
          tags: [
            ['-'],
            ['claim', code],
          ],
          content: '',
          pubkey: pubkey,
        );
        await currentSigner!.sign(join);
        if (join.sig.isEmpty) return false;

        final sent = await nc.sendEventAsync(
          event: join,
          relays: [relayUrl],
          setProgress: false,
        );
        if (!sent) return false;

        // sendEventAsync true means accepted, not that membership landed.
        var joined = false;
        for (var i = 0; i < 3 && !joined; i++) {
          await Future.delayed(const Duration(milliseconds: 1500));
          joined = await _isMember(relayUrl, pubkey);
        }
        if (!joined) {
          lg.e('ensureForcedRelay: join not confirmed for $relayUrl');
          return false;
        }
      }

      // 3. Delegate only if the backend doesn't already have it.
      final allowed = await HttpFunctionsRepository.yakiProGetAllowedRelays();
      final delegated =
          (allowed?['delegation_list'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [];

      if (delegated.contains(relayUrl)) return true;

      final codeEvents = await NostrFunctionsRepository.getEventsAsync(
        pubkeys: [info.pubkey],
        kinds: [EventKind.RELAY_INVITE_REQUEST],
        relays: [relayUrl],
        limit: 1,
        timeout: 10,
      );

      String? accessCode;
      if (codeEvents.isNotEmpty) {
        final claimTag = codeEvents.first.tags.firstWhere(
          (t) => t.length >= 2 && t[0] == 'claim',
          orElse: () => [],
        );
        if (claimTag.isNotEmpty) accessCode = claimTag[1];
      }

      return HttpFunctionsRepository.yakiProAddAllowedRelays(
        relaysList: currentUserRelayList.urls.toList(),
        delegatedRelay: relayUrl,
        delegatedRelayAccessCode: accessCode,
      );
    } catch (e) {
      lg.e('SubscribersCubit.ensureForcedRelay: $e');
      return false;
    }
  }

  static Future<bool> _isMember(String relayUrl, String pubkey) async {
    try {
      final events = await NostrFunctionsRepository.getEventsAsync(
        kinds: [EventKind.RELAY_MEMBERSHIP_LIST],
        relays: [relayUrl],
        timeout: 10,
      );
      if (events.isEmpty) return false;
      events.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return events.first.tags.any(
        (tag) => tag.length >= 2 && tag[0] == 'member' && tag[1] == pubkey,
      );
    } catch (_) {
      return false;
    }
  }

  // ── Fetch discoverable NIP-63 relays ────────────────────────────────────────

  Future<List<String>> fetchDiscoveryRelays() async {
    try {
      final data = await HttpFunctionsRepository.getSpecified(_kNip63RelaysUrl);
      final list = <String>[];
      if (data is List) {
        list.addAll(data.map((e) => e.toString()));
      }
      list.add('wss://team.yakihonne.com');

      // Awaited: the sheet filters on NIP-63, and _checkMemberships skips
      // relays whose info hasn't landed.
      await relayInfoCubit.getRelayInfoMetadata(
        list
            .where((u) => !relayInfoCubit.state.relayInfos.containsKey(u))
            .toList(),
      );

      // The user may already be a member of a relay they haven't added — that
      // decides whether the row offers add or join.
      final rows = list.map((url) => RelayRow(url: url)).toList();
      emit(state.copyWith(discoveryRows: rows));
      unawaited(_checkMemberships(rows));

      return list;
    } catch (e) {
      lg.e('SubscribersCubit.fetchDiscoveryRelays: $e');
      return [];
    }
  }

  // ── Publish gateway access ──────────────────────────────────────────────────

  Future<bool> publishGatewayAccess() async {
    if (currentSigner == null) return false;
    emit(state.copyWith(isPublishing: true));
    try {
      final pubkey = currentSigner!.getPublicKey();
      final aTagValue = '30000:$yakiProGatewayPubkey:$pubkey';
      final relays = _premiumRelays();

      final event = await Event.genEvent(
        kind: _kGatewayAccess,
        tags: [
          ['a', aTagValue],
        ],
        content: '',
        signer: currentSigner,
      );

      if (event == null) {
        emit(state.copyWith(isPublishing: false));
        return false;
      }

      final ok = await nc.sendEventAsync(
        event: event,
        relays: relays,
        setProgress: false,
      );
      emit(state.copyWith(isPublishing: false, hasAccessEvent: ok));
      return ok;
    } catch (e) {
      lg.e('SubscribersCubit.publishGatewayAccess: $e');
      emit(state.copyWith(isPublishing: false));
      return false;
    }
  }

  // ── Add direct subscriber ───────────────────────────────────────────────────

  Future<bool> addDirectSubscriber(String subscriberPubkey) async {
    if (currentSigner == null) return false;
    try {
      final pubkey = currentSigner!.getPublicKey();
      final relays = _premiumRelays();
      final aTagValue = '30000:$yakiProGatewayPubkey:$pubkey';

      final event = Event.withoutSignature(
        kind: _kGatewayAccess,
        tags: [
          ['a', aTagValue],
          ['p', subscriberPubkey],
        ],
        content: '',
        pubkey: pubkey,
      );
      await currentSigner!.sign(event);
      if (event.sig.isEmpty) return false;

      final ok = await nc.sendEventAsync(
        event: event,
        relays: relays,
        setProgress: false,
      );
      if (ok) {
        final newEntry = DirectSubscriber(
          id: event.id,
          pubkey: subscriberPubkey,
        );
        emit(
          state.copyWith(
            directSubscribers: [newEntry, ...state.directSubscribers],
          ),
        );
      }
      return ok;
    } catch (e) {
      lg.e('SubscribersCubit.addDirectSubscriber: $e');
      return false;
    }
  }

  // ── Remove direct subscriber ────────────────────────────────────────────────

  Future<bool> removeDirectSubscriber(String eventId) async {
    if (currentSigner == null) return false;
    try {
      final pubkey = currentSigner!.getPublicKey();
      final relays = _premiumRelays();

      final deletion = Event.withoutSignature(
        kind: EventKind.EVENT_DELETION,
        tags: [
          ['e', eventId],
        ],
        content: '',
        pubkey: pubkey,
      );
      await currentSigner!.sign(deletion);
      if (deletion.sig.isEmpty) return false;

      final ok = await nc.sendEventAsync(
        event: deletion,
        relays: relays,
        setProgress: false,
      );
      if (ok) {
        emit(
          state.copyWith(
            directSubscribers: state.directSubscribers
                .where((s) => s.id != eventId)
                .toList(),
          ),
        );
      }
      return ok;
    } catch (e) {
      lg.e('SubscribersCubit.removeDirectSubscriber: $e');
      return false;
    }
  }

  // ── User search ─────────────────────────────────────────────────────────────

  Future<void> searchUsers(String query) async {
    emit(state.copyWith(searchStatus: SearchStatus.searching));

    try {
      // 1. Contacts matching query, scored and ranked.
      final fromContacts = await metadataCubit
          .searchCacheMetadatasFromContactList(query);
      final scored = orderMetadataByScore(
        metadatas: fromContacts,
        match: query,
      );

      // 2. Broader local cache, deduped against contacts.
      final local = await metadataCubit.searchCacheMetadatas(query);
      final contactKeys = scored.map((m) => m.pubkey).toSet();
      final extra = local.where((m) => !contactKeys.contains(m.pubkey));
      final cached = [
        ...scored,
        ...orderMetadataByScore(metadatas: extra.toList(), match: query),
      ];

      if (cached.isNotEmpty) {
        emit(
          state.copyWith(
            searchStatus: SearchStatus.searching,
            searchResults: cached,
          ),
        );
      }

      // 3. Nostr remote search, merge new results in.
      final remote = await NostrFunctionsRepository.getUserSearch(
        search: query,
        limit: 20,
      );

      final merged = List<Metadata>.from(cached);
      final mergedKeys = merged.map((m) => m.pubkey).toSet();
      for (final m in remote) {
        if (mergedKeys.add(m.pubkey)) {
          merged.add(m);
          metadataCubit.saveMetadata(m);
        }
      }

      emit(
        state.copyWith(
          searchStatus: SearchStatus.done,
          searchResults: orderMetadataByScore(metadatas: merged, match: query),
        ),
      );
    } catch (e) {
      lg.e('SubscribersCubit.searchUsers: $e');
      emit(state.copyWith(searchStatus: SearchStatus.done));
    }
  }

  void clearSearch() {
    emit(state.copyWith(searchStatus: SearchStatus.idle, searchResults: []));
  }

  @override
  Future<void> close() {
    _relayInfoSub?.cancel();
    return super.close();
  }
}
