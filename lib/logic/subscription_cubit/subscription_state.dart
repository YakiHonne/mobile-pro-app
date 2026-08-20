// ignore_for_file: public_member_api_docs, sort_constructors_first
part of 'subscription_cubit.dart';

class SubscriptionState extends Equatable {
  const SubscriptionState({
    this.subscriptionStatus,
    this.usageData,
    this.refreshing = false,
    this.usageRefreshing = false,
    this.cancelling = false,
    this.resuming = false,
    this.managingBilling = false,
    this.changingPlan,
    this.cancellingChange = false,
    this.restoringPurchases = false,
    this.redeemCodes = const [],
    this.pointsConfig,
    this.consumablePoints = 0,
    this.codesLoading = false,
    this.requestingCode = false,
    this.redeemingCode,
  });

  final YakiProSubscriptionStatus? subscriptionStatus;
  final YakiProUsageData? usageData;
  final bool refreshing;
  final bool usageRefreshing;

  final bool cancelling;
  final bool resuming;
  final bool managingBilling;

  /// Id of the plan currently being switched to, or null when idle.
  final String? changingPlan;
  final bool cancellingChange;
  final bool restoringPurchases;

  final List<YakiProRedeemCode> redeemCodes;
  final YakiProPointsConfig? pointsConfig;
  final int consumablePoints;
  final bool codesLoading;
  final bool requestingCode;

  /// The code currently being redeemed, or null when idle.
  final String? redeemingCode;

  SubscriptionState copyWith({
    YakiProSubscriptionStatus? subscriptionStatus,
    YakiProUsageData? usageData,
    bool? clearSubscription,
    bool? clearUsage,
    bool? refreshing,
    bool? usageRefreshing,
    bool? cancelling,
    bool? resuming,
    bool? managingBilling,
    String? changingPlan,
    bool? clearChangingPlan,
    bool? cancellingChange,
    bool? restoringPurchases,
    List<YakiProRedeemCode>? redeemCodes,
    YakiProPointsConfig? pointsConfig,
    int? consumablePoints,
    bool? codesLoading,
    bool? requestingCode,
    String? redeemingCode,
    bool? clearRedeemingCode,
    bool? clearPointsConfig,
  }) {
    return SubscriptionState(
      subscriptionStatus: (clearSubscription ?? false)
          ? null
          : subscriptionStatus ?? this.subscriptionStatus,
      usageData: (clearUsage ?? false) ? null : usageData ?? this.usageData,
      refreshing: refreshing ?? this.refreshing,
      usageRefreshing: usageRefreshing ?? this.usageRefreshing,
      cancelling: cancelling ?? this.cancelling,
      resuming: resuming ?? this.resuming,
      managingBilling: managingBilling ?? this.managingBilling,
      changingPlan: (clearChangingPlan ?? false)
          ? null
          : changingPlan ?? this.changingPlan,
      cancellingChange: cancellingChange ?? this.cancellingChange,
      restoringPurchases: restoringPurchases ?? this.restoringPurchases,
      redeemCodes: redeemCodes ?? this.redeemCodes,
      pointsConfig: (clearPointsConfig ?? false)
          ? null
          : pointsConfig ?? this.pointsConfig,
      consumablePoints: consumablePoints ?? this.consumablePoints,
      codesLoading: codesLoading ?? this.codesLoading,
      requestingCode: requestingCode ?? this.requestingCode,
      redeemingCode: (clearRedeemingCode ?? false)
          ? null
          : redeemingCode ?? this.redeemingCode,
    );
  }

  @override
  List<Object?> get props => [
    subscriptionStatus,
    usageData,
    refreshing,
    usageRefreshing,
    cancelling,
    resuming,
    managingBilling,
    changingPlan,
    cancellingChange,
    restoringPurchases,
    redeemCodes,
    pointsConfig,
    consumablePoints,
    codesLoading,
    requestingCode,
    redeemingCode,
  ];
}
