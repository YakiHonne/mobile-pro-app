import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/services/group_relay_service.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../models/creator_community_data.dart';
import '../../models/creator_plans.dart';
import '../../repositories/community_invite_codes.dart';
import '../../repositories/creator_communities_api.dart';
import '../../repositories/creator_communities_repository.dart';
import '../../repositories/creator_plans_editor.dart';
import '../../repositories/creator_plans_repository.dart';
import '../../utils/timed_signer.dart';
import '../../utils/utils.dart';

part 'community_sync_state.dart';

/// What one community still needs after its window was closed. Only in memory,
/// because it holds invite codes.
class CommunitySyncMemory {
  final codes = CommunityInviteCodes();

  /// Accepted by the relay, but not known to our API.
  final List<Event> unsaved = [];

  /// Our API gets the first codes of a community in another way.
  bool isFirstUpload = false;

  /// Goes with the first codes.
  Event? _adminsEvent;

  /// Our API said no for good, so sending the same again is no use.
  bool _isRejected = false;

  /// A window that was closed while it worked still finishes its step.
  Future<void>? _running;

  void _forget() {
    unsaved.clear();
    _isRejected = false;
  }
}

/// Everything it sends to the relay is public and permanent, so a finished
/// step is never sent twice.
class CommunitySyncCubit extends Cubit<CommunitySyncState> {
  CommunitySyncCubit({
    required this.groupId,
    required this.task,
    required CreatorCommunitiesRepository repository,
    required CreatorPlansRepository plans,
    required CreatorCommunitiesApi api,
    required CommunitySyncMemory memory,
    required this.loadNumbers,
    required OwnPlans? Function() knownPlans,
    required this.onPlans,
    required this.onInfo,
    required this.onChanged,
    Future<void> Function(String pubkey, String? event)? savePendingPlans,
    this.retryDelay = const Duration(seconds: 2),
    this.apiTimeout = const Duration(seconds: 45),
    this.signTimeout = TimedSigner.signTimeout,
    this.freshFor = const Duration(minutes: 2),
  }) : _repository = repository,
       _api = api,
       _memory = memory,
       _account = currentSigner?.getPublicKey(),
       super(const CommunitySyncState()) {
    _plansEditor = CreatorPlansEditor(
      plans: plans,
      account: _account ?? '',
      isActive: () => _isActive,
      knownPlans: knownPlans,
      savePending:
          savePendingPlans ??
          ((pubkey, event) =>
              localDatabaseRepository.setPendingPlans(pubkey, event)),
      retryDelay: retryDelay,
      signTimeout: signTimeout,
    );
  }

  static const _attempts = 3;
  static const _peoplePerEvent = 500;
  static const _eventsPerCall = 10;
  static final _pubkey = RegExp(r'^[0-9a-f]{64}$');

  /// The API refuses these again however often they are sent.
  static const _finalErrors = {
    'invalid_group',
    'wrong_kind',
    'wrong_group',
    'not_signed_by_you',
    'bad_signature',
    'bad_time',
    'invalid_event',
    'no_codes',
    'too_many_codes',
    'invalid_code',
    'invalid_events',
    'not_subscriber_community',
    'not_group_admin',
    _otherCreatorError,
  };
  static const _otherCreatorError = 'not_creator';

  final GroupId groupId;
  final CommunityTask task;
  final CreatorCommunitiesRepository _repository;
  final CreatorCommunitiesApi _api;
  final CommunitySyncMemory _memory;
  late final CreatorPlansEditor _plansEditor;

  /// Fresh from our API, null when it did not answer.
  final Future<CreatorCommunityData?> Function() loadNumbers;
  final void Function(CreatorPlans plans) onPlans;
  final void Function(GroupInfo info) onInfo;

  /// Something is different on the relays now.
  final void Function() onChanged;
  final Duration retryDelay;

  /// Logging in again can wait for a signer that never answers.
  final Duration apiTimeout;
  final Duration signTimeout;

  /// Someone can renew, or another device can sync, while the window is open.
  final Duration freshFor;

  /// Another account must never act on what this one opened.
  final String? _account;

  CreatorCommunityData? _numbers;
  OwnPlans _own = const OwnPlans.notLoaded();
  GroupInfo? _info;
  GroupAdmins? _admins;
  DateTime? _loadedAt;
  final List<CommunityStep> _doneSteps = [];
  bool _isLoading = false;
  bool _hasChanged = false;
  bool _isPlansSigned = false;
  String _relayMessage = '';

  GroupRelayService get _relays => _repository.relays;

