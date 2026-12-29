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
    this.hasPrices = true,
    this.wasSyncShown = false,
    this.isSavingSettings = false,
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

  /// Whether there is a plan someone can subscribe to.
  final bool hasPrices;

  /// Since the app was opened.
  final bool wasSyncShown;
  final bool isSavingSettings;

  /// The community the banner is about. Without known plans it could have been
  /// taken out of the subscription.
  CreatorCommunity? get toSync => isBannerHidden || !arePlansKnown
      ? null
      : communities
            .where((c) => c.changes > 0 && (c.data?.isAutoSync ?? false))
            .firstOrNull;

  /// The community whose sync opens by itself. While loading it can still be
  /// without its name.
  CreatorCommunity? get toOpen =>
      isLoading || isBannerHidden || wasSyncShown || !arePlansKnown
      ? null
      : included
            .where(
              (c) =>
                  c.isForSubscribers &&
                  (c.data?.isAutoSync ?? false) &&
                  (c.data!.waiting.isNotEmpty ||
                      // It could be a moderator, who stays.
                      (c.staff != null && c.data!.dueCount > 0)),
            )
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
    bool? hasPrices,
    bool? wasSyncShown,
    bool? isSavingSettings,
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
    hasPrices: hasPrices ?? this.hasPrices,
    wasSyncShown: wasSyncShown ?? this.wasSyncShown,
    isSavingSettings: isSavingSettings ?? this.isSavingSettings,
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
    hasPrices,
    wasSyncShown,
    isSavingSettings,
  ];
}
