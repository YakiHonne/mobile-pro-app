import 'dart:async';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/services/group_relay_service.dart';
import 'package:nostr_core_enhanced/services/groups_list_service.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../models/creator_community.dart';
import '../../models/creator_plans.dart';
import '../../repositories/community_invite_codes.dart';
import '../../repositories/creator_communities_api.dart';
import '../../repositories/creator_communities_repository.dart';
import '../../repositories/creator_plans_editor.dart';
import '../../repositories/creator_plans_repository.dart';
import '../../utils/utils.dart';

part 'create_community_state.dart';

enum _Membership { listed, notListed, noList, locked, noAnswer }

/// Follows YakiHonne's four steps. Everything it sends is public and
/// permanent, so a finished part is never sent twice.
class CreateCommunityCubit extends Cubit<CreateCommunityState> {
  CreateCommunityCubit({
    required CreatorCommunitiesRepository repository,
    required CreatorPlansRepository plans,
    required CreatorCommunitiesApi api,
    required this.knownPlans,
    required this.onPlansPublished,
    required this.onCreated,
    required this.onLeftUnfinished,
    this.premiumRelay = yakiProPremiumDefaultRelay,
    this.otherRelays = const [pyramidRelay],
    bool? Function()? hasPaidPlan,
    Future<void> Function(String pubkey, String? event)? savePendingPlans,
    this.retryDelay = const Duration(seconds: 2),
    this.apiTimeout = const Duration(seconds: 45),
  }) : _repository = repository,
       _plans = plans,
       _api = api,
       _hasPaidPlan =
           hasPaidPlan ?? (() => yakiProAuthCubit.state.user?.isActivePaidSub),
       _savePendingPlans =
           savePendingPlans ??
           ((pubkey, event) =>
               localDatabaseRepository.setPendingPlans(pubkey, event)),
       _account = currentSigner?.getPublicKey(),
       super(const CreateCommunityState());

  static const pyramidRelay = 'wss://pyramid.fiatjaf.com';
  static const _relayMembersKind = 13534;
  static const _idLength = 16;
  static const _idCharacters =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  static const _attempts = 3;

  final CreatorCommunitiesRepository _repository;
  final CreatorPlansRepository _plans;
  final CreatorCommunitiesApi _api;
  final _codes = CommunityInviteCodes();

  /// The plans this app already has, null while they could not be loaded.
  final OwnPlans? Function() knownPlans;
  final void Function(CreatorPlans plans) onPlansPublished;
  final void Function(CreatorCommunity community) onCreated;
  final void Function() onLeftUnfinished;

  /// Together the relays that work with subscriptions.
  final String premiumRelay;
  final List<String> otherRelays;

  /// Null while it is not known.
  final bool? Function() _hasPaidPlan;
  final Future<void> Function(String pubkey, String? event) _savePendingPlans;
  final Duration retryDelay;

  /// Logging in again can wait for a signer that never answers.
  final Duration apiTimeout;

  /// Another account must never act on what this one opened.
  final String? _account;

  String? _pickedRelay;
  bool _isLoadingPlans = false;
  bool _isInPlans = false;

  /// The relay's list can take a while to show it.
  bool _hasJoined = false;

  /// Sent without an answer, so the relay may have made it.
  bool _mayExist = false;
  bool _isKnownPrivate = false;

  /// Our API gets the very event the relay accepted, without a new signature.
  Event? _codesEvent;

  late final _plansEditor = CreatorPlansEditor(
    plans: _plans,
    account: _account!,
    isActive: () => _isActive,
    knownPlans: knownPlans,
    savePending: _savePendingPlans,
    retryDelay: retryDelay,
  );

  GroupRelayService get _relays => _repository.relays;

  bool get _isActive =>
      !isClosed &&
      !_repository.isDisposed &&
      _account != null &&
      currentSigner?.getPublicKey() == _account;

  static String newId([math.Random? random]) {
    final source = random ?? math.Random.secure();
    return List.generate(
      _idLength,
      (_) => _idCharacters[source.nextInt(_idCharacters.length)],
    ).join();
  }

  Future<void> load() => Future.wait([loadPlans(), _loadRelays()]);

