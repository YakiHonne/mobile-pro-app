part of 'plans_cubit.dart';

enum PlansStatus { initial, loading, loaded, saving, error }

enum PlansSaveResult {
  done,

  /// The current plans could not be read, so nothing was changed.
  notLoaded,

  /// The payments API did not accept the change, so nothing was published.
  failed,

  /// Not signed, or no relay took it. [PlansState.needsPublish] says whether
  /// there is something left to finish.
  notPublished,
}

/// What the user changed on the screen and did not save yet.
class PlansEdits extends Equatable {
  const PlansEdits({
    this.fiat = const [],
    this.ln = const [],
    this.enableFiat,
    this.enableLn,
  });

  /// New prices, on top of the saved ones.
  final List<YakiProPrice> fiat;
  final List<YakiProPrice> ln;

  /// Null when the switch was not touched.
  final bool? enableFiat;
  final bool? enableLn;

  PlansEdits withFiat(List<YakiProPrice> fiat) => PlansEdits(
    fiat: fiat,
    ln: ln,
    enableFiat: enableFiat,
    enableLn: enableLn,
  );

  PlansEdits withLn(List<YakiProPrice> ln) => PlansEdits(
    fiat: fiat,
    ln: ln,
    enableFiat: enableFiat,
    enableLn: enableLn,
  );

  PlansEdits withFiatEnabled(bool? isEnabled) =>
      PlansEdits(fiat: fiat, ln: ln, enableFiat: isEnabled, enableLn: enableLn);

  PlansEdits withLnEnabled(bool? isEnabled) => PlansEdits(
    fiat: fiat,
    ln: ln,
    enableFiat: enableFiat,
    enableLn: isEnabled,
  );

  @override
  List<Object?> get props => [fiat, ln, enableFiat, enableLn];
}

class PlansState extends Equatable {
  final PlansStatus status;

  /// As saved, without [edits].
  final YakiProPlans plans;
  final PlansEdits edits;
  final YakiProProviderAccount? provider;
  final String? errorMessage;
  final bool isLightningKnown;
  final bool isFiatKnown;

  /// What subscribers see is not what was saved, so it has to be sent again.
  final bool needsPublish;

  const PlansState({
    this.status = PlansStatus.initial,
    this.plans = const YakiProPlans(),
    this.edits = const PlansEdits(),
    this.provider,
    this.errorMessage,
    this.isLightningKnown = true,
    this.isFiatKnown = true,
    this.needsPublish = false,
  });

  bool get isSetup => provider?.isSetup ?? false;

  bool get isFiatEnabled => edits.enableFiat ?? plans.isFiatEnabled;
  bool get isLnEnabled => edits.enableLn ?? plans.isLnEnabled;
  List<YakiProPrice> get fiat => [...plans.fiat, ...edits.fiat];
  List<YakiProPrice> get ln => [...plans.ln, ...edits.ln];

  bool get hasChangesToSave =>
      needsPublish ||
      edits.fiat.isNotEmpty ||
      edits.ln.isNotEmpty ||
      isFiatEnabled != plans.isFiatEnabled ||
      isLnEnabled != plans.isLnEnabled;

  PlansState copyWith({
    PlansStatus? status,
    YakiProPlans? plans,
    PlansEdits? edits,
    YakiProProviderAccount? provider,
    String? errorMessage,
    bool? isLightningKnown,
    bool? isFiatKnown,
    bool? needsPublish,
  }) {
    return PlansState(
      status: status ?? this.status,
      plans: plans ?? this.plans,
      edits: edits ?? this.edits,
      provider: provider ?? this.provider,
      errorMessage: errorMessage ?? this.errorMessage,
      isLightningKnown: isLightningKnown ?? this.isLightningKnown,
      isFiatKnown: isFiatKnown ?? this.isFiatKnown,
      needsPublish: needsPublish ?? this.needsPublish,
    );
  }

  @override
  List<Object?> get props => [
    status,
    plans,
    edits,
    provider,
    errorMessage,
    isLightningKnown,
    isFiatKnown,
    needsPublish,
  ];
}
