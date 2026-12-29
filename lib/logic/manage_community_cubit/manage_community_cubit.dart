import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/services/group_relay_service.dart';
import 'package:nostr_core_enhanced/services/groups_list_service.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../models/creator_community.dart';
import '../../models/creator_plans.dart';
import '../../repositories/creator_communities_repository.dart';
import '../../repositories/creator_plans_repository.dart';
import '../../utils/utils.dart';

part 'manage_community_state.dart';

typedef CommunityChanged =
    void Function(
      GroupId groupId, {
      GroupInfo? info,
      int? membersCount,
      Set<String>? staff,
    });

/// Follows YakiHonne's rules. Everything it sends is public and permanent, so
/// each change starts from what the relay says at that moment.
class ManageCommunityCubit extends Cubit<ManageCommunityState> {
  ManageCommunityCubit({
    required CreatorCommunity community,
    required CreatorCommunitiesRepository repository,
    required CreatorPlansRepository plans,
    required this.isForSubscribers,
    required this.knownPlans,
    required this.onChanged,
    required this.onDeleted,
    required this.onPlansPublished,
    List<String> Function(String pubkey, String community)? sharedCodes,
    Future<void> Function(String pubkey, String community, List<String> codes)?
    saveSharedCodes,
    Future<void> Function(String pubkey, String? event)? savePendingPlans,
    this.updateTimeout = const Duration(seconds: 4),
    this.retryDelay = const Duration(seconds: 2),
  }) : groupId = community.groupId,
       _repository = repository,
       _plans = plans,
       _sharedCodes =
           sharedCodes ??
           ((pubkey, community) =>
               localDatabaseRepository.getSharedInviteCodes(pubkey, community)),
       _saveSharedCodes =
           saveSharedCodes ??
           ((pubkey, community, codes) => localDatabaseRepository
               .setSharedInviteCodes(pubkey, community, codes)),
       _savePendingPlans =
           savePendingPlans ??
           ((pubkey, event) =>
               localDatabaseRepository.setPendingPlans(pubkey, event)),
       _account = currentSigner?.getPublicKey(),
       super(ManageCommunityState(info: community.info));

  static const adminRole = 'admin';
  static const _invitesLimit = 100;
  static const _attempts = 3;
  static const _infoKinds = [
    EventKind.GROUP_METADATA,
    EventKind.GROUP_ADMINS,
    EventKind.GROUP_MEMBERS,
  ];

  final GroupId groupId;
  final bool Function() isForSubscribers;

  /// The plans this app already has, null while they could not be loaded.
  final OwnPlans? Function() knownPlans;
  final CommunityChanged onChanged;
  final void Function(GroupId groupId) onDeleted;
  final void Function(CreatorPlans plans) onPlansPublished;
  final Duration updateTimeout;
  final Duration retryDelay;
  final CreatorCommunitiesRepository _repository;
  final CreatorPlansRepository _plans;
  final List<String> Function(String pubkey, String community) _sharedCodes;
  final Future<void> Function(
    String pubkey,
    String community,
    List<String> codes,
  )
  _saveSharedCodes;

  /// Lets the list finish the job when this page or the app is closed.
  final Future<void> Function(String pubkey, String? event) _savePendingPlans;

  /// Another account must never act on what this one opened.
  final String? _account;

  GroupSubscription? _updates;

  /// Signed before the community is deleted, sent after.
  Event? _plansToPublish;

  bool _isDeleteUnanswered = false;
  bool _isAnswerEmpty = false;

  GroupRelayService get _relays => _repository.relays;

  String? get me => _account;

  bool get _isActive =>
      !_repository.isDisposed &&
      _account != null &&
      currentSigner?.getPublicKey() == _account;

  /// Joining follows the subscription, so who can join is not changed here.
  bool get isAccessLocked =>
      isForSubscribers() || state.info?.type == CommunityType.subscribers;

  Future<void> load() async {
    if (isClosed) return;
    emit(state.copyWith(status: ManageStatus.loading));
    final failure = await _refresh();
    if (isClosed) return;
    emit(
      state.copyWith(
        status: failure == null && state.info != null && state.admins != null
            ? ManageStatus.ready
            : ManageStatus.failed,
      ),
    );
    if (failure == null && _isActive) {
      _updates ??= _relays.subscribe(groupId, [
        Filter(kinds: _infoKinds),
      ], onEvent: _apply);
    }
  }