  Future<void> _loadRelays() async {
    final account = _account;
    if (account == null) return;
    final known = _addRelays([premiumRelay, ...otherRelays]);
    Future<void> addFromList() async {
      try {
        final list = await _repository.loadGroupsList(account);
        if (!_isActive || list == null) return;
        final added = _addRelays([
          ...list.groupRelays,
          ...list.relays,
        ], fromCommunities: list.groupRelays.toSet());
        await Future.wait(added.map(checkRelay));
      } catch (e) {
        lg.i('CreateCommunityCubit.loadRelays: ${e.runtimeType}');
      }
    }

    await Future.wait([...known.map(checkRelay), addFromList()]);
  }

  /// Returns the relays that were not listed yet.
  List<String> _addRelays(
    List<String> relays, {
    Set<String> fromCommunities = const {},
  }) {
    final premium = GroupId.normalizeRelay(premiumRelay);
    final forSubscriptions = {
      premium,
      ...otherRelays.map(GroupId.normalizeRelay),
    };
    final listed = state.relays.map((r) => r.relay).toSet();
    final added = relays
        .map(GroupId.normalizeRelay)
        .where((r) => Relay.clean(r) != null && !listed.contains(r))
        .toSet()
        .toList();
    emit(
      state.copyWith(
        relays: [
          for (final option in state.relays)
            option.copyWith(
              isFromCommunity: fromCommunities.contains(option.relay),
            ),
          for (final relay in added)
            CreateRelayOption(
              relay: relay,
              isPremium: relay == premium,
              isFromCommunity: fromCommunities.contains(relay),
              worksWithSubscriptions: forSubscriptions.contains(relay),
            ),
        ],
      ),
    );
    return added;
  }

  Future<void> checkRelay(String relay) async {
    if (!_isActive) return;
    _updateRelay(relay, CreateRelayAccess.checking);
    var access = CreateRelayAccess.unreachable;
    var needsToJoin = false;
    bool? supportsSignIn;
    try {
      final document = await _relays.documentOf(relay);
      supportsSignIn = document?.supportsAuth;
      if (document != null && _isActive) {
        if (document.supportsGroups) {
          // A slow list must not make another relay the first choice.
          if (_planIncludes(relay)) {
            access = CreateRelayAccess.allowed;
            _updateRelay(relay, access, supportsSignIn: supportsSignIn);
          }
          final membership = await _membershipOn(relay);
          access = _accessOf(relay, membership);
          needsToJoin =
              membership == _Membership.notListed && _planIncludes(relay);
        } else {
          access = CreateRelayAccess.noGroups;
        }
      }
    } catch (e) {
      lg.i('CreateCommunityCubit.checkRelay: ${e.runtimeType}');
    }
    if (_isActive) {
      _updateRelay(
        relay,
        access,
        supportsSignIn: supportsSignIn,
        needsToJoin: needsToJoin,
      );
    }
  }

  void _updateRelay(
    String relay,
    CreateRelayAccess access, {
    bool? supportsSignIn,
    bool? needsToJoin,
  }) {
    emit(
      state.copyWith(
        relays: [
          for (final option in state.relays)
            option.relay == relay
                ? option.copyWith(
                    access: access,
                    supportsSignIn: supportsSignIn,
                    needsToJoin: needsToJoin,
                  )
                : option,
        ],
      ),
    );
    _selectRelay();
  }

  bool _isPremium(String relay) =>
      relay == GroupId.normalizeRelay(premiumRelay);

  bool _planIncludes(String relay) =>
      _isPremium(relay) && (_hasPaidPlan() ?? false);

  Future<_Membership> _membershipOn(String relay) async {
    final document = await _relays.documentOf(relay);
    final result = await _relays.queryRelay(relay, [
      Filter(kinds: [_relayMembersKind], limit: 1),
    ]);
    final members = result.events
        .where((e) => e.kind == _relayMembersKind && e.pubkey == document?.self)
        .firstOrNull;
    if (members == null) {
      if (result.isLocked) return _Membership.locked;
      return result.isComplete && document != null
          ? _Membership.noList
          : _Membership.noAnswer;
    }
    final isListed = members.tags.any(
      (t) =>
          t.length > 1 && (t[0] == 'member' || t[0] == 'p') && t[1] == _account,
    );
    return isListed ? _Membership.listed : _Membership.notListed;
  }

