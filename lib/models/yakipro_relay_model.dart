import 'package:equatable/equatable.dart';

class YakiProAllowedRelay extends Equatable {
  final String url;
  final String? accessCode;

  const YakiProAllowedRelay({required this.url, this.accessCode});

  factory YakiProAllowedRelay.fromJson(Map<String, dynamic> json) {
    return YakiProAllowedRelay(
      url: json['url'] as String? ?? json['relay'] as String? ?? '',
      accessCode: json['access_code'] as String?,
    );
  }

  @override
  List<Object?> get props => [url, accessCode];
}

class YakiProSubscriber extends Equatable {
  final String pubkey;
  final String? nip05;
  final String? name;
  final String? picture;

  const YakiProSubscriber({
    required this.pubkey,
    this.nip05,
    this.name,
    this.picture,
  });

  @override
  List<Object?> get props => [pubkey, nip05, name, picture];
}
