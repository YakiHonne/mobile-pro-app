part of 'subscribers_cubit.dart';

enum SubscribersStatus { initial, loading, loaded, error }

enum RelayMemberStatus { unknown, checking, member, notMember }

enum SearchStatus { idle, searching, done }

enum PaymentStatusTone { good, warning, bad, muted }

/// Amounts arrive in major units already — never divide. A zero amount with
/// no currency is a legacy record with a genuinely unknown value.
String formatSubscriptionAmount(double amount, String currency) {
  if (amount == 0 && currency.isEmpty) return '—';
  if (currency == 'sats') {
    return '${NumberFormat.decimalPattern().format(amount)} sats';
  }
  try {
    return NumberFormat.currency(
      symbol: '${currency.toUpperCase()} ',
    ).format(amount);
  } catch (_) {
    return '$amount ${currency.toUpperCase()}';
  }
}

/// Backend statuses beyond the documented paid/failed show up in practice
/// (canceling, canceled, expired, past_due…), so render whatever arrives.
String subscriptionStatusLabel(String status) {
  if (status.isEmpty) return '';
  final words = status.replaceAll('_', ' ');
  return words[0].toUpperCase() + words.substring(1);
}

PaymentStatusTone subscriptionStatusTone(String status) => switch (status) {
  'failed' || 'past_due' || 'unpaid' || 'incomplete' => PaymentStatusTone.bad,
  'canceling' => PaymentStatusTone.warning,
  'canceled' || 'cancelled' || 'expired' => PaymentStatusTone.muted,
  _ => PaymentStatusTone.good,
};

class DirectSubscriber extends Equatable {
  const DirectSubscriber({required this.id, required this.pubkey});

  final String id;
  final String pubkey;

  @override
  List<Object?> get props => [id, pubkey];
}

class PaymentEntry extends Equatable {
  const PaymentEntry({
    required this.amount,
    required this.currency,
    required this.interval,
    required this.status,
    this.displayStatus = '',
    required this.paymentMethod,
    required this.subscribedAt,
    required this.provider,
    required this.subscriberPubkey,
    this.subscriberName = '',
    this.subscriberHandle = '',
    this.subscriberPicture = '',
    this.hostedInvoiceUrl = '',
  });

  factory PaymentEntry.fromMap(Map<String, dynamic> j) {
    final profile = j['subscriber_profile'] as Map<String, dynamic>?;
    final display = profile?['display_name']?.toString() ?? '';
    final name = profile?['name']?.toString() ?? '';

    return PaymentEntry(
      amount: (j['amount'] as num?)?.toDouble() ?? 0,
      currency: j['currency']?.toString() ?? '',
      interval: j['interval']?.toString() ?? '',
      status: j['status']?.toString() ?? '',
      displayStatus: j['display_status']?.toString() ?? '',
      paymentMethod: j['payment_method']?.toString() ?? '',
      subscribedAt: (j['subscribed_at'] as num?)?.toInt() ?? 0,
      provider: j['provider']?.toString() ?? '',
      subscriberPubkey: j['subscriber_pubkey']?.toString() ?? '',
      subscriberName: display.isNotEmpty ? display : name,
      subscriberHandle: name,
      subscriberPicture: profile?['picture']?.toString() ?? '',
      hostedInvoiceUrl: j['hosted_invoice_url']?.toString() ?? '',
    );
  }

  final double amount;
  final String currency;
  final String interval;
  final String status;
  final String displayStatus;
  final String paymentMethod;
  final int subscribedAt;
  final String provider;
  final String subscriberPubkey;
  final String subscriberName;
  final String subscriberHandle;
  final String subscriberPicture;
  final String hostedInvoiceUrl;

  /// Cancelling is scheduled, not immediate — Stripe keeps `status: active`
  /// and only sets the cancel date, so prefer `display_status` when present.
  String get effectiveStatus =>
      displayStatus.isNotEmpty ? displayStatus : status;

  String get statusLabel => subscriptionStatusLabel(effectiveStatus);

  PaymentStatusTone get statusTone => subscriptionStatusTone(effectiveStatus);

  String get formattedAmount => formatSubscriptionAmount(amount, currency);

  @override
  List<Object?> get props => [
    amount,
    currency,
    interval,
    status,
    displayStatus,
    paymentMethod,
    subscribedAt,
    provider,
    subscriberPubkey,
    subscriberName,
    subscriberHandle,
    subscriberPicture,
    hostedInvoiceUrl,
  ];
}

/// One row of `subscribers[]` — a person, deduped across providers, with their
/// own payment history.
class SubscriberSummary extends Equatable {
  const SubscriberSummary({
    required this.pubkey,
    required this.status,
    required this.amount,
    required this.currency,
    required this.interval,
    required this.lastSubscription,
    required this.nextSubscription,
    required this.cancelAt,
    required this.history,
    this.name = '',
    this.handle = '',
    this.picture = '',
  });