  CreateRelayAccess _accessOf(String relay, _Membership membership) {
    if (membership == _Membership.listed || _planIncludes(relay)) {
      return CreateRelayAccess.allowed;
    }
    final isPremium = _isPremium(relay);
    // An unknown plan must not lock a paying creator out.
    if (isPremium && _hasPaidPlan() != null) return CreateRelayAccess.needsPlan;
    return membership != _Membership.notListed || isPremium
        ? CreateRelayAccess.asksOnCreate
        : CreateRelayAccess.needsInvite;
  }

  /// The user's choice, or else the first relay that can be used.
  void _selectRelay() {
    if (state.hasStarted) return;
    final usable = [
      for (final option in state.relayOptions)
        if (option.canSelect) option.relay,
    ];
    emit(
      state.copyWith(
        selectedRelay: () =>
            usable.contains(_pickedRelay) ? _pickedRelay : usable.firstOrNull,
      ),
    );
  }

  void selectRelay(String relay) {
    if (state.hasStarted) return;
    _pickedRelay = relay;
    _selectRelay();
  }

  Future<void> loadPlans() async {
    if (_isLoadingPlans || !_isActive) return;
    _isLoadingPlans = true;
    emit(state.copyWith(plansStatus: () => null));
    final plans = await _plansEditor.current();
    _isLoadingPlans = false;
    if (!_isActive) return;
    emit(state.copyWith(plansStatus: () => _statusOf(plans)));
  }

  /// Plans without a price are plans nobody can subscribe to.
  static OwnPlansStatus _statusOf(OwnPlans own) =>
      own.plans != null && !own.plans!.hasAnyPrice
      ? OwnPlansStatus.none
      : own.status;

  void setName(String value) => _setBasics(name: value);

  void setAbout(String value) => _setBasics(about: value);

  void setPicture(String value) => _setBasics(picture: value);

  void setBanner(String value) => _setBasics(banner: value);

  void _setBasics({
    String? name,
    String? about,
    String? picture,
    String? banner,
  }) {
    if (isClosed) return;
    final basics = state.basics;
    emit(
      state.copyWith(
        basics: (
          name: name ?? basics.name,
          about: about ?? basics.about,
          picture: picture ?? basics.picture,
          banner: banner ?? basics.banner,
        ),
      ),
    );
  }

  /// A picture that is still on its way would be left out.
  void setUploading({required bool isUploading}) {
    if (!isClosed) emit(state.copyWith(isUploading: isUploading));
  }

  void setInviteOnly({required bool isInviteOnly}) =>
      _setAccess(isInviteOnly: isInviteOnly, isForSubscribers: false);

  void setForSubscribers() {
    if (state.plansStatus == OwnPlansStatus.loaded) {
      _setAccess(isInviteOnly: false, isForSubscribers: true);
    }
  }

  void _setAccess({
    required bool isInviteOnly,
    required bool isForSubscribers,
  }) {
    if (state.hasStarted) return;
    emit(
      state.copyWith(
        isInviteOnly: isInviteOnly,
        isForSubscribers: isForSubscribers,
      ),
    );
    _selectRelay();
  }

  void next() {
    if (!state.canGoOn || state.step == CreateCommunityStep.review) return;
    // A slower relay must not take its place on the review.
    if (state.step == CreateCommunityStep.relay) {
      _pickedRelay = state.selectedRelay;
    }
    emit(
      state.copyWith(step: CreateCommunityStep.values[state.step.index + 1]),
    );
    if (state.step == CreateCommunityStep.relay && !state.hasStarted) {
      for (final option in state.relays) {
        if (option.access == CreateRelayAccess.unreachable) {
          unawaited(checkRelay(option.relay));
        }
      }
    }
  }

  void back() {
    if (state.isCreating || state.step == CreateCommunityStep.basics) return;
    emit(
      state.copyWith(step: CreateCommunityStep.values[state.step.index - 1]),
    );
  }

  /// After [CreateCommunityResult.signInNeeded], when the user agreed.
  Future<bool> signIn() async {
    final relay = state.groupId?.relay ?? state.selectedRelay;
    if (!_isActive || state.isCreating || relay == null) return false;
    emit(state.copyWith(isCreating: true));
    try {
      final isSignedIn = await _repository.signInToManage(GroupId('', relay));
      return isSignedIn && _isActive;
    } finally {
      if (!isClosed) emit(state.copyWith(isCreating: false));
    }
  }

