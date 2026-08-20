part of 'analytics_cubit.dart';

enum SyncPhase { idle, connecting, backfill, delta, live, error }

class AnalyticsState extends Equatable {
  final SyncPhase phase;

  /// 0-100, fractional: backfill slice bands are well under a point wide,
  /// so an int would round a whole slice to one value and read as stuck.
  final double syncPercent;
  final String syncMessage;
  final ProfileStats? stats;
  final List<ContentStat> topContent;
  final List<ContentStat> allContent;
  final int lastSyncedAt;

  const AnalyticsState({
    this.phase = SyncPhase.idle,
    this.syncPercent = 0,
    this.syncMessage = '',
    this.stats,
    this.topContent = const [],
    this.allContent = const [],
    this.lastSyncedAt = 0,
  });

  bool get isSyncing =>
      phase == SyncPhase.connecting ||
      phase == SyncPhase.backfill ||
      phase == SyncPhase.delta;
  bool get hasData => stats != null;

  AnalyticsState copyWith({
    SyncPhase? phase,
    double? syncPercent,
    String? syncMessage,
    ProfileStats? stats,
    List<ContentStat>? topContent,
    List<ContentStat>? allContent,
    int? lastSyncedAt,
  }) => AnalyticsState(
    phase: phase ?? this.phase,
    syncPercent: syncPercent ?? this.syncPercent,
    syncMessage: syncMessage ?? this.syncMessage,
    stats: stats ?? this.stats,
    topContent: topContent ?? this.topContent,
    allContent: allContent ?? this.allContent,
    lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
  );

  @override
  List<Object?> get props => [
    phase,
    syncPercent,
    syncMessage,
    stats,
    topContent,
    allContent,
    lastSyncedAt,
  ];
}