  /// Null when what the relay says now is known.
  Future<ManageResult?> _refresh() async {
    if (!_isActive) return ManageResult.notAllowed;
    if (!await _repository.signInToManage(groupId)) {
      return ManageResult.signInNeeded;
    }
    if (isClosed || !_isActive) return ManageResult.notAllowed;
    final latest = await _relays.query(groupId, [Filter(kinds: _infoKinds)]);
    if (isClosed || !_isActive) return ManageResult.notAllowed;
    if (latest.isLocked) return ManageResult.signInNeeded;
    if (!latest.isComplete) return ManageResult.noAnswer;
    _isAnswerEmpty = latest.events.isEmpty && _wouldShowIfThere;
    latest.events.forEach(_apply);
    return null;
  }

  void _apply(Event event) {
    if (isClosed) return;
    final relay = groupId.relay;
    switch (event.kind) {
      case EventKind.GROUP_METADATA:
        final info = GroupInfo.fromEvent(event, relay);
        if (info == null || info.createdAt < (state.info?.createdAt ?? 0)) {
          return;
        }
        emit(state.copyWith(info: info));
        onChanged(groupId, info: info);
      case EventKind.GROUP_ADMINS:
        final admins = GroupAdmins.fromEvent(event, relay);
        if (admins == null ||
            admins.createdAt < (state.admins?.createdAt ?? 0)) {
          return;
        }
        emit(state.copyWith(admins: admins));
        onChanged(groupId, staff: admins.pubkeys.toSet());
      case EventKind.GROUP_MEMBERS:
        final members = GroupMembers.fromEvent(event, relay);
        if (members == null ||
            members.createdAt < (state.members?.createdAt ?? 0)) {
          return;
        }
        emit(state.copyWith(members: members));
        onChanged(groupId, membersCount: members.count);
    }
  }

  void setName(String value) => _editInfo(name: value);

  void setAbout(String value) => _editInfo(about: value);

  void setPicture(String value) => _editInfo(picture: value);

  void setBanner(String value) => _editInfo(banner: value);

  void _editInfo({
    String? name,
    String? about,
    String? picture,
    String? banner,
  }) {
    if (isClosed) return;
    emit(
      state.copyWith(
        infoEdits: state.infoEdits.copyWith(
          name: name,
          about: about,
          picture: picture,
          banner: banner,
        ),
      ),
    );
  }

  void setInviteOnly({required bool isInviteOnly}) => emit(
    state.copyWith(
      accessEdits: CommunityAccessEdits(
        isInviteOnly: isInviteOnly,
        posts: state.accessEdits.posts,
      ),
    ),
  );

  void setPost(CommunityPostType type, {required bool isAllowed}) => emit(
    state.copyWith(
      accessEdits: CommunityAccessEdits(
        isInviteOnly: state.accessEdits.isInviteOnly,
        posts: {...state.accessEdits.posts, type: isAllowed},
      ),
    ),
  );

  Future<ManageResult> saveInfo() => _run(ManageTask.info, () async {
    final edits = state.infoEdits;
    final result = await _edit((info) => _metadata(info, edits: edits));
    if (result == ManageResult.done && !isClosed) {
      emit(state.copyWith(infoEdits: state.infoEdits.without(edits)));
    }
    return result;
  });

  Future<ManageResult> saveAccess({bool isPublicConfirmed = false}) =>
      _run(ManageTask.access, () async {
        final edits = state.accessEdits;
        final failure = await _refreshToChange();
        if (failure != null) return failure;
        // It could be in the subscription, which must never become public here.
        if (edits.isInviteOnly == false && knownPlans() == null) {
          return ManageResult.notLoaded;
        }
        if (edits.isInviteOnly == false &&
            !isAccessLocked &&
            state.info!.isPrivate &&
            !isPublicConfirmed) {
          return ManageResult.confirmPublic;
        }
        final result = await _sendMetadata(
          (info) => _metadata(info, access: edits),
        );
        if (result == ManageResult.done && !isClosed) {
          emit(state.copyWith(accessEdits: state.accessEdits.without(edits)));
        }
        return result;
      });