  bool get _isActive =>
      !_repository.isDisposed &&
      _account != null &&
      currentSigner?.getPublicKey() == _account;

  Future<void> start() async {
    if (isClosed || _isLoading || state.isRunning) return;
    _isLoading = true;
    _loadedAt = null;
    emit(
      state.copyWith(status: CommunitySyncStatus.loading, failure: () => null),
    );
    CommunitySyncFailure? failure;
    try {
      await _memory._running;
      failure = await _load();
    } catch (e) {
      lg.i('CommunitySyncCubit.start: ${e.runtimeType}');
      failure = CommunitySyncFailure.noAnswer;
    }
    _isLoading = false;
    if (isClosed) return;
    if (failure != null) {
      emit(
        state.copyWith(
          status: CommunitySyncStatus.failed,
          steps: const [],
          approvals: 0,
          failure: () => failure,
          relayMessage: _relayMessage,
        ),
      );
      return;
    }
    _loadedAt = DateTime.now();
    final needed = _stepsNeeded();
    emit(
      state.copyWith(
        status: needed.isEmpty && task == CommunityTask.sync
            ? CommunitySyncStatus.done
            : CommunitySyncStatus.ready,
        steps: [..._doneSteps, ...needed],
        doneCount: _doneSteps.length,
        approvals: _approvalsFor(needed),
        codesReady:
            (_numbers?.freeCodes ?? 0) +
            needed.fold<int>(0, (count, step) => count + step.codes),
      ),
    );
  }

  Future<CommunitySyncFailure?> _load() async {
    if (!_isActive) return CommunitySyncFailure.notAllowed;
    final isTakingOut = task == CommunityTask.takeOut;
    // Our API would list these people and codes as missing again.
    if (!isTakingOut) {
      final failure = await _save();
      if (failure != null) return failure;
    }
    final (own, numbers) = await (
      _plansEditor.current(),
      isTakingOut ? Future<CreatorCommunityData?>.value() : loadNumbers(),
    ).wait;
    if (!_isActive) return CommunitySyncFailure.notAllowed;
    if (!isTakingOut && numbers == null) {
      return CommunitySyncFailure.numbersUnknown;
    }
    if (!own.isKnown) return CommunitySyncFailure.plansUnknown;
    _own = own;
    _numbers = numbers;
    if (own.plans case final plans? when !isClosed) onPlans(plans);
    if (task == CommunityTask.addToSubscription &&
        !(own.plans?.hasAnyPrice ?? false)) {
      return CommunitySyncFailure.plansUnknown;
    }
    // A sync asks the signer for nothing until it is started.
    return task == CommunityTask.sync ? null : await _readRelay();
  }

  List<CommunityStep> _stepsNeeded() {
    final plans = _own.plans;
    final isIncluded = plans?.communities.contains(groupId) ?? false;
    final isPlansPending = plans != null && _plansEditor.isPending(plans);
    // Signed before this window was opened.
    _isPlansSigned =
        isPlansPending && isIncluded == (task != CommunityTask.takeOut);
    final info = _info;
    switch (task) {
      case CommunityTask.sync:
        return isIncluded ? [..._peopleSteps(), ..._codesSteps()] : const [];
      case CommunityTask.addToSubscription:
        return [
          if (info != null && !_isMembersOnly(info))
            const CommunityStep(CommunityStepKind.makePrivate),
          if (!isIncluded || isPlansPending)
            const CommunityStep(CommunityStepKind.addToPlans),
          ..._codesSteps(),
        ];
      case CommunityTask.takeOut:
        return [
          if (isIncluded || isPlansPending)
            const CommunityStep(CommunityStepKind.removeFromPlans),
          if (state.becomesPublic && info != null && _isLimited(info))
            const CommunityStep(CommunityStepKind.makePublic),
        ];
    }
  }

  Iterable<CommunityStep> _peopleSteps() sync* {
    List<String> valid(Iterable<CommunityPerson> people) => {
      for (final person in people)
        if (_pubkey.hasMatch(person.pubkey) && person.pubkey != _account)
          person.pubkey,
    }.toList();

    final waiting = valid(_numbers!.waiting);
    final ended = valid(_numbers!.ended.where((person) => person.isDue))
      ..removeWhere(waiting.toSet().contains)
      ..removeWhere((_admins?.pubkeys ?? const []).contains);
    for (final (kind, people) in [
      (CommunityStepKind.addPeople, waiting),
      (CommunityStepKind.removePeople, ended),
    ]) {
      for (var i = 0; i < people.length; i += _peoplePerEvent) {
        yield CommunityStep(
          kind,
          pubkeys: people.skip(i).take(_peoplePerEvent).toList(),
        );
      }
    }
  }

