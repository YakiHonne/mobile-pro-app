import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:nostr_core_enhanced/services/group_relay_service.dart';
import 'package:nostr_core_enhanced/services/groups_list_service.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../models/creator_community.dart';
import '../utils/event_authenticity.dart';
import '../utils/timed_signer.dart';
import '../utils/utils.dart';
import 'nostr_functions_repository.dart';

class RelayCommunities {
  const RelayCommunities(this.communities, {this.isReachable = true});
  const RelayCommunities.unreachable()
    : communities = const [],
      isReachable = false;

  final List<CreatorCommunity> communities;
  final bool isReachable;
}

/// Finds the communities the user manages, straight from their relays.
class CreatorCommunitiesRepository {
  CreatorCommunitiesRepository({
    GroupRelayService? relays,
    GroupsListService? lists,
  }) : _givenLists = lists {
    this.relays =
        relays ??
        GroupRelayService(
          createCore: () => NostrCore(db: nc.db, loadRemoteCache: false),
          signer: () => TimedSigner.of(currentSigner),
          autoSignIn: _signInRelays.contains,
          isOwnRelay: _signInRelays.contains,
        );
  }

  static const _groupsPerRequest = 20;
  static const _moderator = 'moderator';

  late final GroupRelayService relays;
  final Set<String> _signInRelays = {};
  bool _isDisposed = false;

  bool get isDisposed => _isDisposed;

  final GroupsListService? _givenLists;

  late final GroupsListService lists =
      _givenLists ??
      GroupsListService(
        fetch: _fetchList,
        cached: _cachedList,
        save: nc.db.saveEvent,
        publish: (event) => NostrFunctionsRepository.sendEvent(
          event: event,
          setProgress: false,
          relays: {...constantRelays, ...currentUserRelayList.writes}.toList(),
          relyOnUnsentEvents: false,
        ),
      );

  static Future<GroupsListFetchResult> _fetchList(String pubkey) async {
    final result = await GroupsListService.coreFetch(
      nc,
      () => {...constantRelays, ...currentUserRelayList.urls}.toList(),
    )(pubkey);
    return GroupsListFetchResult(
      events: result.events.where(isAuthentic).toList(),
      asked: result.asked,
      answered: result.answered,
    );
  }

  /// Private communities only show themselves to a signed-in member.
  void allowSignIn(String relay) =>
      _signInRelays.add(GroupId.normalizeRelay(relay));

  /// Stays signed in until [dispose]: reconnecting would ask the user's signer
  /// again, and a query alone does not sign in on an open connection.
  ///
  /// False when it was refused, which leaves private communities out.
  Future<bool> _signInIfAllowed(String relay) async {
    if (!_signInRelays.contains(GroupId.normalizeRelay(relay))) return true;
    final group = GroupId('', relay);
    final before = relays.stateOf(relay).auth;
    if (before == GroupAuthStatus.signedIn) return true;
    if (before == GroupAuthStatus.failed) return relays.signIn(group);
    return (await relays.open(group)).auth != GroupAuthStatus.failed;
  }

  /// The user chose to manage a community here, so its relay may ask who they
  /// are. After a refusal this asks again.
  Future<bool> signInToManage(GroupId groupId) {
    allowSignIn(groupId.relay);
    return _signInIfAllowed(groupId.relay);
  }

  /// False when the user still has to allow it, or refused.
  Future<bool> signInIfAllowed(GroupId groupId) async =>
      _signInRelays.contains(groupId.relay) &&
      await _signInIfAllowed(groupId.relay);

  /// Relays can hide what is private without saying why.
  bool isSignInMissing(GroupId groupId) =>
      switch (relays.stateOf(groupId.relay).auth) {
        GroupAuthStatus.needed || GroupAuthStatus.failed => true,
        _ => false,
      };

  Future<GroupsList?> loadGroupsList(String pubkey) async =>
      await lists.load(pubkey) ?? await lists.loadCached(pubkey);

  Future<bool> supportsGroups(String relay) async =>
      (await relays.documentOf(relay))?.supportsGroups ?? false;

