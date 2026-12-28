part of 'plans_cubit.dart';

enum PlansStatus { initial, loading, loaded, saving, error }

class PlansState extends Equatable {
  final PlansStatus status;
  final YakiProPlans plans;
  final YakiProProviderAccount? provider;
  final String? errorMessage;
  final bool isLightningKnown;
  final bool isFiatKnown;

  /// The last save or removal stopped before changing anything.
  final bool isBlockedByLoad;

  const PlansState({
    this.status = PlansStatus.initial,
    this.plans = const YakiProPlans(),
    this.provider,
    this.errorMessage,
    this.isLightningKnown = true,
    this.isFiatKnown = true,
    this.isBlockedByLoad = false,
  });

  bool get isSetup => provider?.isSetup ?? false;

  PlansState copyWith({
    PlansStatus? status,
    YakiProPlans? plans,
    YakiProProviderAccount? provider,
    String? errorMessage,
    bool clearProvider = false,
    bool? isLightningKnown,
    bool? isFiatKnown,
    bool? isBlockedByLoad,
  }) {
    return PlansState(
      status: status ?? this.status,
      plans: plans ?? this.plans,
      provider: clearProvider ? null : (provider ?? this.provider),
      errorMessage: errorMessage ?? this.errorMessage,
      isLightningKnown: isLightningKnown ?? this.isLightningKnown,
      isFiatKnown: isFiatKnown ?? this.isFiatKnown,
      isBlockedByLoad: isBlockedByLoad ?? this.isBlockedByLoad,
    );
  }

  @override
  List<Object?> get props => [
    status,
    plans,
    provider,
    errorMessage,
    isLightningKnown,
    isFiatKnown,
    isBlockedByLoad,
  ];
}