  List<CommunityStep> _codesSteps() {
    final missing = _numbers!.missingCodes;
    return [
      if (missing > 0) CommunityStep(CommunityStepKind.codes, codes: missing),
    ];
  }

  static bool _isMembersOnly(GroupInfo info) =>
      info.isPrivate && info.isClosed && info.isRestricted;

  static bool _isLimited(GroupInfo info) =>
      info.isPrivate || info.isClosed || info.isRestricted;

  int _approvalsFor(Iterable<CommunityStep> steps) =>
      steps.length - (_isPlansSigned && steps.any(_changesPlans) ? 1 : 0);

  static bool _changesPlans(CommunityStep step) =>
      step.kind == CommunityStepKind.addToPlans ||
      step.kind == CommunityStepKind.removeFromPlans;

  void setBecomesPublic({required bool isPublic}) {
    if (task != CommunityTask.takeOut ||
        isClosed ||
        state.status != CommunitySyncStatus.ready) {
      return;
    }
    emit(state.copyWith(becomesPublic: isPublic));
    final needed = _stepsNeeded();
    emit(
      state.copyWith(
        steps: [..._doneSteps, ...needed],
        approvals: _approvalsFor(needed),
      ),
    );
  }

  /// Goes on with the step that failed. When what is needed changed since it
  /// was shown, it shows that instead of signing.
  Future<void> run() async {
    if (isClosed ||
        _isLoading ||
        (state.status != CommunitySyncStatus.ready &&
            state.status != CommunitySyncStatus.failed)) {
      return;
    }
    final loadedAt = _loadedAt;
    if (loadedAt == null) return start();
    if (DateTime.now().difference(loadedAt).abs() > freshFor) {
      final shown = state.steps.skip(state.doneCount).toList();
      await start();
      if (isClosed ||
          state.status != CommunitySyncStatus.ready ||
          !listEquals(shown, state.steps.skip(state.doneCount).toList())) {
        return;
      }
    }

    final finished = Completer<void>();
    _memory._running = finished.future;
    emit(
      state.copyWith(status: CommunitySyncStatus.running, failure: () => null),
    );
    CommunitySyncFailure? failure;
    try {
      failure = await _runSteps();
    } catch (e) {
      lg.i('CommunitySyncCubit.run: ${e.runtimeType}');
      failure = CommunitySyncFailure.noAnswer;
    }
    finished.complete();
    _memory._running = null;
    if (isClosed) {
      _leave();
      return;
    }
    if (failure == null) {
      if (_hasChanged) onChanged();
      _hasChanged = false;
    }
    emit(
      state.copyWith(
        status: failure == null
            ? CommunitySyncStatus.done
            : CommunitySyncStatus.failed,
        failure: () => failure,
        relayMessage: _relayMessage,
        approvals: _approvalsFor(state.steps.skip(state.doneCount)),
      ),
    );
  }

  Future<CommunitySyncFailure?> _runSteps() async {
    final steps = state.steps.toList();
    CommunitySyncFailure? failure;
    for (var i = state.doneCount; i < steps.length;) {
      if (isClosed) break;
      if (!_isActive) return CommunitySyncFailure.notAllowed;
      if (steps[i].kind == CommunityStepKind.removePeople) {
        failure = await _readRelay();
        if (failure != null) break;
        final step = _withoutStaff(steps[i]);
        step.pubkeys.isEmpty ? steps.removeAt(i) : steps[i] = step;
        if (!isClosed) emit(state.copyWith(steps: steps.toList()));
        if (step.pubkeys.isEmpty) continue;
      }
      failure = await _perform(steps[i]);
      if (failure != null) break;
      _doneSteps.add(steps[i]);
      _setSigned();
      i++;
      if (!isClosed) emit(state.copyWith(doneCount: i));
    }
    // Also what was accepted before a later step failed.
    if (task == CommunityTask.takeOut) return failure;
    final saveFailure = await _save();
    return failure ?? saveFailure;
  }

  /// Admins and moderators stay when their own subscription ends.
  CommunityStep _withoutStaff(CommunityStep step) {
    final staff = _admins!.pubkeys.toSet();
    return CommunityStep(
      step.kind,
      pubkeys: step.pubkeys.where((p) => !staff.contains(p)).toList(),
    );
  }

  void _setSigned() {
    _hasChanged = true;
    if (!isClosed) emit(state.copyWith(hasSigned: true));
  }

