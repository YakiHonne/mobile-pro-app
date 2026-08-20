// Ported from mobile-app/lib/models/points_system_models.dart
// Uses /api/v1/yaki-chest/stats endpoint.

import 'dart:math' as math;

import '../utils/assets_images_icons.dart';

// ── Level helpers ─────────────────────────────────────────────────────────────

int getCurrentLevel(int xp) {
  return ((1 + math.sqrt(1 + (100 * xp) / 50)) / 2).floor();
}

// ── Models ────────────────────────────────────────────────────────────────────

class PointStandard {
  final String id;
  final int count;
  final int cooldown;
  final String displayName;
  final List<int> points;

  PointStandard({
    required this.id,
    required this.count,
    required this.cooldown,
    required this.displayName,
    required this.points,
  });

  factory PointStandard.fromMapEntry(MapEntry<String, dynamic> e) {
    return PointStandard(
      id: e.key,
      count: e.value['count'] as int? ?? 0,
      cooldown: e.value['cooldown'] as int? ?? 0,
      displayName: e.value['display_name'] as String? ?? '',
      points: List<int>.from(e.value['points'] ?? []),
    );
  }
}

class PointSystemTier {
  final int volume;
  final int min;
  final int max;
  final String displayName;
  final List<String> description;
  final int level;
  final String icon;

  PointSystemTier({
    required this.volume,
    required this.min,
    required this.max,
    required this.displayName,
    required this.description,
    required this.level,
    required this.icon,
  });

  factory PointSystemTier.fromMap(Map<String, dynamic> map, int level) {
    final volume = map['volume'] as int? ?? 0;
    return PointSystemTier(
      volume: volume,
      min: map['min'] as int? ?? 0,
      max: map['max'] as int? ?? -1,
      displayName: map['display_name'] as String? ?? '',
      description: List<String>.from(map['description'] ?? []),
      level: level,
      icon: volume == 1
          ? Images.bronzeTier
          : volume == 2
          ? Images.silverTier
          : volume == 3
          ? Images.goldTier
          : Images.platinumTier,
    );
  }

  bool get isUnlocked => level >= min && (max == -1 || level <= max);
  int get levelsToNextTier => isUnlocked ? 0 : min - level;
}

class PointAction {
  final String actionId;
  final int currentPoints;
  final int count;
  final int allTimePoints;
  final DateTime lastUpdated;

  PointAction({
    required this.actionId,
    required this.currentPoints,
    required this.count,
    required this.allTimePoints,
    required this.lastUpdated,
  });

  factory PointAction.fromMap(Map<String, dynamic> map) {
    return PointAction(
      actionId: map['action'] as String? ?? '',
      currentPoints: map['current_points'] as int? ?? 0,
      count: map['count'] as int? ?? 0,
      allTimePoints: map['all_time_points'] as int? ?? 0,
      lastUpdated: DateTime.fromMillisecondsSinceEpoch(
        ((map['last_updated'] as int? ?? 0)) * 1000,
      ),
    );
  }
}

class UserGlobalStats {
  final String pubkey;
  final int xp;
  final DateTime lastUpdated;
  final Map<String, PointAction> actions;
  final Map<String, PointStandard> onetimePointStandards;
  final Map<String, PointStandard> repeatedPointStandards;
  final Map<String, PointSystemTier> pointSystemTiers;
  final int currentPoints;
  final DateTime currentPointsLastUpdated;

  UserGlobalStats({
    required this.pubkey,
    required this.xp,
    required this.lastUpdated,
    required this.actions,
    required this.onetimePointStandards,
    required this.repeatedPointStandards,
    required this.pointSystemTiers,
    required this.currentPoints,
    required this.currentPointsLastUpdated,
  });

  int currentLevel() => getCurrentLevel(xp);