  /// Keeps everything of the community that was not changed.
  GroupEventTemplate _metadata(
    GroupInfo info, {
    CommunityInfoEdits edits = const CommunityInfoEdits(),
    CommunityAccessEdits access = const CommunityAccessEdits(),
  }) {
    final isInviteOnly = access.isInviteOnly;
    final changesAccess =
        isInviteOnly != null &&
        !isAccessLocked &&
        isInviteOnly != (info.type != CommunityType.public);
    return Nip29Builder.editMetadata(
      info.groupId,
      name: edits.name?.trim() ?? info.name,
      about: edits.about?.trim() ?? info.about,
      picture: edits.picture ?? info.picture,
      banner: edits.banner ?? info.banner,
      isPrivate: !changesAccess && info.isPrivate,
      isRestricted: changesAccess ? isInviteOnly : info.isRestricted,
      isClosed: changesAccess ? isInviteOnly : info.isClosed,
      isHidden: info.isHidden,
      supportedKinds: _kindsAfter(info, access.posts),
      keepTags: info.event?.tags ?? const [],
      tracker: _relays.tracker,
    );
  }

  static List<int>? _kindsAfter(
    GroupInfo info,
    Map<CommunityPostType, bool> posts,
  ) {
    final changes = posts.entries.where(
      (e) => e.key.isAllowedBy(info) != e.value,
    );
    if (changes.isEmpty) return info.supportedKinds;
    final kinds = {...info.supportedKinds ?? Nip29.defaultContentKinds};
    for (final change in changes) {
      change.value
          ? kinds.addAll(change.key.kinds)
          : kinds.removeAll(change.key.kinds);
    }
    return kinds.toList();
  }

  Future<ManageResult?> _refreshToChange() async {
    final failure = await _refresh();
    if (failure != null) return failure;
    if (!state.isModerator(me)) return ManageResult.notAllowed;
    return state.info?.event == null ? ManageResult.noAnswer : null;
  }

  Future<ManageResult> _edit(
    GroupEventTemplate Function(GroupInfo info) template,
  ) async => await _refreshToChange() ?? await _sendMetadata(template);

  Future<ManageResult> _sendMetadata(
    GroupEventTemplate Function(GroupInfo info) template,
  ) {
    final info = state.info!;
    return _send(
      template(info),
      isApplied: (state) => state.info?.event?.id != info.event?.id,
    );
  }

  Future<ManageResult> addMember(String pubkey) =>
      _run(ManageTask.addMember, () async {
        final failure = await _refresh();
        if (failure != null) return failure;
        final admins = state.admins;
        if (admins == null || !state.isModerator(me)) {
          return ManageResult.notAllowed;
        }
        if (state.isListed(pubkey)) return ManageResult.alreadyMember;
        return _send(
          Nip29Builder.addMembers(
            groupId,
            [pubkey],
            admins: admins,
            tracker: _relays.tracker,
          ),
          alreadyDone: 'members already',
          isApplied: (state) => state.members == null || state.isListed(pubkey),
        );
      });

  /// Null takes the role away.
  Future<ManageResult> setRole(String pubkey, String? role) => _run(
    ManageTask.member,
    target: pubkey,
    () async {
      final failure = await _refresh();
      if (failure != null) return failure;
      if (!state.canSetRoles(me, pubkey)) return ManageResult.notAllowed;
      final roles = [?role];
      return _send(
        Nip29Builder.setRoles(groupId, pubkey, roles, tracker: _relays.tracker),
        isApplied: (state) =>
            state.rolesOf(pubkey).join(',') == roles.join(',') &&
            state.isModerator(pubkey) == roles.isNotEmpty,
      );
    },
  );

  Future<ManageResult> removeMember(String pubkey) =>
      _run(ManageTask.member, target: pubkey, () async {
        final failure = await _refresh();
        if (failure != null) return failure;
        if (!state.canRemove(me, pubkey)) return ManageResult.notAllowed;
        return _send(
          Nip29Builder.removeUsers(groupId, [pubkey], tracker: _relays.tracker),
          alreadyDone: 'left already',
          isApplied: (state) => !state.isListed(pubkey),
        );
      });

  Future<void> loadInvites() async {
    if (isClosed) return;
    if (state.invites.isEmpty) {
      emit(state.copyWith(invitesStatus: ManageStatus.loading));
    }
    final loaded = await _queryInvites();
    if (isClosed) return;
    emit(
      loaded == null
          ? state.copyWith(
              invitesStatus: state.invites.isEmpty
                  ? ManageStatus.failed
                  : ManageStatus.ready,
            )
          : state.copyWith(
              invites: _merged(loaded, state.invites),
              invitesStatus: ManageStatus.ready,
            ),
    );
  }

