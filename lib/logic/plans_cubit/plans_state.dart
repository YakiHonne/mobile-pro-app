part of 'plans_cubit.dart';

enum PlansStatus { initial, loading, loaded, saving, error }

class PlansState extends Equatable {
  final PlansStatus status;
  final YakiProPlans plans;
  final YakiProProviderAccount? provider;
  final String? errorMessage;

  const PlansState({
    this.status = PlansStatus.initial,
    this.plans = const YakiProPlans(),
    this.provider,
    this.errorMessage,
  });

  bool get isSetup => provider?.isSetup ?? false;

  PlansState copyWith({
    PlansStatus? status,
    YakiProPlans? plans,
    YakiProProviderAccount? provider,
    String? errorMessage,
    bool clearProvider = false,
  }) {
    return PlansState(
      status: status ?? this.status,
      plans: plans ?? this.plans,
      provider: clearProvider ? null : (provider ?? this.provider),
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, plans, provider, errorMessage];
}