  Future<CommunitySyncFailure?> _perform(CommunityStep step) async {
    switch (step.kind) {
      case CommunityStepKind.addPeople:
        // Without their current roles, adding people takes those away.
        final failure = await _readRelay();
        if (failure != null) return failure;
        return _sendPeople(
          Nip29Builder.addMembers(
            groupId,
            step.pubkeys,
            admins: _admins!,
            tracker: _relays.tracker,
          ),
          alreadyDone: 'members already',
        );
      case CommunityStepKind.removePeople:
        return _sendPeople(
          Nip29Builder.removeUsers(
            groupId,
            step.pubkeys,
            tracker: _relays.tracker,
          ),
          alreadyDone: 'left already',
        );
      case CommunityStepKind.codes:
        return _sendCodes(step.codes);
      case CommunityStepKind.makePrivate:
        return _setAccess(isMembersOnly: true);
      case CommunityStepKind.makePublic:
        return _setAccess(isMembersOnly: false);
      case CommunityStepKind.addToPlans:
        return _changePlans(isIncluded: true);
      case CommunityStepKind.removeFromPlans:
        return _changePlans(isIncluded: false);
    }
  }

  Future<CommunitySyncFailure?> _sendPeople(
    GroupEventTemplate template, {
    required String alreadyDone,
  }) async {
    if (!await _repository.signInToManage(groupId)) {
      return CommunitySyncFailure.signInNeeded;
    }
    final sent = await _relays.send(template);
    final isDone =
        sent.isAccepted ||
        (sent.status == GroupSendStatus.refused &&
            sent.message.toLowerCase().contains(alreadyDone));
    if (!isDone) return _failureOf(sent);
    // Without it our API keeps these people on its lists.
    _remember(sent.event!);
    return null;
  }

  Future<CommunitySyncFailure?> _sendCodes(int count) async {
    final failure = await _readRelay();
    if (failure != null) return failure;
    if (!_info!.isPrivate) return CommunitySyncFailure.isPublic;
    final result = await _memory.codes.send(
      _repository,
      groupId,
      count: count,
      account: _account!,
      isActive: () => _isActive,
    );
    switch (result.status) {
      case InviteCodesStatus.sent:
        _remember(result.event!);
        return null;
      case InviteCodesStatus.failed:
        final failure = _failureOf(result.answer!);
        // The relay's own words could repeat a code.
        _relayMessage = '';
        return failure;
      case InviteCodesStatus.signInNeeded:
        return CommunitySyncFailure.signInNeeded;
      case InviteCodesStatus.stopped:
        return _isActive
            ? CommunitySyncFailure.noAnswer
            : CommunitySyncFailure.notAllowed;
    }
  }

  void _remember(Event event) {
    _memory.isFirstUpload = !_numbers!.isRegistered;
    _memory.unsaved.add(event);
  }

  Future<CommunitySyncFailure?> _setAccess({
    required bool isMembersOnly,
  }) async {
    final failure = await _readRelay();
    if (failure != null) return failure;
    final info = _info!;
    bool isRight(GroupInfo info) =>
        isMembersOnly ? _isMembersOnly(info) : !_isLimited(info);
    if (isRight(info)) return null;

    final sent = await _relays.send(
      Nip29Builder.editMetadata(
        groupId,
        name: info.name,
        about: info.about,
        picture: info.picture,
        banner: info.banner,
        isPrivate: isMembersOnly,
        isRestricted: isMembersOnly,
        isClosed: isMembersOnly,
        isHidden: info.isHidden,
        supportedKinds: info.supportedKinds,
        keepTags: info.event?.tags ?? const [],
        tracker: _relays.tracker,
      ),
    );
    if (!sent.isAccepted) return _failureOf(sent);
    _setSigned();
    CommunitySyncFailure? unread;
    for (var attempt = 1; attempt <= _attempts; attempt++) {
      if (attempt > 1) await Future<void>.delayed(retryDelay);
      unread = await _readRelay();
      if (unread == null && isRight(_info!)) {
        if (!isClosed) onInfo(_info!);
        return null;
      }
    }
    if (!isMembersOnly) return null;
    // A relay can say yes and still leave it open for everyone to read.
    return unread ?? CommunitySyncFailure.notPrivate;
  }

  Future<CommunitySyncFailure?> _changePlans({required bool isIncluded}) async {
    final result = await _plansEditor.setCommunity(
      groupId,
      isIncluded: isIncluded,
      onSigned: () {
        _isPlansSigned = true;
        _setSigned();
      },
      onPublished: onPlans,
    );
    switch (result) {
      case PlansEditResult.done:
        _isPlansSigned = false;
        return null;
      case PlansEditResult.notLoaded:
        return CommunitySyncFailure.plansUnknown;
      case PlansEditResult.notSigned:
        return CommunitySyncFailure.notSigned;
      case PlansEditResult.notPublished:
        return CommunitySyncFailure.plansNotUpdated;
    }
  }

