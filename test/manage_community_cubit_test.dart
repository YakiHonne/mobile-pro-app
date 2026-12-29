import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/db/db_wrapper.dart';
import 'package:nostr_core_enhanced/db/nostr_cache_manager.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:nostr_core_enhanced/services/groups_list_service.dart';
import 'package:nostr_core_enhanced/services/group_relay_service.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:yaki_pro/logic/manage_community_cubit/manage_community_cubit.dart';
import 'package:yaki_pro/models/creator_community.dart';
import 'package:yaki_pro/models/creator_plans.dart';
import 'package:yaki_pro/repositories/creator_communities_repository.dart';
import 'package:yaki_pro/repositories/creator_plans_repository.dart';
import 'package:yaki_pro/utils/utils.dart';

import 'support/fake_community_relay.dart';

class _FakeDb implements NostrDB {
  @override
  Future<void> flushEventsSeenRelays(DbWrapper db) async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCore implements NostrCore {
  @override
  NostrDB db = _FakeDb();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Says no to the kinds in [refused].
class _Signer implements EventSigner {
  _Signer(this._signer);

  final EventSigner _signer;
  final Set<int> refused = {};
  final List<int> signed = [];

  @override
  String getPublicKey() => _signer.getPublicKey();

  @override
  bool canSign() => true;

  @override
  bool isGuest() => false;

  @override
  Future<void> sign(Event event) async {
    if (refused.contains(event.kind)) throw StateError('refused');
    signed.add(event.kind);
    await _signer.sign(event);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _bob = 'b' * 64;
final _carol = 'c' * 64;
final _omar = 'd' * 64;

void main() {
  late FakeCommunityRelay relay;
  late _Signer signer;
  late String me;
  late GroupId groupId;
  late CreatorCommunitiesRepository repository;
  late ManageCommunityCubit cubit;
  late bool isForSubscribers;
  late bool arePlansKnown;
  late List<List<String>>? planTags;
  late int failedPublishes;
  late List<Event> published;
  late List<Event> lists;
  late Map<String, List<String>> sharedCodes;
  late List<GroupId> deleted;
  late int plansReplaced;
  late OwnPlans? knownPlans;
  late List<String?> pendingPlans;
  late int failedLists;
  late CreatorCommunity known;
  ManageCommunityCubit? opened;
  CreatorCommunitiesRepository? openedRepository;

  /// What a relay publishes again after a change.
  Map<String, dynamic> describe(int kind, List<List<String>> tags, {int? at}) =>
      relay.event(kind, tags: tags, createdAt: at);

  void setAdmins(Map<String, List<String>> admins) => relay.push(
    describe(39001, [
      for (final entry in admins.entries) ['p', entry.key, ...entry.value],
    ]),
  );

  void setMembers(List<String> members) => relay.push(
    describe(39002, [
      for (final member in members) ['p', member],
    ]),
  );

  void setInfo(List<List<String>> tags) => relay.push(describe(39000, tags));

  List<List<String>> tagsOf(Map<String, dynamic> event) => [
    for (final tag in event['tags'] as List) (tag as List).cast<String>(),
  ];

  List<String> valuesOf(Map<String, dynamic> event, String name) => [
    for (final tag in tagsOf(event))
      if (tag[0] == name) tag.length > 1 ? tag[1] : '',
  ];

  bool has(Map<String, dynamic> event, String name) =>
      tagsOf(event).any((tag) => tag[0] == name);

  /// Applies 9000, 9001, 9002 and 9008 like a real relay.
  void behaveLikeARelay({
    Map<String, List<String>> admins = const {},
    List<String> members = const [],
  }) {
    final roles = {...admins};
    final all = [...members];
    relay.onWrite = (event) {
      final people = tagsOf(event).where((t) => t[0] == 'p');
      switch (event['kind']) {
        case 9002:
          setInfo(tagsOf(event).where((t) => t[0] != 'h').toList());
        case 9000:
          for (final tag in people) {
            if (!all.contains(tag[1])) all.add(tag[1]);
            tag.length > 2
                ? roles[tag[1]] = tag.sublist(2)
                : roles.remove(tag[1]);
          }
          setAdmins(roles);
          setMembers(all);
        case 9001:
          for (final tag in people) {
            all.remove(tag[1]);
            roles.remove(tag[1]);
          }
          setAdmins(roles);
          setMembers(all);
        case 9008:
          relay.stored.removeWhere((e) => (e['kind'] as int) >= 39000);
      }
      return (isAccepted: true, message: '');
    };
  }

  ManageCommunityCubit open({CreatorCommunity? community}) {
    openedRepository = repository = CreatorCommunitiesRepository(
      relays: GroupRelayService(
        createCore: () => NostrCore(db: nc.db, loadRemoteCache: false),
        signer: () => currentSigner,
        autoSignIn: (_) => true,
        isOwnRelay: (_) => true,
        okTimeout: const Duration(milliseconds: 600),
      ),
      lists: GroupsListService(
        fetch: (pubkey) async => GroupsListFetchResult(
          events: [
            Event.withoutSignature(
              kind: EventKind.GROUPS_LIST,
              pubkey: pubkey,
              content: 'secret',
              createdAt: 5,
              tags: [
                ['group', 'g', relay.url, 'Studio'],
                ['group', 'other', 'wss://other.example'],
                ['r', relay.url],
              ],
            ),
          ],
          asked: 1,
          answered: 1,
        ),
        cached: (_) async => null,
        save: (_) async {},
        publish: (event) async {
          lists.add(event);
          return failedLists-- <= 0;
        },
      ),
    );
    return opened = cubit = ManageCommunityCubit(
      community: community ?? CreatorCommunity(groupId: groupId),
      repository: repository,
      plans: CreatorPlansRepository(
        fetch: (creator) async => CreatorPlansFetchResult(
          events: [
            if (planTags case final tags?)
              Event.withoutSignature(
                kind: 30164,
                pubkey: creator,
                content: 'kept',
                createdAt: 1,
                tags: [
                  ['d', 'gateway'],
                  ...tags,
                ],
              ),
          ],
          asked: 2,
          answered: arePlansKnown ? 2 : 0,
        ),
        publish: (event) async {
          published.add(event);
          return failedPublishes-- <= 0;
        },
      ),
      isForSubscribers: () => isForSubscribers,
      knownPlans: () => knownPlans,
      savePendingPlans: (_, event) async => pendingPlans.add(event),
      onChanged: (_, {info, membersCount, staff}) =>
          known = known.withDetails(info: info, membersCount: membersCount),
      onDeleted: deleted.add,
      onPlansPublished: (_) => plansReplaced++,
      sharedCodes: (pubkey, community) =>
          sharedCodes['$pubkey $community'] ?? const [],
      saveSharedCodes: (pubkey, community, codes) async =>
          sharedCodes['$pubkey $community'] = codes,
      updateTimeout: const Duration(milliseconds: 500),
      retryDelay: Duration.zero,
    );
  }

  setUp(() async {
    dotenv.testLoad(fileInput: 'YAKIPRO_GATEWAY_PUBKEY=gateway');
    final keys = Keychain.generate();
    signer = _Signer(Bip340EventSigner(keys.private, keys.public));
    currentSigner = signer;
    me = keys.public;
    nc = _FakeCore();
    relay = await FakeCommunityRelay.start();
    groupId = GroupId('g', relay.url);
    known = CreatorCommunity(groupId: groupId);
    isForSubscribers = false;
    arePlansKnown = true;
    planTags = null;
    failedPublishes = 0;
    published = [];
    lists = [];
    sharedCodes = {};
    deleted = [];
    plansReplaced = 0;
    knownPlans = const OwnPlans.none();
    pendingPlans = [];
    failedLists = 0;
    setInfo([
      ['name', 'Studio'],
      ['about', 'Old'],
      ['picture', 'https://a/p.png'],
    ]);
    setAdmins({
      me: ['admin'],
      _carol: ['moderator'],
    });
    setMembers([me, _bob, _carol]);
    behaveLikeARelay(
      admins: {
        me: ['admin'],
        _carol: ['moderator'],
      },
      members: [me, _bob, _carol],
    );
  });

  tearDown(() async {
    await opened?.close();
    await openedRepository?.dispose();
    opened = null;
    openedRepository = null;
    await relay.stop();
    currentSigner = null;
  });

  test('loads the community and follows changes made elsewhere', () async {
    await open().load();
    expect(cubit.state.status, ManageStatus.ready);
    expect(cubit.state.info?.name, 'Studio');
    expect(cubit.state.people, [me, _carol, _bob]);
    expect(known.membersCount, 3);
    await eventually(
      () => relay.received.where((m) => m[0] == 'REQ').length > 1,
    );
    await Future<void>.delayed(const Duration(milliseconds: 100));
    setInfo([
      ['name', 'Renamed'],
    ]);
    await eventually(() => cubit.state.info?.name == 'Renamed');
    expect(known.name, 'Renamed');
  });

  group('info', () {
    test('changes only what was edited and keeps the rest', () async {
      setInfo([
        ['name', 'Newer name'],
        ['about', 'Old'],
        ['private'],
        ['restricted'],
        ['closed'],
        ['hidden'],
        ['supported_kinds', '9', '11'],
        ['future', 'tag'],
      ]);
      open().setAbout('  New about ');
      expect(await cubit.saveInfo(), ManageResult.done);
      final event = relay.written.single;
      expect(event['kind'], 9002);
      expect(valuesOf(event, 'name'), ['Newer name']);
      expect(valuesOf(event, 'about'), ['New about']);
      for (final flag in ['private', 'restricted', 'closed', 'hidden']) {
        expect(has(event, flag), isTrue, reason: flag);
      }
      expect(valuesOf(event, 'future'), ['tag']);
      expect(
        tagsOf(event).firstWhere((t) => t[0] == 'supported_kinds'),
        containsAll(['9', '11', '9000', '9001', '9002']),
      );
      expect(cubit.state.infoEdits, const CommunityInfoEdits());
      expect(cubit.state.info?.about, 'New about');
      expect(known.info?.about, 'New about');
    });

    test('keeps what was typed while saving', () async {
      open().setName('One');
      final saving = cubit.saveInfo();
      cubit.setName('Two');
      expect(await saving, ManageResult.done);
      expect(valuesOf(relay.written.single, 'name'), ['One']);
      expect(cubit.state.infoEdits.name, 'Two');
      expect(cubit.state.canSaveInfo, isTrue);
    });

    test('cannot save without a name or without changes', () async {
      await open().load();
      expect(cubit.state.canSaveInfo, isFalse);
      cubit.setName('   ');
      expect(cubit.state.canSaveInfo, isFalse);
      cubit.setName('Studio ');
      expect(cubit.state.canSaveInfo, isFalse);
      cubit.setName('Other');
      expect(cubit.state.canSaveInfo, isTrue);
    });
  });

  group('access', () {
    test('invite only and back to public', () async {
      open().setInviteOnly(isInviteOnly: true);
      expect(await cubit.saveAccess(), ManageResult.done);
      expect(has(relay.written.last, 'closed'), isTrue);
      expect(has(relay.written.last, 'restricted'), isTrue);
      expect(has(relay.written.last, 'private'), isFalse);
      expect(valuesOf(relay.written.last, 'about'), ['Old']);

      cubit.setInviteOnly(isInviteOnly: false);
      expect(await cubit.saveAccess(), ManageResult.done);
      expect(has(relay.written.last, 'closed'), isFalse);
      expect(has(relay.written.last, 'restricted'), isFalse);
    });

    test('a private community becomes public only after a yes', () async {
      setInfo([
        ['name', 'Studio'],
        ['private'],
        ['closed'],
      ]);
      open().setInviteOnly(isInviteOnly: false);
      expect(await cubit.saveAccess(), ManageResult.confirmPublic);
      expect(relay.written, isEmpty);
      expect(cubit.state.accessEdits.isInviteOnly, isFalse);
      expect(
        await cubit.saveAccess(isPublicConfirmed: true),
        ManageResult.done,
      );
      expect(has(relay.written.single, 'private'), isFalse);
      expect(has(relay.written.single, 'closed'), isFalse);
    });

    test('nothing becomes public while the plans are unknown', () async {
      setInfo([
        ['name', 'Studio'],
        ['closed'],
      ]);
      knownPlans = null;
      open().setInviteOnly(isInviteOnly: false);
      expect(
        await cubit.saveAccess(isPublicConfirmed: true),
        ManageResult.notLoaded,
      );
      expect(relay.written, isEmpty);
    });

    test('a subscriber community never becomes public here', () async {
      for (final flags in [
        ['private', 'restricted', 'closed'],
        ['closed'],
      ]) {
        isForSubscribers = flags.length == 1;
        setInfo([
          ['name', 'Studio'],
          for (final flag in flags) [flag],
        ]);
        await open().load();
        expect(cubit.isAccessLocked, isTrue);
        cubit
          ..setInviteOnly(isInviteOnly: false)
          ..setPost(CommunityPostType.polls, isAllowed: false);
        expect(
          await cubit.saveAccess(isPublicConfirmed: true),
          ManageResult.done,
        );
        for (final flag in flags) {
          expect(has(relay.written.last, flag), isTrue, reason: flag);
        }
        await cubit.close();
        await repository.dispose();
      }
    });

    test('switches what members can post', () async {
      open().setPost(CommunityPostType.polls, isAllowed: false);
      expect(await cubit.saveAccess(), ManageResult.done);
      final kinds = tagsOf(
        relay.written.last,
      ).firstWhere((t) => t[0] == 'supported_kinds');
      expect(kinds, isNot(contains('${EventKind.NIP88_POLL}')));
      expect(kinds, isNot(contains('${EventKind.NIP88_POLL_RESPONSE}')));
      expect(kinds, contains('${EventKind.REACTION}'));
      expect(cubit.state.isAllowed(CommunityPostType.polls), isFalse);
      expect(cubit.state.canSaveAccess, isFalse);

      cubit.setPost(CommunityPostType.polls, isAllowed: true);
      expect(await cubit.saveAccess(), ManageResult.done);
      expect(cubit.state.isAllowed(CommunityPostType.polls), isTrue);
    });
  });

  group('members', () {
    test('adds someone, and keeps the role of an unlisted admin', () async {
      open();
      expect(await cubit.addMember(_omar), ManageResult.done);
      expect(tagsOf(relay.written.single).firstWhere((t) => t[0] == 'p'), [
        'p',
        _omar,
      ]);
      expect(cubit.state.isListed(_omar), isTrue);
      expect(known.membersCount, 4);
      expect(await cubit.addMember(_omar), ManageResult.alreadyMember);
      expect(await cubit.addMember(_carol), ManageResult.alreadyMember);
      expect(relay.written, hasLength(1));
      expect(cubit.state.rolesOf(_carol), ['moderator']);
    });

    test('changes and removes roles', () async {
      open();
      expect(await cubit.setRole(_bob, 'moderator'), ManageResult.done);
      expect(cubit.state.isModerator(_bob), isTrue);
      expect(cubit.state.isAdmin(_bob), isFalse);
      expect(await cubit.setRole(_bob, 'admin'), ManageResult.done);
      expect(cubit.state.isAdmin(_bob), isTrue);
      expect(await cubit.setRole(_bob, null), ManageResult.done);
      expect(cubit.state.isModerator(_bob), isFalse);
      expect(cubit.state.isListed(_bob), isTrue);
    });

    test('removes someone', () async {
      open();
      expect(await cubit.removeMember(_bob), ManageResult.done);
      expect(relay.written.single['kind'], 9001);
      expect(cubit.state.isListed(_bob), isFalse);
      expect(known.membersCount, 2);
    });

    test('“already” from the relay counts as done', () async {
      open();
      relay.onWrite = (_) => (
        isAccepted: false,
        message: 'duplicate: all targets are members already',
      );
      expect(await cubit.addMember(_omar), ManageResult.done);
      relay.onWrite = (_) => (
        isAccepted: false,
        message: 'duplicate: all targets have left already',
      );
      expect(await cubit.removeMember(_bob), ManageResult.done);
    });

    test('nobody changes their own role or removes themselves', () async {
      open();
      expect(await cubit.setRole(me, null), ManageResult.notAllowed);
      expect(await cubit.removeMember(me), ManageResult.notAllowed);
      expect(relay.written, isEmpty);
    });

    test('a moderator only removes people without a role', () async {
      setAdmins({
        me: ['moderator'],
        _carol: ['moderator'],
      });
      open();
      expect(await cubit.setRole(_bob, 'admin'), ManageResult.notAllowed);
      expect(await cubit.removeMember(_carol), ManageResult.notAllowed);
      expect(await cubit.deleteCommunity(), ManageResult.notAllowed);
      expect(relay.written, isEmpty);
      expect(await cubit.removeMember(_bob), ManageResult.done);
    });
  });

  group('invites', () {
    setUp(
      () => setInfo([
        ['name', 'Studio'],
        ['closed'],
        ['restricted'],
      ]),
    );

    test('one new code per link, remembered as shared', () async {
      open();
      final (:result, :link) = await cubit.createInvite();
      expect(result, ManageResult.done);
      final code = valuesOf(relay.written.single, 'code').single;
      expect(code, matches(RegExp(r'^[0-9a-f]{16}$')));
      expect(link, startsWith('https://yakihonne.com/communities/naddr1'));
      expect(link, endsWith('?invite=$code'));
      final parsed = GroupLink.parse(link!.split('/').last)!;
      expect(parsed.groupId, groupId);
      expect(parsed.relayPubkey, FakeCommunityRelay.self);
      expect(sharedCodes.values.single, [code]);
      expect(cubit.state.invites.single.code, code);
      expect(await cubit.linkOf(cubit.state.invites.single), link);
    });

    test('tells shared links from the codes kept for subscribers', () async {
      isForSubscribers = true;
      relay.stored.add(
        relay.event(
          9009,
          pubkey: me,
          tags: [
            for (var i = 0; i < 10; i++) ['code', 'subscriber$i'],
          ],
        ),
      );
      // A refill of a single code looks exactly like a shared link.
      relay.stored.add(
        relay.event(
          9009,
          pubkey: me,
          tags: [
            ['code', 'refill'],
          ],
        ),
      );
      open();
      final link = (await cubit.createInvite()).link!;
      await cubit.close();
      await repository.dispose();

      open();
      await cubit.loadInvites();
      expect(cubit.state.invitesStatus, ManageStatus.ready);
      expect(cubit.state.invites, hasLength(12));
      expect(cubit.state.invites.where((i) => i.isShared).map((i) => i.code), [
        link.split('=').last,
      ]);
    });

    test('a refused link is neither given nor remembered', () async {
      open();
      relay.onWrite = (_) => (isAccepted: false, message: 'blocked: no');
      final (:result, :link) = await cubit.createInvite();
      expect(result, ManageResult.refused);
      expect(link, isNull);
      expect(sharedCodes, isEmpty);
      expect(cubit.state.invites, isEmpty);
    });

    test('a link without an answer is remembered, not given', () async {
      open();
      relay.isSilent = true;
      final (:result, :link) = await cubit.createInvite();
      expect(result, ManageResult.noAnswer);
      expect(link, isNull);
      expect(sharedCodes.values.single, hasLength(1));
    });

    test('says when they cannot be loaded', () async {
      open();
      await relay.stop();
      await cubit.loadInvites();
      expect(cubit.state.invitesStatus, ManageStatus.failed);
    });
  });

  group('delete', () {
    test('a free community touches no plans, only the own list', () async {
      planTags = [
        ['group', 'other', relay.url],
      ];
      open();
      expect(await cubit.deleteCommunity(), ManageResult.done);
      expect(relay.written.single['kind'], 9008);
      expect(published, isEmpty);
      expect(deleted, [groupId]);
      await eventually(() => lists.isNotEmpty);
      expect(lists.single.content, 'secret');
      expect(lists.single.tags, [
        ['group', 'other', 'wss://other.example'],
      ]);
    });

    test('takes only this community out of the subscription', () async {
      planTags = [
        ['price', 'lightning', 'p1', 'Monthly', '10', 'month'],
        ['group', 'g', '${relay.url}/'],
        ['group', 'other', relay.url],
        ['group', 'g', 'wss://other.example'],
        ['future', 'tag'],
      ];
      open();
      expect(await cubit.deleteCommunity(), ManageResult.done);
      expect(published.single.tags, [
        ['d', 'gateway'],
        ['price', 'lightning', 'p1', 'Monthly', '10', 'month'],
        ['group', 'other', relay.url],
        ['group', 'g', 'wss://other.example'],
        ['future', 'tag'],
      ]);
      expect(published.single.content, 'kept');
      expect(published.single.sig, isNotEmpty);
      expect(plansReplaced, 1);
      // Signed before the community is gone.
      expect(
        signer.signed.indexOf(30164),
        lessThan(signer.signed.indexOf(9008)),
      );
    });

    test('nothing is deleted when the subscription is not known', () async {
      arePlansKnown = false;
      open();
      expect(await cubit.deleteCommunity(), ManageResult.plansUnknown);
      expect(relay.written, isEmpty);
      expect(deleted, isEmpty);
    });

    test('nothing is deleted when a signature is refused', () async {
      planTags = [
        ['group', 'g', relay.url],
      ];
      open();
      for (final kind in [30164, 9008]) {
        signer.refused
          ..clear()
          ..add(kind);
        expect(await cubit.deleteCommunity(), ManageResult.notSigned);
        expect(relay.written, isEmpty);
        expect(published, isEmpty);
        expect(deleted, isEmpty);
      }
    });

    test('a refusal leaves the subscription as it was', () async {
      planTags = [
        ['group', 'g', relay.url],
      ];
      open();
      relay.onWrite = (_) => (isAccepted: false, message: 'restricted: no');
      expect(await cubit.deleteCommunity(), ManageResult.refused);
      expect(published, isEmpty);
      expect(deleted, isEmpty);
      expect(await cubit.finishDeleting(), ManageResult.done);
      expect(published, isEmpty);
      expect(lists, isEmpty);
    });

    test('tries the subscription again with the same signature', () async {
      planTags = [
        ['group', 'g', relay.url],
      ];
      failedPublishes = 4;
      open();
      expect(await cubit.deleteCommunity(), ManageResult.stillInPlans);
      expect(published, hasLength(3));
      expect(deleted, [groupId]);
      expect(plansReplaced, 0);
      expect(await cubit.finishDeleting(), ManageResult.done);
      expect(published.map((e) => e.id).toSet(), hasLength(1));
      expect(signer.signed.where((kind) => kind == 30164), hasLength(1));
      expect(plansReplaced, 1);
      expect(relay.written, hasLength(1));
    });

    test('no answer: only gone when the relay no longer has it', () async {
      open();
      relay.isSilent = true;
      expect(await cubit.deleteCommunity(), ManageResult.noAnswer);
      expect(deleted, isEmpty);

      relay.isSilent = false;
      await cubit.load();
      relay.isSilent = true;
      final deleting = cubit.deleteCommunity();
      await eventually(() => relay.written.length == 2);
      relay.stored.clear();
      expect(await deleting, ManageResult.done);
      expect(deleted, [groupId]);
    });

    test('an empty answer is no proof for a private community', () async {
      setInfo([
        ['name', 'Studio'],
        ['private'],
        ['closed'],
      ]);
      relay.sendsChallenge = false;
      open();
      relay.isSilent = true;
      final deleting = cubit.deleteCommunity();
      await eventually(() => relay.written.isNotEmpty);
      relay.stored.clear();
      expect(await deleting, ManageResult.noAnswer);
      expect(deleted, isEmpty);
      expect(lists, isEmpty);
    });

    test('trying again after a lost answer finishes the job', () async {
      planTags = [
        ['group', 'g', relay.url],
      ];
      open();
      relay.isSilent = true;
      expect(await cubit.deleteCommunity(), ManageResult.noAnswer);
      relay.stored.clear();
      expect(await cubit.deleteCommunity(), ManageResult.done);
      expect(relay.written, hasLength(1));
      expect(published, hasLength(1));
      expect(deleted, [groupId]);
    });

    test('nothing is deleted when older plans, or none, come back', () async {
      knownPlans = OwnPlans.loaded(
        CreatorPlans(
          Event.withoutSignature(
            kind: 30164,
            pubkey: me,
            content: '',
            createdAt: 2,
            tags: [
              ['group', 'g', relay.url],
            ],
          ),
        ),
      );
      open();
      for (final tags in [null, <List<String>>[]]) {
        planTags = tags;
        expect(await cubit.deleteCommunity(), ManageResult.plansUnknown);
      }
      expect(relay.written, isEmpty);
    });

    test('keeps the signed plans until the relays have them', () async {
      planTags = [
        ['group', 'g', relay.url],
      ];
      failedPublishes = 3;
      open();
      expect(await cubit.deleteCommunity(), ManageResult.stillInPlans);
      expect(pendingPlans.single, contains(published.first.id));
      expect(await cubit.finishDeleting(), ManageResult.done);
      expect(pendingPlans.last, isNull);
    });

    test('tries the own list again', () async {
      failedLists = 1;
      open();
      expect(await cubit.deleteCommunity(), ManageResult.done);
      await eventually(() => lists.length == 2);
    });

    test('finishes when the page is closed in the meantime', () async {
      planTags = [
        ['group', 'g', relay.url],
      ];
      open();
      final accept = relay.onWrite;
      relay.onWrite = (event) {
        cubit.close();
        return accept(event);
      };
      expect(await cubit.deleteCommunity(), ManageResult.done);
      expect(published, hasLength(1));
      expect(deleted, [groupId]);
    });
  });

  group('every change', () {
    late Map<String, Future<ManageResult> Function()> changes;

    setUp(() {
      setInfo([
        ['name', 'Studio'],
        ['closed'],
        ['restricted'],
      ]);
      changes = {
        'info': () {
          cubit.setName('New');
          return cubit.saveInfo();
        },
        'access': () {
          cubit.setPost(CommunityPostType.events, isAllowed: false);
          return cubit.saveAccess();
        },
        'add': () => cubit.addMember(_omar),
        'role': () => cubit.setRole(_bob, 'moderator'),
        'remove': () => cubit.removeMember(_bob),
        'invite': () async => (await cubit.createInvite()).result,
        'delete': () => cubit.deleteCommunity(),
      };
    });

    Future<void> expectAll(ManageResult expected) async {
      for (final MapEntry(:key, :value) in changes.entries) {
        expect(await value(), expected, reason: key);
        expect(cubit.state.isBusy, isFalse, reason: key);
      }
      expect(cubit.state.infoEdits.name, 'New');
    }

    test('refused by the relay', () async {
      open();
      relay.onWrite = (_) => (isAccepted: false, message: 'blocked: no');
      await expectAll(ManageResult.refused);
      expect(relay.written, hasLength(changes.length));
    });

    test('the relay wants to know who it is', () async {
      open();
      relay.onWrite = (_) =>
          (isAccepted: false, message: 'auth-required: sign in');
      await expectAll(ManageResult.signInNeeded);
    });

    test('signing in was refused', () async {
      relay.acceptsSignIn = false;
      open();
      await expectAll(ManageResult.signInNeeded);
      expect(relay.written, isEmpty);
    });

    test('no answer', () async {
      open();
      relay.isSilent = true;
      await expectAll(ManageResult.noAnswer);
    });

    test('the relay cannot be reached', () async {
      open();
      await relay.stop();
      await expectAll(ManageResult.noAnswer);
    });

    test('not signed', () async {
      open();
      signer.refused.addAll([9000, 9001, 9002, 9008, 9009]);
      await expectAll(ManageResult.notSigned);
      expect(relay.written, isEmpty);
    });

    test('the role was taken away in the meantime', () async {
      await open().load();
      setAdmins({
        _carol: ['admin'],
      });
      await expectAll(ManageResult.notAllowed);
      expect(relay.written, isEmpty);
    });

    test('another account signed in', () async {
      await open().load();
      final keys = Keychain.generate();
      currentSigner = Bip340EventSigner(keys.private, keys.public);
      setAdmins({
        keys.public: ['admin'],
      });
      await expectAll(ManageResult.notAllowed);
      expect(relay.written, isEmpty);
    });

    test('only one at a time', () async {
      open();
      final first = cubit.removeMember(_bob);
      expect(await cubit.addMember(_omar), ManageResult.notAllowed);
      expect(await first, ManageResult.done);
      expect(relay.written, hasLength(1));
    });

    test('nothing is sent after the page is closed', () async {
      open();
      final change = cubit.deleteCommunity();
      await cubit.close();
      expect(await change, ManageResult.notAllowed);
      expect(relay.written, isEmpty);
    });
  });
}
