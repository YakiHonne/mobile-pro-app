import 'package:equatable/equatable.dart';

abstract class BaseEventModel extends Equatable {
  final DateTime createdAt;
  final String pubkey;
  final String id;

  const BaseEventModel({
    required this.createdAt,
    required this.pubkey,
    required this.id,
  });

  @override
  List<Object?> get props => [createdAt, pubkey, id];

  String getScheme();

  Future<String> getSchemeWithRelays();
}