  Future<CreateCommunityResult> create() async {
    final relay = state.selectedRelay;
    if (isClosed ||
        state.isCreating ||
        state.community != null ||
        state.step != CreateCommunityStep.review ||
        !state.canGoOn ||
        relay == null) {
      return CreateCommunityResult.stopped;
    }

    final groupId = state.groupId ?? GroupId(newId(), relay);
    emit(state.copyWith(isCreating: true, groupId: () => groupId));

    var result = CreateCommunityResult.stopped;
    try {
      result = await _create(groupId);
    } catch (e) {
      lg.i('CreateCommunityCubit.create: ${e.runtimeType}');
    }
    if (isClosed) return result;

    // When nothing was made, another relay can be chosen.
    final isKept = _isSigned(CreateCommunityPart.group) || _mayExist;
    emit(
      state.copyWith(isCreating: false, groupId: isKept ? null : () => null),
    );
    return result;
  }

  Future<CreateCommunityResult> _create(GroupId groupId) async {
    final parts = [
      () => _joinRelay(groupId),
      () => _makeGroup(groupId),
      () => _sendInfo(groupId),
      () => _addToList(groupId),
      if (state.isForSubscribers) ...[
        () => _checkPrivate(groupId),
        () => _addToPlans(groupId),
        () => _sendCodes(groupId),
        () => _shareCodes(groupId),
      ],
    ];
    for (final part in parts) {
      if (!_isActive) return CreateCommunityResult.notSigned;
      final failure = await part();
      if (failure != null) return failure;
    }
    if (!_isActive) return CreateCommunityResult.notSigned;
    final community = await _describe(groupId);
    if (isClosed) return CreateCommunityResult.stopped;
    emit(state.copyWith(community: community));
    onCreated(community);
    return CreateCommunityResult.created;
  }

  bool _isSigned(CreateCommunityPart part) => state.signed.contains(part);

  void _setSigned(CreateCommunityPart part) {
    if (!isClosed) emit(state.copyWith(signed: {...state.signed, part}));
  }

  /// A paid plan includes the premium relay, but only its members can create.
  Future<CreateCommunityResult?> _joinRelay(GroupId groupId) async {
    final relay = groupId.relay;
    if (_hasJoined ||
        _isSigned(CreateCommunityPart.group) ||
        !_planIncludes(relay)) {
      return null;
    }
    // Asked again: an earlier request may have worked without an answer.
    final membership = await _membershipOn(relay);
    if (!_isActive) return CreateCommunityResult.notSigned;
    switch (membership) {
      case _Membership.locked:
        return CreateCommunityResult.signInNeeded;
      case _Membership.noAnswer:
        return CreateCommunityResult.stopped;
      case _Membership.listed:
        _setNeedsToJoin(relay, isNeeded: false);
        return null;
      case _Membership.noList:
        return null;
      case _Membership.notListed:
        _setNeedsToJoin(relay, isNeeded: true);
    }
    // The request would be signed in vain.
    if (_repository.isSignInMissing(groupId) &&
        !await _repository.signInIfAllowed(groupId)) {
      return CreateCommunityResult.signInNeeded;
    }

    String? code;
    try {
      code = await _api.premiumRelayCode().timeout(apiTimeout);
    } catch (e) {
      lg.i('CreateCommunityCubit.joinRelay: ${e.runtimeType}');
    }
    if (!_isActive) return CreateCommunityResult.notSigned;
    if (code == null || code.isEmpty) return CreateCommunityResult.notJoined;

    final sent = await _relays.send(
      GroupEventTemplate(
        groupId: groupId,
        kind: EventKind.RELAY_JOIN_REQUEST,
        tags: [
          ['-'],
          ['claim', code],
        ],
      ),
    );
    if (!sent.isAccepted) {
      final failure = _failureOf(sent);
      return failure == CreateCommunityResult.refused
          ? CreateCommunityResult.notJoined
          : failure;
    }
    _hasJoined = true;
    if (!isClosed) _setNeedsToJoin(relay, isNeeded: false);
    for (var attempt = 1; attempt <= _attempts; attempt++) {
      if (attempt > 1) await Future<void>.delayed(retryDelay);
      if (!_isActive) return CreateCommunityResult.notSigned;
      if (await _membershipOn(relay) == _Membership.listed) break;
    }
    return null;
  }

