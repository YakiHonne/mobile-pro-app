part of 'yaki_points_cubit.dart';

enum YakiPointsStatus { initial, loading, loaded, error }

class YakiPointsState extends Equatable {
  final YakiPointsStatus status;
  final UserGlobalStats? userGlobalStats;
  final int currentXp;
  final int currentLevel;
  final int additionalXp;
  final int currentLevelXp;
  final int nextLevelXp;
  final double percentage;
  final int consumablePoints;

  const YakiPointsState({
    this.status = YakiPointsStatus.initial,
    this.userGlobalStats,
    this.currentXp = 0,
    this.currentLevel = 0,
    this.additionalXp = 0,
    this.currentLevelXp = 0,
    this.nextLevelXp = 0,
    this.percentage = 0,
    this.consumablePoints = 0,
  });

  YakiPointsState copyWith({
    YakiPointsStatus? status,
    UserGlobalStats? userGlobalStats,
    int? currentXp,
    int? currentLevel,
    int? additionalXp,
    int? currentLevelXp,
    int? nextLevelXp,
    double? percentage,
    int? consumablePoints,
  }) {
    return YakiPointsState(
      status: status ?? this.status,
      userGlobalStats: userGlobalStats ?? this.userGlobalStats,
      currentXp: currentXp ?? this.currentXp,
      currentLevel: currentLevel ?? this.currentLevel,
      additionalXp: additionalXp ?? this.additionalXp,
      currentLevelXp: currentLevelXp ?? this.currentLevelXp,
      nextLevelXp: nextLevelXp ?? this.nextLevelXp,
      percentage: percentage ?? this.percentage,
      consumablePoints: consumablePoints ?? this.consumablePoints,
    );
  }

  @override
  List<Object?> get props => [
    status,
    userGlobalStats,
    currentXp,
    currentLevel,
    additionalXp,
    currentLevelXp,
    nextLevelXp,
    percentage,
    consumablePoints,
  ];
}
