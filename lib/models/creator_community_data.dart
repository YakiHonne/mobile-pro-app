import 'package:equatable/equatable.dart';
import 'package:nostr_core_enhanced/models/models.dart';

/// Someone our API wants added to, or removed from, a community.
class CommunityPerson extends Equatable {
  const CommunityPerson({
    required this.pubkey,
    required this.at,
    this.isDue = false,
  });

  final String pubkey;

  /// Seconds: waiting since, or subscription ended at.
  final int at;

  /// Whether the days the creator allows after a subscription have passed.
  final bool isDue;

  @override
  List<Object?> get props => [pubkey, at, isDue];
}

/// What our API knows about one subscriber community.
class CreatorCommunityData extends Equatable {
  const CreatorCommunityData({
    required this.groupId,
    this.isAutoSync = true,
    this.graceDays = 0,
    this.freeCodes = 0,
    this.waiting = const [],
    this.ended = const [],
    this.isRegistered = true,
  });

  /// In the subscription, but our API never got codes for it.
  const CreatorCommunityData.unregistered(GroupId groupId)
    : this(groupId: groupId, isRegistered: false);

  static const int fullCodes = 10;

  final GroupId groupId;
  final bool isAutoSync;
  final int graceDays;
  final int freeCodes;
  final List<CommunityPerson> waiting;
  final List<CommunityPerson> ended;

  /// Its settings can only be saved after its first codes.
  final bool isRegistered;

  bool get hasPeopleToSync => waiting.isNotEmpty || dueCount > 0;

  int get dueCount => ended.where((p) => p.isDue).length;

  int get missingCodes => freeCodes >= fullCodes ? 0 : fullCodes - freeCodes;

  /// One per event a sync would send: add, remove, new invites.
  int get changes => [
    waiting.isNotEmpty,
    dueCount > 0,
    missingCodes > 0,
  ].where((isNeeded) => isNeeded).length;

  CreatorCommunityData withSettings({bool? isAutoSync, int? graceDays}) =>
      CreatorCommunityData(
        groupId: groupId,
        isAutoSync: isAutoSync ?? this.isAutoSync,
        graceDays: graceDays ?? this.graceDays,
        freeCodes: freeCodes,
        waiting: waiting,
        ended: ended,
        isRegistered: isRegistered,
      );

  CreatorCommunityData withoutEnded(Set<String> staff) =>
      ended.any((person) => staff.contains(person.pubkey))
      ? CreatorCommunityData(
          groupId: groupId,
          isAutoSync: isAutoSync,
          graceDays: graceDays,
          freeCodes: freeCodes,
          waiting: waiting,
          ended: [
            for (final person in ended)
              if (!staff.contains(person.pubkey)) person,
          ],
          isRegistered: isRegistered,
        )
      : this;

  static CreatorCommunityData? fromJson(Object? json) {
    if (json is! Map) return null;
    final relay = json['relay'];
    final id = json['group_id'];
    if (relay is! String || id is! String || relay.isEmpty || id.isEmpty) {
      return null;
    }
    final settings = json['settings'];
    final codes = json['codes'];
    return CreatorCommunityData(
      groupId: GroupId(id, relay),
      isAutoSync: settings is! Map || settings['auto_sync'] != false,
      graceDays: settings is Map ? _int(settings['grace_days']) : 0,
      freeCodes: codes is Map ? _int(codes['free']) : 0,
      waiting: _people(json['waiting'], 'since'),
      ended: _people(json['to_remove'], 'ended_at'),
    );
  }

  static List<CommunityPerson> _people(Object? json, String dateKey) => [
    if (json is List)
      for (final item in json)
        if (item is Map && item['pubkey'] is String)
          CommunityPerson(
            pubkey: item['pubkey'] as String,
            at: _int(item[dateKey]),
            isDue: item['due'] == true,
          ),
  ];

  static int _int(Object? value) =>
      value is num ? value.toInt() : int.tryParse('$value') ?? 0;

  @override
  List<Object?> get props => [
    groupId,
    isAutoSync,
    graceDays,
    freeCodes,
    waiting,
    ended,
    isRegistered,
  ];
}

class CreatorCommunitiesData extends Equatable {
  const CreatorCommunitiesData({
    this.communities = const {},
    this.activeSubscribers = const [],
  });

  final Map<GroupId, CreatorCommunityData> communities;
  final List<String> activeSubscribers;

  CreatorCommunitiesData withCommunity(CreatorCommunityData data) =>
      CreatorCommunitiesData(
        communities: {...communities, data.groupId: data},
        activeSubscribers: activeSubscribers,
      );

  static CreatorCommunitiesData? fromJson(Object? json) {
    if (json is! Map || json['communities'] is! List) return null;
    final subscribers = json['active_subscribers'];
    final communities = (json['communities'] as List)
        .map(CreatorCommunityData.fromJson)
        .nonNulls;
    return CreatorCommunitiesData(
      communities: {for (final data in communities) data.groupId: data},
      activeSubscribers: [
        if (subscribers is List)
          for (final item in subscribers)
            if (item is Map && item['pubkey'] is String)
              item['pubkey'] as String,
      ],
    );
  }

  @override
  List<Object?> get props => [communities, activeSubscribers];
}
