import 'dart:async';
import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/db/db_wrapper.dart';
import 'package:nostr_core_enhanced/db/nostr_cache_manager.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:nostr_core_enhanced/services/group_relay_service.dart';
import 'package:nostr_core_enhanced/services/groups_list_service.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/create_community_cubit/create_community_cubit.dart';
import 'package:yaki_pro/models/creator_community.dart';
import 'package:yaki_pro/models/creator_plans.dart';
import 'package:yaki_pro/repositories/creator_communities_api.dart';
import 'package:yaki_pro/repositories/creator_communities_repository.dart';
import 'package:yaki_pro/repositories/creator_plans_repository.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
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
  void Function(int kind)? onSign;

  @override
  String getPublicKey() => _signer.getPublicKey();

  @override
  bool canSign() => true;

  @override
  bool isGuest() => false;

  @override
  Future<void> sign(Event event) async {
    onSign?.call(event.kind);
    if (refused.contains(event.kind)) throw StateError('refused');
    if (event.kind != 22242) signed.add(event.kind);
    await _signer.sign(event);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _allKinds = [9007, 9002, 10009, 30164, 9009];
const _pricing = [
  ['method', 'lightning', 'Lightning', 'lightning'],
  ['price', 'lightning', 'p1', 'Monthly', '1000', 'month'],
];

void main() {
  late FakeCommunityRelay relay;
  late FakeCommunityRelay other;
  late _Signer signer;
  late String me;
  late CreateCommunityCubit cubit;
  late List<Event> planEvents;
  late bool arePlansKnown;
  late OwnPlans? knownPlans;
  late int failedPublishes;
  late List<Event> published;
  late List<Event> lists;
  late List<List<String>> listTags;
  late int listAnswers;
  late int failedLists;
  late List<(String, Map<String, dynamic>)> apiCalls;
  late int failedApiCalls;
  late bool? hasPaidPlan;
  late Future<String?> Function() premiumRelayCode;
  late int codesAsked;
  late List<CreatorCommunity> created;
  late List<CreatorPlans> plansReplaced;
  late int leftUnfinished;
  late bool signsInAlone;
  late bool isApiSilent;
  CreatorCommunitiesRepository? repository;

  List<List<String>> tagsOf(Map<String, dynamic> event) => [
    for (final tag in event['tags'] as List) (tag as List).cast<String>(),
  ];

  bool has(Map<String, dynamic> event, String name) =>
      tagsOf(event).any((tag) => tag[0] == name);

  List<int> kindsOf(FakeCommunityRelay on) => [
    for (final event in on.written) event['kind'] as int,
  ];

  Map<String, dynamic> sent(int kind) =>
      relay.written.lastWhere((e) => e['kind'] == kind);

  /// Makes the community like a real relay.
  RelayAnswer accept(FakeCommunityRelay on, Map<String, dynamic> event) {
    final tags = tagsOf(event);
    final id = tags.firstWhere((t) => t[0] == 'h')[1];
    switch (event['kind']) {
      case 9007:
        on.push(on.event(39000, group: id));
        on.push(
          on.event(
            39001,
            group: id,
            tags: [
              ['p', me, 'admin'],
            ],
          ),
        );
        on.push(
          on.event(
            39002,
            group: id,
            tags: [
              ['p', me],
            ],
          ),
        );
      case 9002:
        on.push(
          on.event(
            39000,
            group: id,
            tags: tags.where((t) => t[0] != 'h').toList(),
          ),
        );
    }
    return (isAccepted: true, message: '');
  }

  Event plansEvent({int createdAt = 1, List<List<String>> tags = _pricing}) =>
      Event.withoutSignature(
        kind: 30164,
        pubkey: me,
        content: 'kept',
        createdAt: createdAt,
        tags: [
          ['d', 'gateway'],
          ...tags,
          ['future', 'tag'],
        ],
      );

  CreateCommunityCubit open({List<String>? otherRelays}) {
    final repo = repository = CreatorCommunitiesRepository(
      relays: GroupRelayService(
        createCore: () => NostrCore(db: nc.db, loadRemoteCache: false),
        signer: () => currentSigner,
        autoSignIn: (relay) => signsInAlone,
        isOwnRelay: (relay) => signsInAlone,
        okTimeout: const Duration(milliseconds: 500),
        queryTimeout: const Duration(seconds: 2),
        connectTimeout: const Duration(seconds: 1),
      ),
      lists: GroupsListService(
        fetch: (pubkey) async => GroupsListFetchResult(
          events: [
            Event.withoutSignature(
              kind: EventKind.GROUPS_LIST,
              pubkey: pubkey,
              content: 'secret',
              createdAt: 5,
              tags: listTags,
            ),
          ],
          asked: 1,
          answered: listAnswers,
        ),
        cached: (_) async => null,
        save: (_) async {},
        publish: (event) async {
          lists.add(event);
          return failedLists-- <= 0;
        },
      ),
    );
    return cubit = CreateCommunityCubit(
      repository: repo,
      plans: CreatorPlansRepository(
        fetch: (_) async => CreatorPlansFetchResult(
          events: planEvents,
          asked: 2,
          answered: arePlansKnown ? 2 : 0,
        ),
        publish: (event) async {
          published.add(event);
          return failedPublishes-- <= 0;
        },
      ),
      api: CreatorCommunitiesApi(
        request: (_, path, data) async {
          if (path == '/api/v1/premium-relay/invite-code') {
            codesAsked++;
            final code = await premiumRelayCode();
            return (status: code == null ? 404 : 200, body: {'code': code});
          }
          apiCalls.add((path, data!));
          if (isApiSilent) return Completer<CommunityApiAnswer>().future;
          return failedApiCalls-- > 0
              ? (status: 500, body: null)
              : (status: 200, body: null);
        },
        renewSession: () async => false,
      ),
      premiumRelay: relay.url,
      otherRelays: otherRelays ?? [other.url],
      hasPaidPlan: () => hasPaidPlan,
      knownPlans: () => knownPlans,
      onPlansPublished: plansReplaced.add,
      onCreated: created.add,
      onLeftUnfinished: () => leftUnfinished++,
      retryDelay: Duration.zero,
      apiTimeout: const Duration(milliseconds: 300),
    );
  }

  Future<CreateCommunityCubit> review({
    bool isInviteOnly = false,
    bool isForSubscribers = false,
  }) async {
    open();
    await cubit.load();
    cubit
      ..setName(' Winter Series ')
      ..setAbout(' Weekly ')
      ..setPicture('https://a/p.png')
      ..next();
    if (isForSubscribers) {
      cubit.setForSubscribers();
      expect(cubit.state.isForSubscribers, isTrue);
    } else {
      cubit.setInviteOnly(isInviteOnly: isInviteOnly);
    }
    cubit
      ..next()
      ..next();
    expect(cubit.state.step, CreateCommunityStep.review);
    return cubit;
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    dotenv.testLoad(fileInput: 'YAKIPRO_GATEWAY_PUBKEY=gateway');
    final keys = Keychain.generate();
    signer = _Signer(Bip340EventSigner(keys.private, keys.public));
    currentSigner = signer;
    me = keys.public;
    nc = _FakeCore();
    relay = await FakeCommunityRelay.start();
    other = await FakeCommunityRelay.start();
    relay.onWrite = (event) => accept(relay, event);
    other.onWrite = (event) => accept(other, event);
    planEvents = [plansEvent()];
    arePlansKnown = true;
    knownPlans = null;
    failedPublishes = 0;
    published = [];
    lists = [];
    listTags = [
      ['group', 'old', 'wss://groups.invalid', 'Old one'],
    ];
    listAnswers = 1;
    failedLists = 0;
    apiCalls = [];
    failedApiCalls = 0;
    hasPaidPlan = true;
    premiumRelayCode = () async => 'entry-code';
    codesAsked = 0;
    created = [];
    plansReplaced = [];
    leftUnfinished = 0;
    isApiSilent = false;
    signsInAlone = true;
  });

  tearDown(() async {
    if (!cubit.isClosed) await cubit.close();
    await repository?.dispose();
    await relay.stop();
    await other.stop();
    currentSigner = null;
  });

  group('creating', () {
    test('a public community takes three signatures', () async {
      await review();
      expect(cubit.state.approvalsLeft, 3);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(signer.signed, [9007, 9002, 10009]);
      expect(kindsOf(relay), [9007, 9002]);
      final info = sent(9002);
      expect(
        tagsOf(info),
        containsAll([
          ['name', 'Winter Series'],
          ['about', 'Weekly'],
          ['picture', 'https://a/p.png'],
        ]),
      );
      for (final flag in ['private', 'closed', 'restricted', 'banner']) {
        expect(has(info, flag), isFalse, reason: flag);
      }
      final list = lists.single;
      expect(list.content, 'secret');
      final groupId = cubit.state.groupId!;
      expect(groupId.id, hasLength(16));
      expect(list.tags, [
        listTags.single,
        ['group', groupId.id, groupId.relay, 'Winter Series'],
        ['r', groupId.relay],
      ]);
      expect(published, isEmpty);
      expect(apiCalls, isEmpty);
      expect(created.single.name, 'Winter Series');
      expect(created.single.access, CommunityAccess.public);
      expect(created.single.yakiHonneLink, isNotNull);
      expect(cubit.state.community, created.single);
    });

    test('invite only can be read by everyone', () async {
      await review(isInviteOnly: true);
      expect(await cubit.create(), CreateCommunityResult.created);
      final info = sent(9002);
      expect(has(info, 'closed'), isTrue);
      expect(has(info, 'restricted'), isTrue);
      expect(has(info, 'private'), isFalse);
      expect(created.single.access, CommunityAccess.inviteOnly);
    });

    test('for subscribers takes five signatures, in order', () async {
      await review(isForSubscribers: true);
      expect(cubit.state.approvalsLeft, 5);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(signer.signed, _allKinds);
      final info = sent(9002);
      for (final flag in ['private', 'closed', 'restricted']) {
        expect(has(info, flag), isTrue, reason: flag);
      }

      final groupId = cubit.state.groupId!;
      final plans = published.single;
      expect(plans.content, 'kept');
      expect(plans.tags, [
        ...plansEvent().tags,
        ['group', groupId.id, groupId.relay],
      ]);
      expect(plans.createdAt, greaterThan(1));
      expect(plansReplaced.single.event.id, plans.id);
      expect(localDatabaseRepository.getPendingPlans(me), isNull);

      final codes = [
        for (final tag in tagsOf(sent(9009)))
          if (tag[0] == 'code') tag[1],
      ];
      expect(codes.toSet(), hasLength(10));
      final (path, body) = apiCalls.single;
      expect(path, endsWith('community-codes'));
      expect(body['relay'], groupId.relay);
      expect(body['group_id'], groupId.id);
      expect((body['event'] as Map)['id'], sent(9009)['id']);
      expect((body['admins_event'] as Map)['kind'], 39001);
      expect(created.single.isForSubscribers, isTrue);
      expect(cubit.state.approvalsLeft, 0);
    });

    test('the codes stay out of the state and of what is saved', () async {
      failedApiCalls = 1;
      await review(isForSubscribers: true);
      final states = <CreateCommunityState>[];
      final sub = cubit.stream.listen(states.add);
      await cubit.create();
      await cubit.create();
      await sub.cancel();
      final code = tagsOf(sent(9009)).firstWhere((t) => t[0] == 'code')[1];
      final groupId = cubit.state.groupId!;
      expect(
        localDatabaseRepository.getSharedInviteCodes(me, '$groupId'),
        isEmpty,
      );
      for (final key in prefs.getKeys()) {
        expect('${prefs.get(key)}', isNot(contains(code)));
      }
      expect(
        states.map((s) => s.props.toString()).join(),
        isNot(contains(code)),
      );
    });

    test('a second tap does nothing while it is creating', () async {
      await review();
      final first = cubit.create();
      expect(await cubit.create(), CreateCommunityResult.stopped);
      expect(await first, CreateCommunityResult.created);
      expect(await cubit.create(), CreateCommunityResult.stopped);
      expect(kindsOf(relay), [9007, 9002]);
    });

    test('shows what was sent while the relay says nothing yet', () async {
      relay.onWrite = (_) => (isAccepted: true, message: '');
      await review(isInviteOnly: true);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(created.single.name, 'Winter Series');
      expect(created.single.access, CommunityAccess.inviteOnly);
    });
  });

  group('trying again', () {
    for (final kind in _allKinds) {
      test('goes on when the signer said no to $kind', () async {
        await review(isForSubscribers: true);
        signer.refused.add(kind);
        expect(await cubit.create(), CreateCommunityResult.notSigned);
        final done = _allKinds.indexOf(kind);
        expect(signer.signed, _allKinds.take(done));
        expect(cubit.state.approvalsLeft, 5 - done);
        // Nothing was made yet, so another relay can still be chosen.
        expect(cubit.state.hasStarted, kind != 9007);
        final id = cubit.state.groupId;
        signer.refused.clear();
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(signer.signed, _allKinds);
        if (id != null) expect(cubit.state.groupId, id);
        expect(apiCalls, hasLength(1));
      });
    }

    for (final kind in [9007, 9002, 9009]) {
      test('goes on when the relay refused $kind', () async {
        await review(isForSubscribers: true);
        relay.onWrite = (event) => event['kind'] == kind
            ? (isAccepted: false, message: 'blocked: no')
            : accept(relay, event);
        expect(await cubit.create(), CreateCommunityResult.refused);
        expect(cubit.state.hasStarted, kind != 9007);
        expect(cubit.state.isCreating, isFalse);
        relay.onWrite = (event) => accept(relay, event);
        expect(await cubit.create(), CreateCommunityResult.created);
        final kinds = kindsOf(relay);
        for (final k in [9007, 9002, 9009]) {
          expect(kinds.where((e) => e == k), hasLength(k == kind ? 2 : 1));
        }
      });
    }

    test('the first codes are sent again, not new ones', () async {
      await review(isForSubscribers: true);
      relay.onWrite = (event) {
        return event['kind'] == 9009
            ? (isAccepted: false, message: 'error: busy')
            : accept(relay, event);
      };
      await cubit.create();
      final first = tagsOf(sent(9009));
      relay.onWrite = (event) => accept(relay, event);
      await cubit.create();
      expect(tagsOf(sent(9009)), first);
    });

    test('without an answer the same community is made again', () async {
      await review();
      relay.isSilent = true;
      expect(await cubit.create(), CreateCommunityResult.stopped);
      final id = cubit.state.groupId;
      expect(id, isNotNull);
      relay.isSilent = false;
      relay.onWrite = (event) => event['kind'] == 9007
          ? (isAccepted: false, message: 'group already exists')
          : accept(relay, event);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(cubit.state.groupId, id);
      final made = relay.written.where((e) => e['kind'] == 9007);
      expect(made.map((e) => tagsOf(e).first[1]).toSet(), {id!.id});
    });

    test('the id is kept when the retry is not signed', () async {
      await review();
      relay.isSilent = true;
      await cubit.create();
      final id = cubit.state.groupId;
      signer.refused.add(9007);
      expect(await cubit.create(), CreateCommunityResult.notSigned);
      expect(cubit.state.groupId, id);
    });

    test('the id is kept when the relay refuses the retry', () async {
      await review();
      relay.isSilent = true;
      await cubit.create();
      final id = cubit.state.groupId;
      relay.isSilent = false;
      relay.onWrite = (_) => (isAccepted: false, message: 'rate-limited: slow');
      expect(await cubit.create(), CreateCommunityResult.refused);
      expect(cubit.state.groupId, id);
      relay.onWrite = (event) => accept(relay, event);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(cubit.state.groupId, id);
    });

    test('goes on when the info got no answer', () async {
      await review();
      relay.onWrite = (event) {
        final answer = accept(relay, event);
        relay.isSilent = true;
        return answer;
      };
      expect(await cubit.create(), CreateCommunityResult.stopped);
      expect(cubit.state.approvalsLeft, 2);
      relay.isSilent = false;
      relay.onWrite = (event) => accept(relay, event);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(kindsOf(relay), [9007, 9002, 9002]);
    });

    test('codes the relay took without an answer are not sent again', () async {
      await review(isForSubscribers: true);
      failedPublishes = 3;
      await cubit.create();
      relay.isSilent = true;
      expect(await cubit.create(), CreateCommunityResult.stopped);
      final event = sent(9009);
      relay
        ..stored.add(event)
        ..isSilent = false;
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(kindsOf(relay).where((k) => k == 9009), hasLength(1));
      expect((apiCalls.single.$2['event'] as Map)['id'], event['id']);
    });

    test('codes the relay never took are sent again', () async {
      await review(isForSubscribers: true);
      failedPublishes = 3;
      await cubit.create();
      relay.isSilent = true;
      await cubit.create();
      relay.isSilent = false;
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(kindsOf(relay).where((k) => k == 9009), hasLength(2));
    });

    test('goes on when our API never answers', () async {
      await review(isForSubscribers: true);
      isApiSilent = true;
      expect(await cubit.create(), CreateCommunityResult.stopped);
      isApiSilent = false;
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(signer.signed, _allKinds);
    });

    test('one the relay left open never joins the subscription', () async {
      await review(isForSubscribers: true);
      relay.onWrite = (event) => accept(relay, {
        ...event,
        'tags': tagsOf(event).where((t) => t[0] != 'private').toList(),
      });
      expect(await cubit.create(), CreateCommunityResult.stopped);
      expect(published, isEmpty);
      expect(signer.signed, [9007, 9002, 10009]);
      expect(apiCalls, isEmpty);
    });

    test('"already exists" at the first try is a refusal', () async {
      await review();
      relay.onWrite = (_) => (isAccepted: false, message: 'already exists');
      expect(await cubit.create(), CreateCommunityResult.refused);
      expect(cubit.state.hasStarted, isFalse);
    });

    test('a relay that is gone leaves the choice open', () async {
      await review();
      await repository!.relays.reset();
      await relay.stop();
      expect(await cubit.create(), CreateCommunityResult.stopped);
      expect(cubit.state.hasStarted, isFalse);
    });

    test('goes on when the list could not be loaded or sent', () async {
      await review();
      listAnswers = 0;
      expect(await cubit.create(), CreateCommunityResult.stopped);
      expect(lists, isEmpty);
      expect(cubit.state.approvalsLeft, 1);
      listAnswers = 1;
      failedLists = 1;
      expect(await cubit.create(), CreateCommunityResult.stopped);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(kindsOf(relay), [9007, 9002]);
    });

    test('plans that were not sent need no new signature', () async {
      await review(isForSubscribers: true);
      failedPublishes = 3;
      expect(await cubit.create(), CreateCommunityResult.plansNotUpdated);
      expect(cubit.state.approvalsLeft, 1);
      final saved = localDatabaseRepository.getPendingPlans(me);
      expect((jsonDecode(saved!) as Map)['id'], published.first.id);
      expect(plansReplaced, isEmpty);
      expect(relay.written.where((e) => e['kind'] == 9009), isEmpty);

      expect(await cubit.create(), CreateCommunityResult.created);
      expect(signer.signed, _allKinds);
      expect(published.map((e) => e.id).toSet(), hasLength(1));
      expect(localDatabaseRepository.getPendingPlans(me), isNull);
    });

    test('builds on plans that were saved in the meantime', () async {
      await review(isForSubscribers: true);
      failedPublishes = 3;
      await cubit.create();
      final newer = plansEvent(
        createdAt: currentUnixTimestampSeconds() + 50,
        tags: [
          ..._pricing,
          ['group', 'elsewhere', 'wss://x.example'],
        ],
      );
      planEvents = [newer];
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(published.last.createdAt, newer.createdAt + 1);
      expect(CreatorPlans(published.last).communities, {
        GroupId('elsewhere', 'wss://x.example'),
        cubit.state.groupId,
      });
    });

    test('plans are not touched when they are unknown or older', () async {
      await review(isForSubscribers: true);
      arePlansKnown = false;
      expect(await cubit.create(), CreateCommunityResult.plansNotUpdated);
      arePlansKnown = true;
      knownPlans = OwnPlans.loaded(CreatorPlans(plansEvent(createdAt: 9)));
      expect(await cubit.create(), CreateCommunityResult.plansNotUpdated);
      planEvents = [];
      expect(await cubit.create(), CreateCommunityResult.plansNotUpdated);
      expect(published, isEmpty);
      expect(signer.signed, [9007, 9002, 10009]);
    });

    test('our API gets the same event again, without a signature', () async {
      await review(isForSubscribers: true);
      failedApiCalls = 1;
      expect(await cubit.create(), CreateCommunityResult.stopped);
      expect(cubit.state.approvalsLeft, 0);
      expect(created, isEmpty);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(signer.signed, _allKinds);
      expect(apiCalls, hasLength(2));
      expect(
        jsonEncode(apiCalls.first.$2['event']),
        jsonEncode(apiCalls.last.$2['event']),
      );
    });

    test('our API is not asked without the list of admins', () async {
      await review(isForSubscribers: true);
      relay.onWrite = (event) {
        final answer = accept(relay, event);
        relay.stored.removeWhere((e) => e['kind'] == 39001);
        return answer;
      };
      expect(await cubit.create(), CreateCommunityResult.stopped);
      expect(apiCalls, isEmpty);
    });

    test('a name changed after a failure is sent again', () async {
      await review();
      listAnswers = 0;
      await cubit.create();
      expect(cubit.state.approvalsLeft, 1);
      cubit
        ..back()
        ..back()
        ..back()
        ..setName('Summer')
        ..setInviteOnly(isInviteOnly: true)
        ..next()
        ..next()
        ..next();
      expect(cubit.state.isInviteOnly, isFalse);
      expect(cubit.state.approvalsLeft, 2);
      listAnswers = 1;
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(kindsOf(relay), [9007, 9002, 9002]);
      expect(created.single.name, 'Summer');
    });
  });

  group('signing in', () {
    setUp(() {
      signsInAlone = false;
    });

    test('is asked for when the relay wants it', () async {
      relay.onWrite = (_) =>
          (isAccepted: false, message: 'auth-required: who are you');
      await review();
      expect(relay.signIns, 0);
      expect(await cubit.create(), CreateCommunityResult.signInNeeded);
      expect(cubit.state.hasStarted, isFalse);
      signsInAlone = true;
      relay.onWrite = (event) => accept(relay, event);
      expect(await cubit.signIn(), isTrue);
      expect(relay.signIns, 1);
      expect(await cubit.create(), CreateCommunityResult.created);
    });

    test('is asked for when a private community hides its admins', () async {
      relay.isPrivate = true;
      await review(isForSubscribers: true);
      expect(await cubit.create(), CreateCommunityResult.signInNeeded);
      expect(cubit.state.approvalsLeft, 0);
      expect(apiCalls, isEmpty);
      signsInAlone = true;
      final signingIn = cubit.signIn();
      expect(cubit.state.isCreating, isTrue);
      expect(await cubit.create(), CreateCommunityResult.stopped);
      expect(await signingIn, isTrue);
      expect(cubit.state.isCreating, isFalse);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(signer.signed, _allKinds);
      expect((apiCalls.single.$2['admins_event'] as Map)['kind'], 39001);
    });

    test('is asked for when the relay hides everything', () async {
      relay
        ..isPrivate = true
        ..hidesInfo = true;
      await review(isForSubscribers: true);
      expect(await cubit.create(), CreateCommunityResult.signInNeeded);
      expect(published, isEmpty);
      signsInAlone = true;
      expect(await cubit.signIn(), isTrue);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(signer.signed, _allKinds);
    });

    test('is asked for before codes are sent a second time', () async {
      await review(isForSubscribers: true);
      failedPublishes = 3;
      await cubit.create();
      relay.isSilent = true;
      await cubit.create();
      relay
        ..stored.add(sent(9009))
        ..isSilent = false
        ..isPrivate = true;
      expect(await cubit.create(), CreateCommunityResult.signInNeeded);
      signsInAlone = true;
      expect(await cubit.signIn(), isTrue);
      expect(await cubit.create(), CreateCommunityResult.created);
      expect(kindsOf(relay).where((k) => k == 9009), hasLength(1));
    });

    test('that fails changes nothing', () async {
      relay.acceptsSignIn = false;
      relay.onWrite = (_) => (isAccepted: false, message: 'auth-required: no');
      await review();
      await cubit.create();
      signsInAlone = true;
      expect(await cubit.signIn(), isFalse);
      expect(kindsOf(relay), [9007]);
    });
  });

  group('another account', () {
    test('never signs or sends anything', () async {
      await review();
      final keys = Keychain.generate();
      final stranger = _Signer(Bip340EventSigner(keys.private, keys.public));
      currentSigner = stranger;
      expect(await cubit.create(), CreateCommunityResult.notSigned);
      expect(await cubit.signIn(), isFalse);
      expect(stranger.signed, isEmpty);
      expect(relay.written, isEmpty);
    });

    for (final kind in _allKinds) {
      test('taking over at $kind stops the rest', () async {
        await review(isForSubscribers: true);
        final keys = Keychain.generate();
        final stranger = _Signer(Bip340EventSigner(keys.private, keys.public));
        signer.onSign = (k) {
          if (k == kind) currentSigner = stranger;
        };
        expect(await cubit.create(), isNot(CreateCommunityResult.created));
        expect(stranger.signed, isEmpty);
        expect(signer.signed, _allKinds.take(_allKinds.indexOf(kind) + 1));
        expect(created, isEmpty);
        expect(apiCalls, isEmpty);
        if (kind == 30164) expect(published, isEmpty);
      });
    }
  });

  group('relays', () {
    CreateRelayOption option(FakeCommunityRelay of) =>
        cubit.state.relays.firstWhere((r) => r.relay == of.url);

    void setMembers(
      FakeCommunityRelay on,
      List<String> members, {
      String? by,
    }) => on.stored.add(
      on.event(
        13534,
        pubkey: by ?? FakeCommunityRelay.self,
        tags: [
          for (final member in members) ['member', member],
        ],
      ),
    );

    test('are the known ones and those in the list', () async {
      listTags = [
        ['group', 'a', other.url],
        ['group', 'b', other.url],
        ['r', 'wss://only.invalid'],
      ];
      open();
      await cubit.load();
      expect(cubit.state.relays.map((r) => r.relay), [
        relay.url,
        other.url,
        'wss://only.invalid',
      ]);
      expect(cubit.state.relays.map((r) => r.isFromCommunity), [
        false,
        true,
        false,
      ]);
      expect(cubit.state.relays.last.access, CreateRelayAccess.unreachable);
      expect(option(relay).isPremium, isTrue);
      expect(cubit.state.selectedRelay, relay.url);
    });

    test('premium needs a paid plan or a place in its list', () async {
      hasPaidPlan = false;
      open();
      await cubit.load();
      expect(option(relay).access, CreateRelayAccess.needsPlan);
      expect(cubit.state.selectedRelay, other.url);
      hasPaidPlan = true;
      await cubit.checkRelay(relay.url);
      expect(option(relay).access, CreateRelayAccess.allowed);
      expect(cubit.state.selectedRelay, relay.url);

      hasPaidPlan = false;
      setMembers(relay, [me]);
      await cubit.checkRelay(relay.url);
      expect(option(relay).access, CreateRelayAccess.allowed);
    });

    test('an unknown plan does not lock the premium relay', () async {
      hasPaidPlan = null;
      setMembers(relay, ['b' * 64]);
      open();
      await cubit.load();
      expect(option(relay).access, CreateRelayAccess.asksOnCreate);
    });

    test('others follow their own list of members', () async {
      open();
      await cubit.checkRelay(other.url);
      await cubit.load();
      expect(option(other).access, CreateRelayAccess.asksOnCreate);
      setMembers(other, ['b' * 64]);
      await cubit.checkRelay(other.url);
      expect(option(other).access, CreateRelayAccess.needsInvite);
      other.stored.clear();
      setMembers(other, [me], by: 'd' * 64);
      await cubit.checkRelay(other.url);
      expect(option(other).access, CreateRelayAccess.asksOnCreate);
      other.stored.clear();
      setMembers(other, [me]);
      await cubit.checkRelay(other.url);
      expect(option(other).access, CreateRelayAccess.allowed);
    });

    test('without communities cannot be chosen', () async {
      relay.supportedNips = [1, 42];
      open();
      await cubit.load();
      expect(option(relay).access, CreateRelayAccess.noGroups);
      expect(option(relay).canSelect, isFalse);
    });

    test('for subscribers must be known and able to sign in', () async {
      final third = await FakeCommunityRelay.start();
      addTearDown(third.stop);
      other.supportedNips = [11, 29];
      listTags = [
        ['group', 'a', third.url],
      ];
      open();
      await cubit.load();
      expect(cubit.state.relayOptions.every((r) => r.canSelect), isTrue);
      cubit
        ..selectRelay(third.url)
        ..setForSubscribers();
      expect(cubit.state.relayOptions.map((r) => r.access), [
        CreateRelayAccess.allowed,
        CreateRelayAccess.noSubscriptions,
        CreateRelayAccess.noSubscriptions,
      ]);
      expect(cubit.state.selectedRelay, relay.url);
    });

    test('a late answer does not change the relay on the review', () async {
      hasPaidPlan = false;
      await review();
      expect(cubit.state.selectedRelay, other.url);
      hasPaidPlan = true;
      await cubit.checkRelay(relay.url);
      expect(cubit.state.selectedRelay, other.url);
    });

    group('that only let members create', () {
      const joinKind = 28934;

      /// Like the premium relay: a plan alone does not open it.
      void membersOnly({
        bool isCodeGood = true,
        bool isListedAfter = true,
        bool asksWhoYouAre = false,
      }) {
        relay.sendsChallenge = asksWhoYouAre;
        final members = <String>{'b' * 64};
        setMembers(relay, [...members]);
        relay.onWrite = (event) {
          if (event['kind'] == joinKind) {
            if (asksWhoYouAre && relay.signIns == 0) {
              return (isAccepted: false, message: 'auth-required: who');
            }
            if (!isCodeGood) return (isAccepted: false, message: 'invalid');
            members.add(me);
            if (isListedAfter) {
              relay.stored.removeWhere((e) => e['kind'] == 13534);
              setMembers(relay, [...members]);
            }
            return (isAccepted: true, message: '');
          }
          return members.contains(me)
              ? accept(relay, event)
              : (isAccepted: false, message: 'restricted: not a member');
        };
      }

      test('are joined first, which takes one more signature', () async {
        membersOnly();
        await review();
        expect(option(relay).access, CreateRelayAccess.allowed);
        expect(cubit.state.approvalsLeft, 4);
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(signer.signed, [joinKind, 9007, 9002, 10009]);
        expect(tagsOf(sent(joinKind)), [
          ['-'],
          ['claim', 'entry-code'],
        ]);
        expect(kindsOf(other), isEmpty);
        expect(option(relay).needsToJoin, isFalse);
        expect(cubit.state.approvalsLeft, 0);
      });

      test('ask to sign in before anything is signed', () async {
        signsInAlone = false;
        membersOnly(asksWhoYouAre: true);
        await review();
        expect(await cubit.create(), CreateCommunityResult.signInNeeded);
        expect(signer.signed, isEmpty);
        expect(relay.written, isEmpty);
        expect(codesAsked, 0);
        expect(cubit.state.hasStarted, isFalse);

        signsInAlone = true;
        expect(await cubit.signIn(), isTrue);
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(relay.signIns, 1);
        expect(signer.signed, [joinKind, 9007, 9002, 10009]);
      });

      test('are not joined again by a member', () async {
        setMembers(relay, [me]);
        await review();
        expect(cubit.state.approvalsLeft, 3);
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(codesAsked, 0);
        expect(kindsOf(relay), isNot(contains(joinKind)));
      });

      test('are not joined when joined elsewhere meanwhile', () async {
        membersOnly();
        await review();
        relay.stored.clear();
        setMembers(relay, [me]);
        relay.onWrite = (event) => accept(relay, event);
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(codesAsked, 0);
        expect(signer.signed, [9007, 9002, 10009]);
      });

      test('are joined although their list is slow to follow', () async {
        membersOnly(isListedAfter: false);
        await review();
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(codesAsked, 1);
      });

      for (final (name, code) in <(String, Future<String?> Function())>[
        ('no code', () async => null),
        ('an empty code', () async => ''),
        ('a failing API', () async => throw StateError('offline')),
        ('a silent API', () => Completer<String?>().future),
      ]) {
        test('nothing is signed with $name, and it can be retried', () async {
          membersOnly();
          premiumRelayCode = code;
          await review();
          expect(await cubit.create(), CreateCommunityResult.notJoined);
          expect(signer.signed, isEmpty);
          expect(relay.written, isEmpty);
          expect(cubit.state.hasStarted, isFalse);
          premiumRelayCode = () async => 'entry-code';
          expect(await cubit.create(), CreateCommunityResult.created);
        });
      }

      test('a refused code makes no community', () async {
        membersOnly(isCodeGood: false);
        await review();
        expect(await cubit.create(), CreateCommunityResult.notJoined);
        expect(kindsOf(relay), [joinKind]);
        expect(cubit.state.hasStarted, isFalse);
        await cubit.close();
        expect(leftUnfinished, 0);
      });

      test('a refusal by the signer stops before anything is sent', () async {
        membersOnly();
        signer.refused.add(joinKind);
        await review();
        expect(await cubit.create(), CreateCommunityResult.notSigned);
        expect(relay.written, isEmpty);
      });

      test('a lost answer is not sent twice', () async {
        membersOnly();
        await review();
        relay.isSilent = true;
        expect(await cubit.create(), CreateCommunityResult.stopped);
        relay
          ..isSilent = false
          ..stored.clear();
        setMembers(relay, [me]);
        relay.onWrite = (event) => accept(relay, event);
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(kindsOf(relay).where((k) => k == joinKind), hasLength(1));
      });

      test('nothing is signed while the list gets no answer', () async {
        membersOnly();
        relay.ignoresQuestions = true;
        await review();
        expect(option(relay).access, CreateRelayAccess.allowed);
        expect(await cubit.create(), CreateCommunityResult.stopped);
        expect(signer.signed, isEmpty);
        expect(codesAsked, 0);
        expect(cubit.state.hasStarted, isFalse);
        relay.ignoresQuestions = false;
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(signer.signed, [joinKind, 9007, 9002, 10009]);
      });

      test('an accepted request is not repeated after a failure', () async {
        membersOnly(isListedAfter: false);
        final answer = relay.onWrite;
        var refusals = 1;
        relay.onWrite = (event) => event['kind'] == 9007 && refusals-- > 0
            ? (isAccepted: false, message: 'restricted: not yet')
            : answer(event);
        await review();
        expect(await cubit.create(), CreateCommunityResult.refused);
        expect(cubit.state.approvalsLeft, 3);
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(codesAsked, 1);
        expect(signer.signed, [joinKind, 9007, 9007, 9002, 10009]);
      });

      test('a plan that is known late still joins', () async {
        membersOnly();
        hasPaidPlan = null;
        await review();
        cubit.selectRelay(relay.url);
        hasPaidPlan = true;
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(signer.signed, [joinKind, 9007, 9002, 10009]);
      });

      test('another account does not use the code', () async {
        membersOnly();
        await review();
        premiumRelayCode = () async {
          final keys = Keychain.generate();
          currentSigner = _Signer(Bip340EventSigner(keys.private, keys.public));
          return 'entry-code';
        };
        expect(await cubit.create(), CreateCommunityResult.notSigned);
        expect(relay.written, isEmpty);
      });

      test('an unpaid or unknown plan never asks for a code', () async {
        membersOnly();
        hasPaidPlan = false;
        open();
        await cubit.load();
        expect(option(relay).access, CreateRelayAccess.needsPlan);
        expect(option(relay).needsToJoin, isFalse);
        hasPaidPlan = null;
        await cubit.checkRelay(relay.url);
        expect(option(relay).access, CreateRelayAccess.asksOnCreate);
        expect(option(relay).needsToJoin, isFalse);
        expect(codesAsked, 0);
      });

      test('a relay that shows no list is tried as before', () async {
        await review();
        expect(cubit.state.approvalsLeft, 3);
        expect(await cubit.create(), CreateCommunityResult.created);
        expect(codesAsked, 0);
      });
    });
  });

  group('for subscribers', () {
    test('is locked without plans, or when they are unknown', () async {
      planEvents = [];
      open();
      await cubit.load();
      expect(cubit.state.plansStatus, OwnPlansStatus.none);
      cubit.setForSubscribers();
      expect(cubit.state.isForSubscribers, isFalse);

      planEvents = [plansEvent(tags: const [])];
      await cubit.loadPlans();
      expect(cubit.state.plansStatus, OwnPlansStatus.none);

      arePlansKnown = false;
      await cubit.loadPlans();
      expect(cubit.state.plansStatus, OwnPlansStatus.notLoaded);
      cubit.setForSubscribers();
      expect(cubit.state.isForSubscribers, isFalse);

      arePlansKnown = true;
      planEvents = [plansEvent()];
      await cubit.loadPlans();
      cubit.setForSubscribers();
      expect(cubit.state.isForSubscribers, isTrue);
    });
  });

  test('needs a name, and waits for a picture', () {
    open();
    expect(cubit.state.canGoOn, isFalse);
    cubit.setName('   ');
    expect(cubit.state.canGoOn, isFalse);
    cubit.setName('Studio');
    expect(cubit.state.canGoOn, isTrue);
    cubit.setUploading(isUploading: true);
    expect(cubit.state.canGoOn, isFalse);
    cubit.next();
    expect(cubit.state.step, CreateCommunityStep.basics);
  });

  test('the list is told when a half made community is left', () async {
    await review();
    signer.refused.add(9002);
    await cubit.create();
    await cubit.close();
    expect(leftUnfinished, 1);
  });

  test('the list is told when it may have been made', () async {
    await review();
    relay.isSilent = true;
    await cubit.create();
    await cubit.close();
    expect(leftUnfinished, 1);
  });

  test('ids are long and use only letters and digits', () {
    open();
    final ids = List.generate(50, (_) => CreateCommunityCubit.newId());
    expect(ids.toSet(), hasLength(50));
    expect(ids.every(RegExp(r'^[A-Za-z0-9]{16}$').hasMatch), isTrue);
  });
}
