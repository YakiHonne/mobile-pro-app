import 'package:equatable/equatable.dart';

class YakiProPointStats extends Equatable {
  final int xp;
  final int consumablePoints;
  final int level;
  final double nextLevelProgress;
  final List<YakiProTier> tiers;
  final List<YakiProPointAction> oneTimeRewards;
  final List<YakiProPointAction> repeatedRewards;

  const YakiProPointStats({
    this.xp = 0,
    this.consumablePoints = 0,
    this.level = 0,
    this.nextLevelProgress = 0,
    this.tiers = const [],
    this.oneTimeRewards = const [],
    this.repeatedRewards = const [],
  });

  factory YakiProPointStats.fromJson(Map<String, dynamic> json) {
    return YakiProPointStats(
      xp: json['xp'] as int? ?? 0,
      consumablePoints: json['consumable_points'] as int? ?? 0,
      level: json['level'] as int? ?? 0,
      nextLevelProgress: (json['next_level_progress'] as num?)?.toDouble() ?? 0,
      tiers:
          (json['tiers'] as List<dynamic>?)
              ?.map((e) => YakiProTier.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      oneTimeRewards:
          (json['one_time_rewards'] as List<dynamic>?)
              ?.map(
                (e) => YakiProPointAction.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [],
      repeatedRewards:
          (json['repeated_rewards'] as List<dynamic>?)
              ?.map(
                (e) => YakiProPointAction.fromJson(e as Map<String, dynamic>),
              )
              .toList() ??
          [],
    );
  }

  @override
  List<Object?> get props => [
    xp,
    consumablePoints,
    level,
    nextLevelProgress,
    tiers,
    oneTimeRewards,
    repeatedRewards,
  ];
}

class YakiProTier extends Equatable {
  final String name;
  final int minXp;
  final int maxXp;
  final bool isCurrent;

  const YakiProTier({
    required this.name,
    required this.minXp,
    required this.maxXp,
    this.isCurrent = false,
  });

  factory YakiProTier.fromJson(Map<String, dynamic> json) {
    return YakiProTier(
      name: json['name'] as String? ?? '',
      minXp: json['min_xp'] as int? ?? 0,
      maxXp: json['max_xp'] as int? ?? 0,
      isCurrent: json['is_current'] as bool? ?? false,
    );
  }

  @override
  List<Object?> get props => [name, minXp, maxXp, isCurrent];
}

class YakiProPointAction extends Equatable {
  final String id;
  final String label;
  final int points;
  final bool completed;
  final int? cooldownSeconds;
  final int? lastCompletedAt;

  const YakiProPointAction({
    required this.id,
    required this.label,
    required this.points,
    this.completed = false,
    this.cooldownSeconds,
    this.lastCompletedAt,
  });

  bool get isOnCooldown {
    if (cooldownSeconds == null || lastCompletedAt == null) return false;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return now - lastCompletedAt! < cooldownSeconds!;
  }

  factory YakiProPointAction.fromJson(Map<String, dynamic> json) {
    return YakiProPointAction(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
      points: json['points'] as int? ?? 0,
      completed: json['completed'] as bool? ?? false,
      cooldownSeconds: json['cooldown_seconds'] as int?,
      lastCompletedAt: json['last_completed_at'] as int?,
    );
  }

  @override
  List<Object?> get props => [
    id,
    label,
    points,
    completed,
    cooldownSeconds,
    lastCompletedAt,
  ];
}
