import 'dart:convert';

import 'package:equatable/equatable.dart';

class ZapSplit extends Equatable {
  final String pubkey;
  final int percentage;

  const ZapSplit({required this.pubkey, required this.percentage});

  @override
  List<Object?> get props => [pubkey, percentage];

  ZapSplit copyWith({String? pubkey, int? percentage}) {
    return ZapSplit(
      pubkey: pubkey ?? this.pubkey,
      percentage: percentage ?? this.percentage,
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{'pubkey': pubkey, 'percentage': percentage};
  }

  factory ZapSplit.fromMap(Map<String, dynamic> map) {
    return ZapSplit(
      pubkey: map['pubkey'] as String,
      percentage: map['percentage'] as int,
    );
  }

  String toJson() => json.encode(toMap());

  factory ZapSplit.fromJson(String source) =>
      ZapSplit.fromMap(json.decode(source) as Map<String, dynamic>);
}