  factory UserGlobalStats.fromMap(Map<String, dynamic> map) {
    final userStat = map['user_stats'] as Map<String, dynamic>? ?? {};
    final Map<String, PointAction> actions = {};
    final Map<String, PointSystemTier> tiers = {};

    // Parse actions
    final rawActions = userStat['actions'] as List? ?? [];
    for (final e in rawActions) {
      final action = PointAction.fromMap(e as Map<String, dynamic>);
      actions[action.actionId] = action;
    }

    // Parse tiers
    final rawTiers = map['tiers'] as List? ?? [];
    final level = getCurrentLevel(userStat['xp'] as int? ?? 0);
    for (final e in rawTiers) {
      final tier = PointSystemTier.fromMap(e as Map<String, dynamic>, level);
      tiers[tier.displayName] = tier;
    }

    // Parse standards
    final rawStandards =
        map['platform_standards'] as Map<String, dynamic>? ?? {};
    final Map<String, PointStandard> oPS = {};
    final Map<String, PointStandard> rPS = {};
    for (final e in rawStandards.entries) {
      final standard = PointStandard.fromMapEntry(e);
      if (standard.count != 0) {
        oPS[standard.id] = standard;
      } else {
        rPS[standard.id] = standard;
      }
    }

    final currentPointsMap =
        userStat['current_points'] as Map<String, dynamic>? ?? {};

    return UserGlobalStats(
      pubkey: userStat['pubkey'] as String? ?? '',
      xp: userStat['xp'] as int? ?? 0,
      lastUpdated: DateTime.fromMillisecondsSinceEpoch(
        ((userStat['last_updated'] as int? ?? 0)) * 1000,
      ),
      actions: actions,
      onetimePointStandards: oPS,
      repeatedPointStandards: rPS,
      pointSystemTiers: tiers,
      currentPoints: currentPointsMap['points'] as int? ?? 0,
      currentPointsLastUpdated: DateTime.fromMillisecondsSinceEpoch(
        ((currentPointsMap['last_updated'] as int? ?? 0)) * 1000,
      ),
    );
  }
}

class Chart {
  final PointStandard standard;
  final PointAction? action;

  Chart({required this.standard, this.action});
}

class YakiProPointsConfig {
  final int subscriptionBasicCost;
  final int subscriptionPremiumCost;
  final int paidNoteFree;
  final int paidNoteBasic;
  final int redeemCodeCost;
  final int redeemCodeLimit;
  final int redeemCodePeriodDays;
  final int redeemCodeMonthlyLimit;

  const YakiProPointsConfig({
    required this.subscriptionBasicCost,
    required this.subscriptionPremiumCost,
    required this.paidNoteFree,
    required this.paidNoteBasic,
    required this.redeemCodeCost,
    required this.redeemCodeLimit,
    required this.redeemCodePeriodDays,
    required this.redeemCodeMonthlyLimit,
  });

  factory YakiProPointsConfig.fromJson(Map<String, dynamic> j) {
    final sub = j['subscription'] as Map<String, dynamic>? ?? {};
    final pn = j['paid_note'] as Map<String, dynamic>? ?? {};
    final rc = j['redeem_code'] as Map<String, dynamic>? ?? {};
    return YakiProPointsConfig(
      subscriptionBasicCost: (sub['basic'] as num?)?.toInt() ?? 10000,
      subscriptionPremiumCost: (sub['premium'] as num?)?.toInt() ?? 20000,
      paidNoteFree: (pn['free'] as num?)?.toInt() ?? 800,
      paidNoteBasic: (pn['basic'] as num?)?.toInt() ?? 400,
      redeemCodeCost: (rc['cost'] as num?)?.toInt() ?? 1000,
      redeemCodeLimit: (rc['limit'] as num?)?.toInt() ?? 1,
      redeemCodePeriodDays: (rc['period_days'] as num?)?.toInt() ?? 7,
      redeemCodeMonthlyLimit: (rc['monthly_limit'] as num?)?.toInt() ?? 4,
    );
  }
}
