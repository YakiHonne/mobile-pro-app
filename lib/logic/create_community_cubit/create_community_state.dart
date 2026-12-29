part of 'create_community_cubit.dart';

enum CreateCommunityStep { basics, access, relay, review }

enum CreateRelayAccess {
  checking,
  allowed,
  asksOnCreate,
  needsInvite,
  needsPlan,
  noGroups,
  noSubscriptions,
  unreachable,
}

enum CreateCommunityResult {
  created,
  refused,
  signInNeeded,
  notSigned,

  /// The relay only lets its members create, and the creator is not one yet.
  notJoined,

  /// The community is there, the subscription does not have it yet.
  plansNotUpdated,

  /// Not finished. Creating again goes on with what is left.
  stopped,
}

/// Each one is signed by the creator, in this order.
enum CreateCommunityPart { group, info, list, plans, codes }

typedef CommunityBasics = ({
  String name,
  String about,
  String picture,
  String banner,
});

class CreateRelayOption extends Equatable {
  const CreateRelayOption({
    required this.relay,
    this.access = CreateRelayAccess.checking,
    this.supportsSignIn = false,
    this.isPremium = false,
    this.isFromCommunity = false,
    this.worksWithSubscriptions = false,
    this.needsToJoin = false,
  });

  final String relay;
  final CreateRelayAccess access;
  final bool supportsSignIn;
  final bool isPremium;
  final bool isFromCommunity;
  final bool worksWithSubscriptions;

  /// The plan includes this relay, but it does not list the creator yet.
  final bool needsToJoin;

  String get host => GroupId('', relay).host;

  bool get canSelect =>
      access == CreateRelayAccess.allowed ||
      access == CreateRelayAccess.asksOnCreate;

  CreateRelayOption get forSubscribers =>
      (worksWithSubscriptions && supportsSignIn) ||
          access == CreateRelayAccess.checking ||
          access == CreateRelayAccess.unreachable
      ? this
      : copyWith(access: CreateRelayAccess.noSubscriptions);

  CreateRelayOption copyWith({
    CreateRelayAccess? access,
    bool? supportsSignIn,
    bool? isFromCommunity,
    bool? needsToJoin,
  }) => CreateRelayOption(
    relay: relay,
    access: access ?? this.access,
    supportsSignIn: supportsSignIn ?? this.supportsSignIn,
    isPremium: isPremium,
    isFromCommunity: isFromCommunity ?? this.isFromCommunity,
    worksWithSubscriptions: worksWithSubscriptions,
    needsToJoin: needsToJoin ?? this.needsToJoin,
  );

  @override
  List<Object?> get props => [
    relay,
    access,
    supportsSignIn,
    isPremium,
    isFromCommunity,
    worksWithSubscriptions,
    needsToJoin,
  ];
}

class CreateCommunityState extends Equatable {
  const CreateCommunityState({
    this.step = CreateCommunityStep.basics,
    this.basics = (name: '', about: '', picture: '', banner: ''),
    this.isUploading = false,
    this.isInviteOnly = false,
    this.isForSubscribers = false,
    this.plansStatus,
    this.relays = const [],
    this.selectedRelay,
    this.isCreating = false,
    this.groupId,
    this.signed = const {},
    this.sentBasics,
    this.community,
  });

  final CreateCommunityStep step;
  final CommunityBasics basics;
  final bool isUploading;
  final bool isInviteOnly;
  final bool isForSubscribers;

  /// Null while the creator's plans are loading.
  final OwnPlansStatus? plansStatus;
  final List<CreateRelayOption> relays;
  final String? selectedRelay;
  final bool isCreating;

  /// Kept after a failure, so that trying again goes on with the same one.
  final GroupId? groupId;

  /// What needs no signature any more.
  final Set<CreateCommunityPart> signed;

  /// What the relay has, which can be edited again after a failure.
  final CommunityBasics? sentBasics;

  /// Set when everything is done.
  final CreatorCommunity? community;

  bool get hasStarted => groupId != null;

  bool get isInfoSent => sentBasics == basics;

  /// How often the creator's signer still has to approve something.
  int get approvalsLeft {
    final parts = isForSubscribers
        ? CreateCommunityPart.values
        : CreateCommunityPart.values.take(3);
    final left = parts
        .where(
          (part) => part == CreateCommunityPart.info
              ? !isInfoSent
              : !signed.contains(part),
        )
        .length;
    return mustJoinRelay ? left + 1 : left;
  }

  bool get mustJoinRelay =>
      !signed.contains(CreateCommunityPart.group) &&
      relays.any((r) => r.relay == selectedRelay && r.needsToJoin);

  List<CreateRelayOption> get relayOptions => isForSubscribers
      ? [for (final relay in relays) relay.forSubscribers]
      : relays;

  bool get canGoOn => switch (step) {
    CreateCommunityStep.basics => basics.name.trim().isNotEmpty && !isUploading,
    CreateCommunityStep.access => true,
    CreateCommunityStep.relay || CreateCommunityStep.review =>
      hasStarted ||
          relayOptions.any((r) => r.relay == selectedRelay && r.canSelect),
  };

  CreateCommunityState copyWith({
    CreateCommunityStep? step,
    CommunityBasics? basics,
    bool? isUploading,
    bool? isInviteOnly,
    bool? isForSubscribers,
    OwnPlansStatus? Function()? plansStatus,
    List<CreateRelayOption>? relays,
    String? Function()? selectedRelay,
    bool? isCreating,
    GroupId? Function()? groupId,
    Set<CreateCommunityPart>? signed,
    CommunityBasics? sentBasics,
    CreatorCommunity? community,
  }) => CreateCommunityState(
    step: step ?? this.step,
    basics: basics ?? this.basics,
    isUploading: isUploading ?? this.isUploading,
    isInviteOnly: isInviteOnly ?? this.isInviteOnly,
    isForSubscribers: isForSubscribers ?? this.isForSubscribers,
    plansStatus: plansStatus == null ? this.plansStatus : plansStatus(),
    relays: relays ?? this.relays,
    selectedRelay: selectedRelay == null ? this.selectedRelay : selectedRelay(),
    isCreating: isCreating ?? this.isCreating,
    groupId: groupId == null ? this.groupId : groupId(),
    signed: signed ?? this.signed,
    sentBasics: sentBasics ?? this.sentBasics,
    community: community ?? this.community,
  );

  @override
  List<Object?> get props => [
    step,
    basics,
    isUploading,
    isInviteOnly,
    isForSubscribers,
    plansStatus,
    relays,
    selectedRelay,
    isCreating,
    groupId,
    signed,
    sentBasics,
    community,
  ];
}