  void _setNeedsToJoin(String relay, {required bool isNeeded}) =>
      _updateRelay(relay, CreateRelayAccess.allowed, needsToJoin: isNeeded);

  Future<CreateCommunityResult?> _makeGroup(GroupId groupId) async {
    if (_isSigned(CreateCommunityPart.group)) return null;
    final sent = await _relays.send(Nip29Builder.createGroup(groupId));
    if (!sent.isAccepted && !(_mayExist && _alreadyExists(sent))) {
      _mayExist = _mayExist || _isUnanswered(sent);
      return _failureOf(sent);
    }
    _setSigned(CreateCommunityPart.group);
    return null;
  }

  Future<CreateCommunityResult?> _sendInfo(GroupId groupId) async {
    if (state.isInfoSent) return null;
    final basics = state.basics;
    final isForSubscribers = state.isForSubscribers;
    final isInviteOnly = state.isInviteOnly;
    final sent = await _relays.send(
      Nip29Builder.editMetadata(
        groupId,
        name: basics.name.trim(),
        about: basics.about.trim(),
        picture: basics.picture,
        banner: basics.banner,
        isPrivate: isForSubscribers,
        isClosed: isInviteOnly || isForSubscribers,
        isRestricted: isInviteOnly || isForSubscribers,
        supportedKinds: Nip29.defaultContentKinds,
        tracker: _relays.tracker,
      ),
    );
    if (!sent.isAccepted) return _failureOf(sent);
    if (!isClosed) emit(state.copyWith(sentBasics: basics));
    return null;
  }

  Future<CreateCommunityResult?> _addToList(GroupId groupId) async {
    if (_isSigned(CreateCommunityPart.list)) return null;
    final result = await _repository.lists.edit(
      currentSigner!,
      (list) => list.addGroup(groupId, name: state.basics.name.trim()),
    );
    if (!result.isSuccess) {
      return result.status == GroupsListEditStatus.signFailed
          ? CreateCommunityResult.notSigned
          : CreateCommunityResult.stopped;
    }
    _setSigned(CreateCommunityPart.list);
    return null;
  }

  /// A relay can say yes and still leave it open for everyone to read.
  Future<CreateCommunityResult?> _checkPrivate(GroupId groupId) async {
    if (_isKnownPrivate) return null;
    GroupInfo? info;
    for (var attempt = 1; attempt <= _attempts; attempt++) {
      if (attempt > 1) await Future<void>.delayed(retryDelay);
      if (!_isActive) return CreateCommunityResult.notSigned;
      final answer = await _relays.query(groupId, [
        Filter(kinds: [EventKind.GROUP_METADATA]),
      ]);
      if (answer.isLocked) return CreateCommunityResult.signInNeeded;
      final newest = answer.events.firstOrNull;
      info = newest == null ? null : GroupInfo.fromEvent(newest, groupId.relay);
      if (info?.isPrivate ?? false) {
        _isKnownPrivate = true;
        return null;
      }
    }
    return info == null && _repository.isSignInMissing(groupId)
        ? CreateCommunityResult.signInNeeded
        : CreateCommunityResult.stopped;
  }

  Future<CreateCommunityResult?> _addToPlans(GroupId groupId) async {
    if (_isInPlans) return null;
    final result = await _plansEditor.setCommunity(
      groupId,
      isIncluded: true,
      onSigned: () => _setSigned(CreateCommunityPart.plans),
      onPublished: onPlansPublished,
    );
    switch (result) {
      case PlansEditResult.done:
        _isInPlans = true;
        return null;
      case PlansEditResult.notSigned:
        return CreateCommunityResult.notSigned;
      case PlansEditResult.notLoaded || PlansEditResult.notPublished:
        return CreateCommunityResult.plansNotUpdated;
    }
  }