  Future<List<CommunityInvite>?> _queryInvites() async {
    if (!_isActive ||
        !await _repository.signInToManage(groupId) ||
        !_isActive) {
      return null;
    }
    final result = await _relays.query(groupId, [
      Filter(kinds: [EventKind.GROUP_CREATE_INVITE], limit: _invitesLimit),
    ]);
    if (!result.isComplete) return null;
    final shared = _sharedCodes(_account!, '$groupId').toSet();
    return [
      for (final event in result.events)
        for (final tag in event.tags)
          if (tag.length > 1 && tag[0] == 'code' && tag[1].isNotEmpty)
            CommunityInvite(
              code: tag[1],
              createdAt: event.createdAt,
              isShared: shared.contains(tag[1]),
            ),
    ];
  }

  static List<CommunityInvite> _merged(
    List<CommunityInvite> first,
    List<CommunityInvite> second,
  ) {
    final codes = <String>{};
    return [...first, ...second].where((i) => codes.add(i.code)).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  /// One code per link. The link is null unless the result is done.
  Future<({ManageResult result, String? link})> createInvite() async {
    String? link;
    final result = await _run(ManageTask.invite, () async {
      final failure = await _refreshToChange();
      if (failure != null) return failure;
      final code = generate64RandomHexChars().substring(0, 16);
      final invite = CommunityInvite(
        code: code,
        createdAt: currentUnixTimestampSeconds(),
        isShared: true,
      );
      link = await linkOf(invite);
      if (link == null) return ManageResult.noAnswer;
      if (!_isActive) return ManageResult.notAllowed;
      final sent = await _relays.send(
        Nip29Builder.createInvites(groupId, [code], tracker: _relays.tracker),
      );
      final result = _resultOf(sent);
      // Without an answer the relay may still have taken it.
      if (sent.isAccepted || result == ManageResult.noAnswer) {
        await _saveSharedCodes(_account!, '$groupId', [
          ..._sharedCodes(_account, '$groupId'),
          code,
        ]);
      }
      if (sent.isAccepted && !isClosed) {
        emit(
          state.copyWith(
            invites: _merged([invite], state.invites),
            invitesStatus: ManageStatus.ready,
          ),
        );
      }
      return result;
    });
    return (result: result, link: result == ManageResult.done ? link : null);
  }

  Future<String?> linkOf(CommunityInvite invite) async {
    if (_repository.isDisposed) return null;
    final relayKey = (await _relays.documentOf(groupId.relay))?.self;
    return relayKey == null
        ? null
        : communityLink(groupId, relayKey, inviteCode: invite.code);
  }

  /// The subscription is signed first: once the community is gone, a signer
  /// that says no would leave it in the subscription for good.
  Future<ManageResult> deleteCommunity() => _run(ManageTask.delete, () async {
    final failure = await _refresh();
    if (failure != null) return failure;
    if (!state.isAdmin(me)) return ManageResult.notAllowed;

    final plans = await _plans.load(_account!);
    if (!plans.isKnown) return ManageResult.plansUnknown;
    final current = plans.plans;
    final known = knownPlans()?.plans;
    if (known != null &&
        (current == null || current.event.createdAt < known.event.createdAt)) {
      return ManageResult.plansUnknown;
    }
    Event? changedPlans;
    if (current != null && current.communities.contains(groupId)) {
      changedPlans = await _signPlansWithout(current);
      if (changedPlans == null) return ManageResult.notSigned;
    }
    if (isClosed || !_isActive) return ManageResult.notAllowed;

    // From here on it goes on when the page is closed.
    final signer = currentSigner!;
    final isGoneAlready = _isDeleteUnanswered && _isAnswerEmpty;
    if (!isGoneAlready) {
      final sent = await _relays.send(
        Nip29Builder.deleteGroup(groupId, tracker: _relays.tracker),
      );
      _isDeleteUnanswered = sent.status == GroupSendStatus.timeout;
      if (!sent.isAccepted && !await _isGoneAfter(sent)) {
        return _resultOf(sent);
      }
    }

    _plansToPublish = changedPlans;
    if (changedPlans != null) {
      await _savePendingPlans(_account, jsonEncode(changedPlans.toJson()));
    }
    onDeleted(groupId);
    unawaited(_removeFromList(signer));
    return _publishPlans();
  });

  /// After [ManageResult.stillInPlans].
  Future<ManageResult> finishDeleting() =>
      _run(ManageTask.delete, _publishPlans);

  Future<Event?> _signPlansWithout(CreatorPlans current) async {
    final signer = currentSigner;
    if (!_isActive || signer == null) return null;
    try {
      final event = CreatorPlans.replacing(
        current,
        creator: _account!,
        tags: current.tagsWithoutCommunity(groupId),
        now: currentUnixTimestampSeconds(),
      );
      await signer.sign(event);
      return event.sig.isEmpty ? null : event;
    } catch (e) {
      lg.i('ManageCommunityCubit.signPlans: ${e.runtimeType}');
      return null;
    }
  }

  Future<ManageResult> _publishPlans() async {
    final event = _plansToPublish;
    if (event == null) return ManageResult.done;
    for (var attempt = 1; attempt <= _attempts; attempt++) {
      if (attempt > 1) await Future<void>.delayed(retryDelay);
      if (await _tryPublish(event)) {
        _plansToPublish = null;
        await _savePendingPlans(_account!, null);
        onPlansPublished(CreatorPlans(event));
        return ManageResult.done;
      }
    }
    return ManageResult.stillInPlans;
  }

  Future<bool> _tryPublish(Event event) async {
    try {
      return await _plans.publish(event);
    } catch (e) {
      lg.i('ManageCommunityCubit.publishPlans: ${e.runtimeType}');
      return false;
    }
  }

  /// A relay that deleted the community may not have said so in time.
  Future<bool> _isGoneAfter(GroupSendResult sent) async {
    if (sent.status != GroupSendStatus.timeout || !_isActive) return false;
    final left = await _relays.query(groupId, [Filter(kinds: _infoKinds)]);
    return left.isComplete && left.events.isEmpty && _wouldShowIfThere;
  }

  /// Relays also answer with nothing when a community is only for people who
  /// signed in.
  bool get _wouldShowIfThere {
    final info = state.info;
    if (info == null || info.isHidden) return false;
    return switch (_relays.stateOf(groupId.relay).auth) {
      GroupAuthStatus.signedIn => true,
      GroupAuthStatus.none => !info.isPrivate,
      _ => false,
    };
  }

  Future<void> _removeFromList(EventSigner signer) async {
    try {
      for (var attempt = 1; attempt <= _attempts; attempt++) {
        if (attempt > 1) await Future<void>.delayed(retryDelay);
        final result = await _repository.lists.edit(
          signer,
          (list) => list.removeGroup(groupId, removeUnusedRelay: true),
        );
        if (result.isSuccess) return;
        lg.i('ManageCommunityCubit.removeFromList: ${result.status.name}');
        if (result.status == GroupsListEditStatus.signFailed) return;
      }
    } catch (e) {
      lg.i('ManageCommunityCubit.removeFromList: ${e.runtimeType}');
    }
  }

  Future<ManageResult> _run(
    ManageTask task,
    Future<ManageResult> Function() action, {
    String? target,
  }) async {
    if (isClosed || state.isBusy) return ManageResult.notAllowed;
    emit(state.withTask(task, target));
    try {
      return await action();
    } finally {
      if (!isClosed) emit(state.withTask(null));
    }
  }

  Future<ManageResult> _send(
    GroupEventTemplate template, {
    required bool Function(ManageCommunityState state) isApplied,
    String? alreadyDone,
  }) async {
    if (!_isActive) return ManageResult.notAllowed;
    final sent = await _relays.send(template);
    final isDone =
        sent.isAccepted ||
        (alreadyDone != null &&
            sent.message.toLowerCase().contains(alreadyDone));
    if (!isDone) return _resultOf(sent);
    await _waitUntil(isApplied);
    return ManageResult.done;
  }

  Future<void> _waitUntil(
    bool Function(ManageCommunityState state) isApplied,
  ) async {
    if (isClosed || isApplied(state)) return;
    try {
      await stream.firstWhere(isApplied).timeout(updateTimeout);
    } on TimeoutException {
      await _refresh();
    } on StateError {
      return;
    }
  }

  static ManageResult _resultOf(GroupSendResult result) =>
      switch (result.status) {
        GroupSendStatus.accepted => ManageResult.done,
        GroupSendStatus.signFailed => ManageResult.notSigned,
        GroupSendStatus.refused =>
          result.refusal?.code == GroupRefusalCode.authRequired
              ? ManageResult.signInNeeded
              : ManageResult.refused,
        _ => ManageResult.noAnswer,
      };

  @override
  Future<void> close() {
    _updates?.cancel();
    return super.close();
  }
}
