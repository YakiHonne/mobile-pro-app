part of 'community_sync_cubit.dart';

enum CommunityTask { sync, addToSubscription, takeOut }

enum CommunitySyncStatus { loading, ready, running, failed, done }

enum CommunityStepKind {
  makePrivate,
  addToPlans,
  removeFromPlans,
  makePublic,
  addPeople,
  removePeople,
  codes,
}

enum CommunitySyncFailure {
  notSigned,
  tooSlow,
  noAnswer,
  refused,
  signInNeeded,
  notAllowed,
  numbersUnknown,
  plansUnknown,
  plansNotUpdated,

  /// The relay said yes, but still lets everyone read it.
  notPrivate,

  /// Someone made it public, where invites have no use.
  isPublic,

  /// The relay has everything, our API does not know it yet.
  notSaved,
  otherCreator,
}

/// One event for the creator to sign.
class CommunityStep extends Equatable {
  const CommunityStep(this.kind, {this.pubkeys = const [], this.codes = 0});

  final CommunityStepKind kind;
  final List<String> pubkeys;
  final int codes;

  @override
  List<Object?> get props => [kind, pubkeys, codes];
}

class CommunitySyncState extends Equatable {
  const CommunitySyncState({
    this.status = CommunitySyncStatus.loading,
    this.steps = const [],
    this.doneCount = 0,
    this.approvals = 0,
    this.hasSigned = false,
    this.becomesPublic = false,
    this.codesReady = 0,
    this.failure,
    this.relayMessage = '',
  });

  final CommunitySyncStatus status;
  final List<CommunityStep> steps;

  /// Steps are done in order.
  final int doneCount;

  /// How often the creator's signer still has to approve something. Stays the
  /// same while it is asking.
  final int approvals;
  final bool hasSigned;

  /// What the community becomes when it is taken out of the subscription.
  final bool becomesPublic;

  /// Invites for subscribers once everything is done.
  final int codesReady;
  final CommunitySyncFailure? failure;
  final String relayMessage;

  bool get isRunning => status == CommunitySyncStatus.running;

  List<CommunityStepKind> get kinds =>
      {for (final step in steps) step.kind}.toList();

  CommunityStepKind? get currentKind =>
      doneCount < steps.length ? steps[doneCount].kind : null;

  bool isDone(CommunityStepKind kind) =>
      !steps.skip(doneCount).any((step) => step.kind == kind);

  int peopleIn(CommunityStepKind kind) => steps
      .where((step) => step.kind == kind)
      .fold(0, (count, step) => count + step.pubkeys.length);

  int get newCodes => steps.fold(0, (count, step) => count + step.codes);

  CommunitySyncState copyWith({
    CommunitySyncStatus? status,
    List<CommunityStep>? steps,
    int? doneCount,
    int? approvals,
    bool? hasSigned,
    bool? becomesPublic,
    int? codesReady,
    CommunitySyncFailure? Function()? failure,
    String? relayMessage,
  }) => CommunitySyncState(
    status: status ?? this.status,
    steps: steps ?? this.steps,
    doneCount: doneCount ?? this.doneCount,
    approvals: approvals ?? this.approvals,
    hasSigned: hasSigned ?? this.hasSigned,
    becomesPublic: becomesPublic ?? this.becomesPublic,
    codesReady: codesReady ?? this.codesReady,
    failure: failure == null ? this.failure : failure(),
    relayMessage: relayMessage ?? this.relayMessage,
  );

  @override
  List<Object?> get props => [
    status,
    steps,
    doneCount,
    approvals,
    hasSigned,
    becomesPublic,
    codesReady,
    failure,
    relayMessage,
  ];
}