  Future<CreateCommunityResult?> _sendCodes(GroupId groupId) async {
    if (_codesEvent != null) return null;
    final result = await _codes.send(
      _repository,
      groupId,
      count: Nip29Builder.maxInviteCodes,
      account: _account!,
      isActive: () => _isActive,
    );
    switch (result.status) {
      case InviteCodesStatus.sent:
        _codesEvent = result.event;
        _setSigned(CreateCommunityPart.codes);
        return null;
      case InviteCodesStatus.failed:
        return _failureOf(result.answer!);
      case InviteCodesStatus.signInNeeded:
        return CreateCommunityResult.signInNeeded;
      case InviteCodesStatus.stopped:
        return _isActive
            ? CreateCommunityResult.stopped
            : CreateCommunityResult.notSigned;
    }
  }

  Future<CreateCommunityResult?> _shareCodes(GroupId groupId) async {
    Event? admins;
    for (var attempt = 1; attempt <= _attempts; attempt++) {
      if (attempt > 1) await Future<void>.delayed(retryDelay);
      if (!_isActive) return CreateCommunityResult.notSigned;
      final answer = await _relays.query(groupId, [
        Filter(kinds: [EventKind.GROUP_ADMINS]),
      ]);
      if (answer.isLocked) return CreateCommunityResult.signInNeeded;
      admins = answer.events
          .where(
            (e) =>
                GroupAdmins.fromEvent(e, groupId.relay)?.isAdmin(_account!) ??
                false,
          )
          .firstOrNull;
      if (admins != null) break;
    }
    if (!_isActive) return CreateCommunityResult.notSigned;
    if (admins == null) {
      return _repository.isSignInMissing(groupId)
          ? CreateCommunityResult.signInNeeded
          : CreateCommunityResult.stopped;
    }
    final sent = await _api
        .sendCodes(groupId, codes: _codesEvent!, admins: admins)
        .timeout(
          apiTimeout,
          onTimeout: () => const CommunityApiResult.failed(),
        );
    return sent.isDone ? null : CreateCommunityResult.stopped;
  }

  /// What the relay says about it, or what was sent while it says nothing yet.
  Future<CreatorCommunity> _describe(GroupId groupId) async {
    final basics = state.basics;
    CreatorCommunity? described;
    for (var attempt = 1; attempt <= _attempts && _isActive; attempt++) {
      if (attempt > 1) await Future<void>.delayed(retryDelay);
      try {
        final details = await _repository.detailsOf(groupId.relay, [
          groupId.id,
        ]);
        described = details.communities.firstOrNull ?? described;
      } catch (e) {
        lg.i('CreateCommunityCubit.describe: ${e.runtimeType}');
      }
      if (described?.info?.name == basics.name.trim()) break;
    }
    final isClosed = state.isInviteOnly || state.isForSubscribers;
    return CreatorCommunity(
      groupId: groupId,
      isForSubscribers: state.isForSubscribers,
      membersCount: described?.membersCount,
      info: described?.info?.name == basics.name.trim()
          ? described!.info
          : GroupInfo(
              groupId: groupId,
              name: basics.name.trim(),
              about: basics.about.trim(),
              picture: basics.picture,
              banner: basics.banner,
              isPrivate: state.isForSubscribers,
              isClosed: isClosed,
              isRestricted: isClosed,
              event: described?.info?.event,
            ),
    );
  }

  static bool _alreadyExists(GroupSendResult sent) =>
      sent.refusal?.code == GroupRefusalCode.duplicate ||
      sent.message.toLowerCase().contains('exist');

  /// Without an event it never left the phone.
  static bool _isUnanswered(GroupSendResult sent) =>
      sent.status == GroupSendStatus.timeout && sent.event != null;

  static CreateCommunityResult _failureOf(GroupSendResult sent) =>
      switch (sent.status) {
        // The relay would refuse a signature that took too long.
        GroupSendStatus.signFailed ||
        GroupSendStatus.expired => CreateCommunityResult.notSigned,
        GroupSendStatus.refused =>
          sent.refusal?.code == GroupRefusalCode.authRequired
              ? CreateCommunityResult.signInNeeded
              : CreateCommunityResult.refused,
        _ => CreateCommunityResult.stopped,
      };

  @override
  Future<void> close() {
    if ((_isSigned(CreateCommunityPart.group) || _mayExist) &&
        state.community == null) {
      onLeftUnfinished();
    }
    return super.close();
  }
}