  Future<RelayCommunities> managedBy(String pubkey, String relay) async {
    final document = await relays.documentOf(relay);
    if (document == null) return const RelayCommunities.unreachable();
    final self = document.self;
    if (self == null) return const RelayCommunities([]);
    if (_isDisposed) return const RelayCommunities.unreachable();
    final isSignedIn = await _signInIfAllowed(relay);
    if (_isDisposed) return const RelayCommunities.unreachable();

    final result = await relays.queryRelay(relay, [
      Filter(kinds: [EventKind.GROUP_ADMINS], authors: [self], p: [pubkey]),
    ]);
    if (!result.isComplete && result.events.isEmpty) {
      return const RelayCommunities.unreachable();
    }

    final admins = <String, GroupAdmins>{};
    for (final event in result.events) {
      if (!Nip29.isSignedByRelay(event, self)) continue;
      final found = GroupAdmins.fromEvent(event, relay);
      if (found == null) continue;
      final known = admins[found.groupId.id];
      if (known == null || found.createdAt > known.createdAt) {
        admins[found.groupId.id] = found;
      }
    }
    final ids = [
      for (final entry in admins.entries)
        if (isManagedBy(entry.value, pubkey)) entry.key,
    ];
    final details = await detailsOf(relay, ids);
    return RelayCommunities([
      for (final community in details.communities)
        community.withDetails(
          staff: admins[community.groupId.id]?.pubkeys.toSet(),
        ),
    ], isReachable: isSignedIn && result.isComplete && details.isReachable);
  }

  /// Every id is returned, also when the relay says nothing about it.
  Future<RelayCommunities> detailsOf(String relay, List<String> ids) async {
    if (ids.isEmpty) return const RelayCommunities([]);
    final self = (await relays.documentOf(relay))?.self;
    if (self == null) return const RelayCommunities.unreachable();

    final infos = <String, GroupInfo>{};
    final members = <String, GroupMembers>{};
    var isComplete = true;
    for (var i = 0; i < ids.length; i += _groupsPerRequest) {
      if (_isDisposed) return const RelayCommunities.unreachable();
      final result = await relays.queryRelay(relay, [
        Filter(
          kinds: [EventKind.GROUP_METADATA, EventKind.GROUP_MEMBERS],
          authors: [self],
          d: ids.skip(i).take(_groupsPerRequest).toList(),
        ),
      ]);
      isComplete = isComplete && result.isComplete;
      for (final event in result.events) {
        if (!Nip29.isSignedByRelay(event, self)) continue;
        final id = Nip29.groupIdOf(event);
        if (id == null) continue;
        final info = GroupInfo.fromEvent(event, relay);
        if (info != null && info.createdAt >= (infos[id]?.createdAt ?? 0)) {
          infos[id] = info;
        }
        final list = GroupMembers.fromEvent(event, relay);
        if (list != null && list.createdAt >= (members[id]?.createdAt ?? 0)) {
          members[id] = list;
        }
      }
    }
    return RelayCommunities([
      for (final id in ids)
        CreatorCommunity(
          groupId: GroupId(id, relay),
          info: infos[id],
          membersCount: members[id]?.count,
        ),
    ], isReachable: isComplete);
  }

  /// As in YakiHonne: listed without a role counts as admin.
  static bool isManagedBy(GroupAdmins admins, String pubkey) {
    if (!admins.isAdmin(pubkey)) return false;
    final roles = admins.rolesOf(pubkey);
    return roles.isEmpty || roles.any((role) => role != _moderator);
  }

  static Future<Event?> _cachedList(String pubkey) async {
    final events = await nc.db.loadEvents(
      f: Filter(kinds: [EventKind.GROUPS_LIST], authors: [pubkey], limit: 1),
    );
    return events.where(isAuthentic).firstOrNull;
  }

  /// The relay service would open a new connection when used after this.
  Future<void> dispose() {
    _isDisposed = true;
    return relays.dispose();
  }
}