  /// What the relay says at this moment, with the user signed in.
  Future<CommunitySyncFailure?> _readRelay() async {
    if (!_isActive) return CommunitySyncFailure.notAllowed;
    if (!await _repository.signInToManage(groupId)) {
      return CommunitySyncFailure.signInNeeded;
    }
    final self = (await _relays.documentOf(groupId.relay))?.self;
    if (self == null) return CommunitySyncFailure.noAnswer;
    final answer = await _relays.query(groupId, [
      Filter(kinds: [EventKind.GROUP_METADATA, EventKind.GROUP_ADMINS]),
    ]);
    if (!_isActive) return CommunitySyncFailure.notAllowed;
    if (answer.isLocked) return CommunitySyncFailure.signInNeeded;
    if (!answer.isComplete) return CommunitySyncFailure.noAnswer;

    Event? newest(int kind) {
      Event? found;
      for (final event in answer.events) {
        if (event.kind == kind &&
            Nip29.isSignedByRelay(event, self) &&
            event.createdAt >= (found?.createdAt ?? 0)) {
          found = event;
        }
      }
      return found;
    }

    final infoEvent = newest(EventKind.GROUP_METADATA);
    final adminsEvent = newest(EventKind.GROUP_ADMINS);
    final info = infoEvent == null
        ? null
        : GroupInfo.fromEvent(infoEvent, groupId.relay);
    final admins = adminsEvent == null
        ? null
        : GroupAdmins.fromEvent(adminsEvent, groupId.relay);
    if (info == null || admins == null) {
      return _repository.isSignInMissing(groupId)
          ? CommunitySyncFailure.signInNeeded
          : CommunitySyncFailure.noAnswer;
    }
    if (!CreatorCommunitiesRepository.isManagedBy(admins, _account!)) {
      return CommunitySyncFailure.notAllowed;
    }
    _info = info;
    _admins = admins;
    _memory._adminsEvent = adminsEvent;
    return null;
  }

  CommunitySyncFailure _failureOf(GroupSendResult sent) {
    _relayMessage = sent.message.trim();
    return switch (sent.status) {
      GroupSendStatus.signFailed =>
        TimedSigner.gaveUp(currentSigner)
            ? CommunitySyncFailure.tooSlow
            : CommunitySyncFailure.notSigned,
      GroupSendStatus.expired => CommunitySyncFailure.tooSlow,
      GroupSendStatus.refused
          when sent.refusal?.code == GroupRefusalCode.authRequired =>
        CommunitySyncFailure.signInNeeded,
      GroupSendStatus.refused
          when sent.message.toLowerCase().contains('too old') =>
        CommunitySyncFailure.tooSlow,
      GroupSendStatus.refused => CommunitySyncFailure.refused,
      _ => CommunitySyncFailure.noAnswer,
    };
  }

  /// Our API gets the very events the relay accepted, without a new signature.
  Future<CommunitySyncFailure?> _save() async {
    final events = _memory.unsaved;
    while (events.isNotEmpty) {
      if (!_isActive) return CommunitySyncFailure.notAllowed;
      final isFirst = _memory.isFirstUpload;
      final batch = events.take(isFirst ? 1 : _eventsPerCall).toList();
      if (isFirst && _memory._adminsEvent == null) {
        final failure = await _readRelay();
        if (failure != null) return failure;
      }
      final result =
          await (isFirst
                  ? _api.sendCodes(
                      groupId,
                      codes: batch.single,
                      admins: _memory._adminsEvent,
                    )
                  : _api.sendSync(groupId, batch))
              .timeout(
                apiTimeout,
                onTimeout: () => const CommunityApiResult.failed(),
              );
      if (!result.isDone) {
        _memory._isRejected = _finalErrors.contains(result.error);
        return result.error == _otherCreatorError
            ? CommunitySyncFailure.otherCreator
            : CommunitySyncFailure.notSaved;
      }
      // Another window can have saved some of them meanwhile.
      events.removeWhere(batch.contains);
      _memory.isFirstUpload = false;
    }
    return null;
  }

  void _leave() {
    if (_memory._isRejected) _memory._forget();
    if (_hasChanged) onChanged();
    _hasChanged = false;
  }

  @override
  Future<void> close() {
    // While it works, the end of that work does this.
    if (!state.isRunning) _leave();
    return super.close();
  }
}
