import 'package:equatable/equatable.dart';

class YakiProSubscriptionStatus extends Equatable {
  final String plan;
  final bool active;
  final bool inTrial;
  final int trialEndsAt;
  final bool accessBlocked;
  final String lastPaymentMethod;
  final int lastSubscription;
  final int nextSubscription;
  final bool cancelAtPeriodEnd;
  final String pendingPlan;
  final int pendingPlanSince;
  final List<YakiProPaymentRecord> history;

  const YakiProSubscriptionStatus({
    this.plan = 'basic',
    this.active = false,
    this.inTrial = false,
    this.trialEndsAt = 0,
    this.accessBlocked = false,
    this.lastPaymentMethod = '',
    this.lastSubscription = 0,
    this.nextSubscription = 0,
    this.cancelAtPeriodEnd = false,
    this.pendingPlan = '',
    this.pendingPlanSince = 0,
    this.history = const [],
  });

  bool get isTrialing {
    if (inTrial) return true;
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return trialEndsAt > now;
  }

  int get trialDaysRemaining {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final diff = trialEndsAt - now;
    return diff > 0 ? (diff / 86400).ceil() : 0;
  }

  bool get hasPendingChange => pendingPlan.isNotEmpty;

  factory YakiProSubscriptionStatus.fromJson(Map<String, dynamic> j) =>
      YakiProSubscriptionStatus(
        plan: j['plan'] as String? ?? 'basic',
        active: j['active'] as bool? ?? false,
        inTrial: j['in_trial'] as bool? ?? false,
        trialEndsAt: (j['trial_ends_at'] as num?)?.toInt() ?? 0,
        accessBlocked: j['access_blocked'] as bool? ?? false,
        lastPaymentMethod: j['last_payment_method'] as String? ?? '',
        lastSubscription: (j['last_subscription'] as num?)?.toInt() ?? 0,
        nextSubscription: (j['next_subscription'] as num?)?.toInt() ?? 0,
        cancelAtPeriodEnd: j['cancel_at_period_end'] as bool? ?? false,
        pendingPlan: j['pending_plan'] as String? ?? '',
        pendingPlanSince: (j['pending_plan_since'] as num?)?.toInt() ?? 0,
        history: (j['history'] as List<dynamic>? ?? [])
            .map(
              (e) => YakiProPaymentRecord.fromJson(e as Map<String, dynamic>),
            )
            .toList(),
      );

  @override
  List<Object?> get props => [
    plan,
    active,
    inTrial,
    trialEndsAt,
    accessBlocked,
    lastPaymentMethod,
    lastSubscription,
    nextSubscription,
    cancelAtPeriodEnd,
    pendingPlan,
    pendingPlanSince,
    history,
  ];
}

class YakiProPaymentRecord extends Equatable {
  final String plan;
  final String lastPaymentMethod;
  final int lastSubscription;

  const YakiProPaymentRecord({
    this.plan = '',
    this.lastPaymentMethod = '',
    this.lastSubscription = 0,
  });

  factory YakiProPaymentRecord.fromJson(Map<String, dynamic> j) =>
      YakiProPaymentRecord(
        plan: j['plan'] as String? ?? '',
        lastPaymentMethod: j['last_payment_method'] as String? ?? '',
        lastSubscription: (j['last_subscription'] as num?)?.toInt() ?? 0,
      );

  @override
  List<Object?> get props => [plan, lastPaymentMethod, lastSubscription];
}

class YakiProUsageItem extends Equatable {
  final String key;
  final String label;
  final String periodType;
  final int limit;
  final double percentage;
  final int resetAt;

  const YakiProUsageItem({
    required this.key,
    required this.label,
    required this.periodType,
    required this.limit,
    required this.percentage,
    required this.resetAt,
  });

  factory YakiProUsageItem.fromJson(String key, Map<String, dynamic> j) =>
      YakiProUsageItem(
        key: key,
        label: j['label'] as String? ?? key,
        periodType: j['period_type'] as String? ?? '',
        limit: (j['limit'] as num?)?.toInt() ?? 0,
        percentage: (j['percentage'] as num?)?.toDouble() ?? 0,
        resetAt: (j['reset_at'] as num?)?.toInt() ?? 0,
      );

  bool get isUnlimited => limit == -1;
  bool get isLocked => limit == 0;

  @override
  List<Object?> get props =>
      [key, label, periodType, limit, percentage, resetAt];
}

const _kUsageOrder = [
  'chat-articles',
  'second-reader',
  'energy-mapper',
  'translate-lt',
  'wallet-creation',
];

class YakiProUsageData extends Equatable {
  final String plan;
  final List<YakiProUsageItem> items;

  const YakiProUsageData({required this.plan, required this.items});

  factory YakiProUsageData.fromJson(Map<String, dynamic> j) {
    final rawUsage = j['usage'];
    final usageMap = rawUsage is Map<String, dynamic> ? rawUsage : const {};
    final items = <YakiProUsageItem>[];
    for (final k in _kUsageOrder) {
      final entry = usageMap[k];
      if (entry is Map<String, dynamic>) {
        items.add(YakiProUsageItem.fromJson(k, entry));
      }
    }
    return YakiProUsageData(
      plan: j['plan'] as String? ?? '',
      items: items,
    );
  }

  @override
  List<Object?> get props => [plan, items];
}

class YakiProRedeemCode {
  final String code;
  final int amount;
  final bool status;
  final String preImage;
  final int reservedAt;

  const YakiProRedeemCode({
    required this.code,
    required this.amount,
    required this.status,
    required this.preImage,
    required this.reservedAt,
  });

  factory YakiProRedeemCode.fromJson(Map<String, dynamic> j) =>
      YakiProRedeemCode(
        code: j['code'] as String? ?? '',
        amount: (j['amount'] as num?)?.toInt() ?? 0,
        status: j['status'] as bool? ?? false,
        preImage: j['preImage'] as String? ?? '',
        reservedAt: (j['reserved_at'] as num?)?.toInt() ?? 0,
      );
}
