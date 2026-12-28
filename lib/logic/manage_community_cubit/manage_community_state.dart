part of 'manage_community_cubit.dart';

enum ManageResult {
  done,
  refused,
  signInNeeded,
  notSigned,
  noAnswer,
  notAllowed,
  alreadyMember,

  /// Old messages become readable, so the user has to agree first.
  confirmPublic,

  /// Something this depends on is not known. Nothing was changed.
  notLoaded,

  /// The subscription could not be read. Nothing was deleted.
  plansUnknown,

  /// Deleted, but still listed in the subscription.
  stillInPlans,
}

enum ManageTask { info, access, addMember, member, invite, delete }

enum ManageStatus { loading, ready, failed }

enum CommunityPostType {
  polls([EventKind.NIP88_POLL, EventKind.NIP88_POLL_RESPONSE]),
  events([
    EventKind.CALENDAR_TIME_EVENT,
    EventKind.CALENDAR_DATE_EVENT,
    EventKind.CALENDAR_RSVP,
  ]),
  zapGoals([EventKind.ZAP_GOAL]),
  reactions([EventKind.REACTION]);

  const CommunityPostType(this.kinds);

  final List<int> kinds;

  bool isAllowedBy(GroupInfo? info) => info?.allowsKind(kinds.first) ?? true;
}

class CommunityInvite extends Equatable {
  const CommunityInvite({
    required this.code,
    required this.createdAt,
    required this.isShared,
  });

  final String code;

  /// Seconds.
  final int createdAt;

  /// Made here to share, so certainly not one kept for a subscriber.
  final bool isShared;

  DateTime get date => DateTime.fromMillisecondsSinceEpoch(createdAt * 1000);

  @override
  List<Object?> get props => [code, createdAt, isShared];
}

/// What the user changed. Null where nothing was touched.
class CommunityInfoEdits extends Equatable {
  const CommunityInfoEdits({this.name, this.about, this.picture, this.banner});

  final String? name;
  final String? about;
  final String? picture;
  final String? banner;

  CommunityInfoEdits copyWith({
    String? name,
    String? about,
    String? picture,
    String? banner,
  }) => CommunityInfoEdits(
    name: name ?? this.name,
    about: about ?? this.about,
    picture: picture ?? this.picture,
    banner: banner ?? this.banner,
  );

  /// Keeps what was changed again while [saved] was on its way.
  CommunityInfoEdits without(CommunityInfoEdits saved) => CommunityInfoEdits(
    name: name == saved.name ? null : name,
    about: about == saved.about ? null : about,
    picture: picture == saved.picture ? null : picture,
    banner: banner == saved.banner ? null : banner,
  );

  @override
  List<Object?> get props => [name, about, picture, banner];
}

class CommunityAccessEdits extends Equatable {
  const CommunityAccessEdits({this.isInviteOnly, this.posts = const {}});

  final bool? isInviteOnly;
  final Map<CommunityPostType, bool> posts;

  CommunityAccessEdits without(CommunityAccessEdits saved) =>
      CommunityAccessEdits(
        isInviteOnly: isInviteOnly == saved.isInviteOnly ? null : isInviteOnly,
        posts: {
          for (final MapEntry(:key, :value) in posts.entries)
            if (saved.posts[key] != value) key: value,
        },
      );

  @override
  List<Object?> get props => [isInviteOnly, posts];
}

class ManageCommunityState extends Equatable {
  const ManageCommunityState({
    this.status = ManageStatus.loading,
    this.info,
    this.admins,
    this.members,
    this.infoEdits = const CommunityInfoEdits(),
    this.accessEdits = const CommunityAccessEdits(),
    this.task,
    this.target,
    this.invites = const [],
    this.invitesStatus = ManageStatus.loading,
  });

  static const moderatorRole = 'moderator';

  final ManageStatus status;
  final GroupInfo? info;
  final GroupAdmins? admins;
  final GroupMembers? members;
  final CommunityInfoEdits infoEdits;
  final CommunityAccessEdits accessEdits;
  final ManageTask? task;

  /// Whose role or membership [task] changes.
  final String? target;

  /// Every code on the relay, also those kept for subscribers.
  final List<CommunityInvite> invites;
  final ManageStatus invitesStatus;

  bool get isBusy => task != null;

  bool get needsInvite => info?.isClosed ?? false;

  bool isAllowed(CommunityPostType type) =>
      accessEdits.posts[type] ?? type.isAllowedBy(info);

  bool get canSaveInfo {
    final info = this.info;
    return !isBusy &&
        info != null &&
        (_differs(infoEdits.name?.trim(), info.name) ||
            _differs(infoEdits.about?.trim(), info.about) ||
            _differs(infoEdits.picture, info.picture) ||
            _differs(infoEdits.banner, info.banner)) &&
        (infoEdits.name ?? info.name).trim().isNotEmpty;
  }

  bool get canSaveAccess {
    final info = this.info;
    return !isBusy &&
        info != null &&
        (_differs(
              accessEdits.isInviteOnly,
              info.type != CommunityType.public,
            ) ||
            accessEdits.posts.entries.any(
              (e) => e.key.isAllowedBy(info) != e.value,
            ));
  }

  static bool _differs(Object? edited, Object current) =>
      edited != null && edited != current;

  List<String> rolesOf(String pubkey) => admins?.rolesOf(pubkey) ?? const [];

  bool isModerator(String? pubkey) =>
      pubkey != null && (admins?.isAdmin(pubkey) ?? false);

  /// Listed without a role counts as admin.
  bool isAdmin(String? pubkey) {
    if (!isModerator(pubkey)) return false;
    final roles = rolesOf(pubkey!);
    return roles.isEmpty || roles.any((role) => role != moderatorRole);
  }

  bool isListed(String pubkey) =>
      (members?.contains(pubkey) ?? false) || isModerator(pubkey);

  bool canSetRoles(String? pubkey, String target) =>
      isAdmin(pubkey) && target != pubkey;

  bool canRemove(String? pubkey, String target) =>
      target != pubkey &&
      (isAdmin(pubkey) || (isModerator(pubkey) && !isModerator(target)));

  /// Admins, then moderators, then everyone else.
  List<String> get people {
    final listed = admins?.pubkeys ?? const <String>[];
    return {...listed.where(isAdmin), ...listed, ...?members?.pubkeys}.toList();
  }

  ManageCommunityState copyWith({
    ManageStatus? status,
    GroupInfo? info,
    GroupAdmins? admins,
    GroupMembers? members,
    CommunityInfoEdits? infoEdits,
    CommunityAccessEdits? accessEdits,
    List<CommunityInvite>? invites,
    ManageStatus? invitesStatus,
  }) => ManageCommunityState(
    status: status ?? this.status,
    info: info ?? this.info,
    admins: admins ?? this.admins,
    members: members ?? this.members,
    infoEdits: infoEdits ?? this.infoEdits,
    accessEdits: accessEdits ?? this.accessEdits,
    task: task,
    target: target,
    invites: invites ?? this.invites,
    invitesStatus: invitesStatus ?? this.invitesStatus,
  );

  ManageCommunityState withTask(ManageTask? task, [String? target]) =>
      ManageCommunityState(
        status: status,
        info: info,
        admins: admins,
        members: members,
        infoEdits: infoEdits,
        accessEdits: accessEdits,
        task: task,
        target: target,
        invites: invites,
        invitesStatus: invitesStatus,
      );

  @override
  List<Object?> get props => [
    status,
    info?.event?.id,
    admins,
    members,
    infoEdits,
    accessEdits,
    task,
    target,
    invites,
    invitesStatus,
  ];
}
