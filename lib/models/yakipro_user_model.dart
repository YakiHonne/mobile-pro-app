import 'package:equatable/equatable.dart';

class YakiProUser extends Equatable {
  final String id;
  final String pubkey;
  final String plan;
  final bool active;
  final int xp;
  final bool cancelAtPeriodEnd;
  final int lastSubscription;
  final int nextSubscription;
  final int trialEndsAt;
  final bool trialUsed;
  final bool inTrial;
  final bool accessBlocked;
  final String lastPaymentMethod;
  final YakiProNip05 nip05;
  final String username;

  /// Lightning wallet names owned by this account, bare (no `@domain`).
  final List<String> wallets;
  final bool onboarded;
  final List<YakiProUserAction> actions;
  final int currentPoints;

  const YakiProUser({
    required this.id,
    required this.pubkey,
    this.plan = 'basic',
    this.active = false,
    this.xp = 0,
    this.cancelAtPeriodEnd = false,
    this.lastSubscription = 0,
    this.nextSubscription = 0,
    this.trialEndsAt = 0,
    this.trialUsed = false,
    this.inTrial = false,
    this.accessBlocked = false,
    this.lastPaymentMethod = '',
    this.nip05 = const YakiProNip05(),
    this.username = '',
    this.wallets = const [],
    this.onboarded = false,
    this.actions = const [],
    this.currentPoints = 0,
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

  bool get isPro => plan != 'basic' && active;

  /// A paid subscription, trials excluded. Gates the Yaki identity rows.
  /// Uses [isTrialing] rather than [inTrial] so a stale flag with an unexpired
  /// trial period still reads as a trial.
  bool get isActivePaidSub => active && !isTrialing;

  YakiProUser copyWith({
    String? id,
    String? pubkey,
    String? plan,
    bool? active,
    int? xp,
    bool? cancelAtPeriodEnd,
    int? lastSubscription,
    int? nextSubscription,
    int? trialEndsAt,
    bool? trialUsed,
    bool? inTrial,
    bool? accessBlocked,
    String? lastPaymentMethod,
    YakiProNip05? nip05,
    String? username,
    List<String>? wallets,
    bool? onboarded,
    List<YakiProUserAction>? actions,
    int? currentPoints,
  }) {
    return YakiProUser(
      id: id ?? this.id,
      pubkey: pubkey ?? this.pubkey,
      plan: plan ?? this.plan,
      active: active ?? this.active,
      xp: xp ?? this.xp,
      cancelAtPeriodEnd: cancelAtPeriodEnd ?? this.cancelAtPeriodEnd,
      lastSubscription: lastSubscription ?? this.lastSubscription,
      nextSubscription: nextSubscription ?? this.nextSubscription,
      trialEndsAt: trialEndsAt ?? this.trialEndsAt,
      trialUsed: trialUsed ?? this.trialUsed,
      inTrial: inTrial ?? this.inTrial,
      accessBlocked: accessBlocked ?? this.accessBlocked,
      lastPaymentMethod: lastPaymentMethod ?? this.lastPaymentMethod,
      nip05: nip05 ?? this.nip05,
      username: username ?? this.username,
      wallets: wallets ?? this.wallets,
      onboarded: onboarded ?? this.onboarded,
      actions: actions ?? this.actions,
      currentPoints: currentPoints ?? this.currentPoints,
    );
  }

  YakiProUserAction? action(String key) {
    try {
      return actions.firstWhere((a) => a.action == key);
    } catch (_) {
      return null;
    }
  }

  factory YakiProUser.fromJson(Map<String, dynamic> j) {
    final actionsList = (j['actions'] as List<dynamic>? ?? [])
        .map((e) => YakiProUserAction.fromJson(e as Map<String, dynamic>))
        .toList();

    final currentPointsRaw = j['current_points'];
    final int currentPoints;
    if (currentPointsRaw is Map) {
      currentPoints = (currentPointsRaw['points'] as num?)?.toInt() ?? 0;
    } else {
      currentPoints = (currentPointsRaw as num?)?.toInt() ?? 0;
    }

    return YakiProUser(
      id: j['_id'] as String? ?? '',
      pubkey: j['pubkey'] as String? ?? '',
      plan: j['plan'] as String? ?? 'basic',
      active: j['active'] as bool? ?? false,
      xp: (j['xp'] as num?)?.toInt() ?? 0,
      cancelAtPeriodEnd: j['cancel_at_period_end'] as bool? ?? false,
      lastSubscription: (j['last_subscription'] as num?)?.toInt() ?? 0,
      nextSubscription: (j['next_subscription'] as num?)?.toInt() ?? 0,
      trialEndsAt: (j['trial_ends_at'] as num?)?.toInt() ?? 0,
      trialUsed: j['trial_used'] as bool? ?? false,
      inTrial: j['in_trial'] as bool? ?? false,
      accessBlocked: j['access_blocked'] as bool? ?? false,
      lastPaymentMethod: j['last_payment_method'] as String? ?? '',
      nip05: j['nip05'] != null
          ? YakiProNip05.fromJson(j['nip05'] as Map<String, dynamic>)
          : const YakiProNip05(),
      username: j['username'] as String? ?? '',
      wallets: (j['wallets'] as List<dynamic>? ?? [])
          .map(
            // Element shape is unconfirmed, so accept a bare name or an object
            // carrying one, and drop anything that yields neither.
            (e) => e is Map
                ? (e['username'] ?? e['name'] ?? '').toString()
                : e.toString(),
          )
          .map((n) => n.split('@').first)
          .where((n) => n.isNotEmpty)
          .toList(),
      onboarded: j['onboarded'] as bool? ?? false,
      actions: actionsList,
      currentPoints: currentPoints,
    );
  }

  @override
  List<Object?> get props => [
    id,
    pubkey,
    plan,
    active,
    xp,
    cancelAtPeriodEnd,
    lastSubscription,
    nextSubscription,
    trialEndsAt,
    trialUsed,
    inTrial,
    accessBlocked,
    lastPaymentMethod,
    nip05,
    username,
    wallets,
    onboarded,
    actions,
    currentPoints,
  ];
}

class YakiProNip05 extends Equatable {
  final bool isActive;
  final String name;

  const YakiProNip05({this.isActive = false, this.name = ''});

  factory YakiProNip05.fromJson(Map<String, dynamic> j) => YakiProNip05(
    isActive: j['is_active'] as bool? ?? false,
    name: j['name'] as String? ?? '',
  );

  @override
  List<Object?> get props => [isActive, name];
}

class YakiProUserAction extends Equatable {
  final String action;
  final int currentPoints;
  final int allTimePoints;
  final int count;
  final int lastUpdated;

  const YakiProUserAction({
    required this.action,
    this.currentPoints = 0,
    this.allTimePoints = 0,
    this.count = 0,
    this.lastUpdated = 0,
  });

  factory YakiProUserAction.fromJson(Map<String, dynamic> j) =>
      YakiProUserAction(
        action: j['action'] as String? ?? '',
        currentPoints: (j['current_points'] as num?)?.toInt() ?? 0,
        allTimePoints: (j['all_time_points'] as num?)?.toInt() ?? 0,
        count: (j['count'] as num?)?.toInt() ?? 0,
        lastUpdated: (j['last_updated'] as num?)?.toInt() ?? 0,
      );

  @override
  List<Object?> get props => [
    action,
    currentPoints,
    allTimePoints,
    count,
    lastUpdated,
  ];
}
