import 'package:equatable/equatable.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../utils/constants.dart';
import 'creator_community_data.dart';

/// In the order the list shows them.
enum CommunityAccess { subscribers, inviteOnly, public }

String communityLink(GroupId groupId, String relayKey, {String? inviteCode}) =>
    '${baseUrl}communities/'
    '${GroupLink.build(groupId, relayKey, inviteCode: inviteCode)}';

class CreatorCommunity extends Equatable {
  const CreatorCommunity({
    required this.groupId,
    this.info,
    this.membersCount,
    this.isForSubscribers = false,
    this.data,
    this.staff,
  });

  final GroupId groupId;
  final GroupInfo? info;
  final int? membersCount;
  final bool isForSubscribers;
  final CreatorCommunityData? data;

  /// Admins and moderators, who stay when their own subscription ends. Null
  /// while the relay has not shown them.
  final Set<String>? staff;

  String get name {
    final name = info?.name.trim() ?? '';
    return name.isEmpty ? groupId.id : name;
  }

  String get picture => info?.picture.trim() ?? '';

  /// Null while the relay has not said what kind of community this is.
  CommunityAccess? get access {
    if (isForSubscribers) return CommunityAccess.subscribers;
    final info = this.info;
    if (info == null) return null;
    return info.isClosed || info.isPrivate
        ? CommunityAccess.inviteOnly
        : CommunityAccess.public;
  }

  /// Null while the relay has not described the community: the link needs the
  /// relay's own key, which signs that description.
  String? get yakiHonneLink {
    final relayKey = info?.event?.pubkey;
    return relayKey == null ? null : communityLink(groupId, relayKey);
  }

  int get changes => isForSubscribers ? data?.changes ?? 0 : 0;

  CreatorCommunity withStatus({
    required bool isForSubscribers,
    required CreatorCommunityData? data,
  }) => CreatorCommunity(
    groupId: groupId,
    info: info,
    membersCount: membersCount,
    isForSubscribers: isForSubscribers,
    data: data,
    staff: staff,
  );

  CreatorCommunity withDetails({
    GroupInfo? info,
    int? membersCount,
    Set<String>? staff,
  }) => CreatorCommunity(
    groupId: groupId,
    info: info ?? this.info,
    membersCount: membersCount ?? this.membersCount,
    isForSubscribers: isForSubscribers,
    data: data,
    staff: staff ?? this.staff,
  );

  static int compare(CreatorCommunity a, CreatorCommunity b) {
    int rank(CreatorCommunity c) =>
        c.access?.index ?? CommunityAccess.values.length;
    final byAccess = rank(a).compareTo(rank(b));
    if (byAccess != 0) return byAccess;
    final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
    return byName != 0
        ? byName
        : a.groupId.toString().compareTo(b.groupId.toString());
  }

  @override
  List<Object?> get props => [
    groupId,
    info?.event?.id,
    membersCount,
    isForSubscribers,
    data,
    staff,
  ];
}
