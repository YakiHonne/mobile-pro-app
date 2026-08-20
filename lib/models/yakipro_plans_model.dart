import 'package:equatable/equatable.dart';

class YakiProPrice extends Equatable {
  final String? id;
  final String name;
  final double amount;
  final String interval;
  final String? currency;
  final double discount;

  const YakiProPrice({
    this.id,
    required this.name,
    required this.amount,
    required this.interval,
    this.currency,
    this.discount = 0,
  });

  factory YakiProPrice.fromJson(Map<String, dynamic> json) {
    return YakiProPrice(
      id: json['id'] as String?,
      name: json['name'] as String? ?? '',
      amount: (json['amount'] as num?)?.toDouble() ?? 0,
      interval: json['interval'] as String? ?? 'month',
      currency: json['currency'] as String?,
      discount: (json['discount'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    'name': name,
    'amount': amount,
    'interval': interval,
    if (currency != null) 'currency': currency,
    'discount': discount,
  };

  @override
  List<Object?> get props => [id, name, amount, interval, currency, discount];
}

class YakiProProviderAccount extends Equatable {
  final String? id;
  final String? country;
  final bool chargesEnabled;
  final bool detailsSubmitted;
  final bool isSetup;

  const YakiProProviderAccount({
    this.id,
    this.country,
    this.chargesEnabled = false,
    this.detailsSubmitted = false,
    this.isSetup = false,
  });

  factory YakiProProviderAccount.fromJson(Map<String, dynamic> json) {
    final chargesEnabled = json['charges_enabled'] as bool? ?? false;
    final detailsSubmitted = json['details_submitted'] as bool? ?? false;
    return YakiProProviderAccount(
      id: json['account_id'] as String? ?? json['id'] as String?,
      country: json['country'] as String?,
      chargesEnabled: chargesEnabled,
      detailsSubmitted: detailsSubmitted,
      // API may omit is_setup; derive it from Stripe's own fields as fallback
      isSetup:
          json['is_setup'] as bool? ?? (chargesEnabled && detailsSubmitted),
    );
  }

  @override
  List<Object?> get props => [
    id,
    country,
    chargesEnabled,
    detailsSubmitted,
    isSetup,
  ];
}

class YakiProPlans extends Equatable {
  final List<YakiProPrice> fiat;
  final List<YakiProPrice> crypto;
  final List<YakiProPrice> ln;
  final bool isFiatEnabled;
  final bool isCryptoEnabled;
  final bool isLnEnabled;
  final String? fiatCurrency;

  const YakiProPlans({
    this.fiat = const [],
    this.crypto = const [],
    this.ln = const [],
    this.isFiatEnabled = false,
    this.isCryptoEnabled = false,
    this.isLnEnabled = false,
    this.fiatCurrency,
  });

  @override
  List<Object?> get props => [
    fiat,
    crypto,
    ln,
    isFiatEnabled,
    isCryptoEnabled,
    isLnEnabled,
    fiatCurrency,
  ];
}