  factory SubscriberSummary.fromMap(Map<String, dynamic> j) {
    final profile = j['subscriber_profile'] as Map<String, dynamic>?;
    final display = profile?['display_name']?.toString() ?? '';
    final name = profile?['name']?.toString() ?? '';
    final displayStatus = j['display_status']?.toString() ?? '';

    return SubscriberSummary(
      pubkey: j['subscriber_pubkey']?.toString() ?? '',
      status: displayStatus.isNotEmpty
          ? displayStatus
          : j['status']?.toString() ?? '',
      amount: (j['amount'] as num?)?.toDouble() ?? 0,
      currency: j['currency']?.toString() ?? '',
      interval: j['interval']?.toString() ?? '',
      lastSubscription: (j['last_subscription'] as num?)?.toInt() ?? 0,
      nextSubscription: (j['next_subscription'] as num?)?.toInt() ?? 0,
      cancelAt: (j['cancel_at'] as num?)?.toInt() ?? 0,
      history: ((j['history'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PaymentEntry.fromMap)
          .toList(),
      name: display.isNotEmpty ? display : name,
      handle: name,
      picture: profile?['picture']?.toString() ?? '',
    );
  }

  final String pubkey;
  final String status;
  final double amount;
  final String currency;
  final String interval;
  final int lastSubscription;
  final int nextSubscription;
  final int cancelAt;
  final List<PaymentEntry> history;
  final String name;
  final String handle;
  final String picture;

  String get statusLabel => subscriptionStatusLabel(status);

  PaymentStatusTone get statusTone => subscriptionStatusTone(status);

  String get formattedAmount => formatSubscriptionAmount(amount, currency);

  /// The date the subscription runs to: its scheduled end when cancelling,
  /// otherwise the next renewal, falling back to when it last renewed.
  int get subscriptionDate => cancelAt > 0
      ? cancelAt
      : nextSubscription > 0
      ? nextSubscription
      : lastSubscription;

  /// The provider of the most recent payment — the "payment method" the
  /// subscription is currently running on.
  String get paymentMethod =>
      history.isEmpty ? '' : history.first.paymentMethod;

  @override
  List<Object?> get props => [
    pubkey,
    status,
    amount,
    currency,
    interval,
    lastSubscription,
    nextSubscription,
    cancelAt,
    history,
    name,
    handle,
    picture,
  ];
}

class RelayRow extends Equatable {
  const RelayRow({
    required this.url,
    this.memberStatus = RelayMemberStatus.unknown,
    this.isDelegated = false,
  });

  final String url;
  final RelayMemberStatus memberStatus;
  final bool isDelegated;

  bool get isPremium {
    final info = relayInfoCubit.state.relayInfos[url];
    return info?.nips.contains('63') == true;
  }

  bool get isMembershipRequired {
    final info = relayInfoCubit.state.relayInfos[url];
    return info?.nips.contains('43') == true ||
        info?.nips.contains('63') == true;
  }

  RelayRow copyWith({RelayMemberStatus? memberStatus, bool? isDelegated}) {
    return RelayRow(
      url: url,
      memberStatus: memberStatus ?? this.memberStatus,
      isDelegated: isDelegated ?? this.isDelegated,
    );
  }

  @override
  List<Object?> get props => [url, memberStatus, isDelegated];
}

class SubscribersState extends Equatable {
  const SubscribersState({
    this.status = SubscribersStatus.initial,
    this.hasAccessEvent = false,
    this.isPublishing = false,
    this.gatewayFollowList = const [],
    this.directSubscribers = const [],
    this.payments = const [],
    this.subscriberSummaries = const [],
    this.relayRows = const [],
    this.discoveryRows = const [],
    this.allowedRelaysList = const [],
    this.searchStatus = SearchStatus.idle,
    this.searchResults = const [],
    this.errorMessage,
  });

  final SubscribersStatus status;
  final bool hasAccessEvent;
  final bool isPublishing;
  final List<String> gatewayFollowList;
  final List<DirectSubscriber> directSubscribers;
  final List<PaymentEntry> payments;
  final List<SubscriberSummary> subscriberSummaries;
  final List<RelayRow> relayRows;

  /// Discovered relays, not in the user's list. Kept apart so membership can
  /// be resolved for them without them counting as the user's relays.
  final List<RelayRow> discoveryRows;

  SubscriberSummary? summaryFor(String pubkey) {
    for (final s in subscriberSummaries) {
      if (s.pubkey == pubkey) return s;
    }
    return null;
  }

  final List<String> allowedRelaysList;
  final SearchStatus searchStatus;
  final List<Metadata> searchResults;
  final String? errorMessage;

  SubscribersState copyWith({
    SubscribersStatus? status,
    bool? hasAccessEvent,
    bool? isPublishing,
    List<String>? gatewayFollowList,
    List<DirectSubscriber>? directSubscribers,
    List<PaymentEntry>? payments,
    List<SubscriberSummary>? subscriberSummaries,
    List<RelayRow>? relayRows,
    List<RelayRow>? discoveryRows,
    List<String>? allowedRelaysList,
    SearchStatus? searchStatus,
    List<Metadata>? searchResults,
    String? errorMessage,
  }) {
    return SubscribersState(
      status: status ?? this.status,
      hasAccessEvent: hasAccessEvent ?? this.hasAccessEvent,
      isPublishing: isPublishing ?? this.isPublishing,
      gatewayFollowList: gatewayFollowList ?? this.gatewayFollowList,
      directSubscribers: directSubscribers ?? this.directSubscribers,
      payments: payments ?? this.payments,
      subscriberSummaries: subscriberSummaries ?? this.subscriberSummaries,
      relayRows: relayRows ?? this.relayRows,
      discoveryRows: discoveryRows ?? this.discoveryRows,
      allowedRelaysList: allowedRelaysList ?? this.allowedRelaysList,
      searchStatus: searchStatus ?? this.searchStatus,
      searchResults: searchResults ?? this.searchResults,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    hasAccessEvent,
    isPublishing,
    gatewayFollowList,
    directSubscribers,
    payments,
    subscriberSummaries,
    relayRows,
    discoveryRows,
    allowedRelaysList,
    searchStatus,
    searchResults,
    errorMessage,
  ];
}
