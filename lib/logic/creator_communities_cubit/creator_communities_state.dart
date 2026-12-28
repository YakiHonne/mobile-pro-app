part of 'creator_communities_cubit.dart';

class CreatorCommunitiesState extends Equatable {
  const CreatorCommunitiesState({
    this.isLoading = true,
    this.communities = const [],
    this.included = const [],
    this.arePlansKnown = false,
    this.unreachable = const [],
    this.isBannerHidden = false,
    this.activeSubscribers,
    this.deleted = const {},
  });

  final bool isLoading;

  /// Communities the user is an admin of.
  final List<CreatorCommunity> communities;

  /// Communities in the user's subscription, admin or not.
  final List<CreatorCommunity> included;
  final bool arePlansKnown;

  /// Hosts of the relays that did not answer.
  final List<String> unreachable;
  final bool isBannerHidden;

  /// Null when our API has not answered.
  final int? activeSubscribers;

  /// Deleted here since the list was opened.
  final Set<GroupId> deleted;

  /// The community the banner is about.
  CreatorCommunity? get toSync => isBannerHidden
      ? null
      : communities
            .where((c) => c.changes > 0 && (c.data?.isAutoSync ?? false))
            .firstOrNull;

  CreatorCommunitiesState copyWith({
    bool? isLoading,
    List<CreatorCommunity>? communities,
    List<CreatorCommunity>? included,
    bool? arePlansKnown,
    List<String>? unreachable,
    bool? isBannerHidden,
    int? Function()? activeSubscribers,
    Set<GroupId>? deleted,
  }) => CreatorCommunitiesState(
    isLoading: isLoading ?? this.isLoading,
    communities: communities ?? this.communities,
    included: included ?? this.included,
    arePlansKnown: arePlansKnown ?? this.arePlansKnown,
    unreachable: unreachable ?? this.unreachable,
    isBannerHidden: isBannerHidden ?? this.isBannerHidden,
    activeSubscribers: activeSubscribers == null
        ? this.activeSubscribers
        : activeSubscribers(),
    deleted: deleted ?? this.deleted,
  );

  @override
  List<Object?> get props => [
    isLoading,
    communities,
    included,
    arePlansKnown,
    unreachable,
    isBannerHidden,
    activeSubscribers,
    deleted,
  ];
}
