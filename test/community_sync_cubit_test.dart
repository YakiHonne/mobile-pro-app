import 'dart:async';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/db/db_wrapper.dart';
import 'package:nostr_core_enhanced/db/nostr_cache_manager.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:nostr_core_enhanced/services/group_relay_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/community_sync_cubit/community_sync_cubit.dart';
import 'package:yaki_pro/models/creator_community_data.dart';
import 'package:yaki_pro/models/creator_plans.dart';
import 'package:yaki_pro/repositories/creator_communities_api.dart';
import 'package:yaki_pro/repositories/creator_communities_repository.dart';
import 'package:yaki_pro/repositories/creator_plans_repository.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/utils/timed_signer.dart';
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

class _Signer implements EventSigner {
  _Signer(this._signer);

  final EventSigner _signer;
  final Set<int> refused = {};
  final Set<int> unanswered = {};
  final List<int> signed = [];
  void Function(int kind)? onSign;

  /// Answers the 9000 only when this completes.
  Completer<void>? late;

  @override
  String getPublicKey() => _signer.getPublicKey();

  @override
  bool canSign() => true;

  @override
  bool isGuest() => false;

  @override
  Future<void> sign(Event event) async {
    onSign?.call(event.kind);
    if (unanswered.contains(event.kind)) return Completer<void>().future;
    if (refused.contains(event.kind)) throw StateError('refused');
    if (event.kind == 9000) await late?.future;
    signed.add(event.kind);
    await _signer.sign(event);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _pricing = [
  ['method', 'lightning', 'Lightning', 'lightning'],
  ['price', 'lightning', 'p1', 'Monthly', '1000', 'month'],
];
const _membersOnly = [
  ['private'],
  ['restricted'],
  ['closed'],
];
final _bob = 'b' * 64;
final _carol = 'c' * 64;
final _omar = 'd' * 64;
final _mia = 'e' * 64;

void main() {
  late FakeCommunityRelay relay;
  late _Signer signer;
  late String me;
  late GroupId groupId;
  late CommunitySyncMemory memory;
  late CreatorCommunityData? numbers;
  late int numbersLoads;
  late List<Event> planEvents;
  late bool arePlansKnown;
  late int failedPublishes;
  late List<Event> published;
  late List<CreatorPlans> plansReplaced;
  late List<GroupInfo> infos;
  late int changed;
  late List<(String, Map<String, dynamic>)> apiCalls;
  late CommunityApiAnswer Function(String path) answer;
  late bool ignoresPrivate;
  Completer<void>? gate;
  late CreatorCommunitiesRepository repository;
  final opened = <CommunitySyncCubit>[];

  List<List<String>> tagsOf(Map<String, dynamic> event) => [
    for (final tag in event['tags'] as List) (tag as List).cast<String>(),
  ];

  List<int> kinds() => [
    for (final event in relay.written) event['kind'] as int,
  ];

  List<List<String>> people(int kind) => tagsOf(
    relay.written.lastWhere((e) => e['kind'] == kind),
  ).where((t) => t[0] == 'p').toList();

  List<String> savedIds(int call) => [
    for (final event in apiCalls[call].$2['events'] as List)
      (event as Map)['id'] as String,
  ];

  String idOf(int kind) =>
      relay.written.lastWhere((e) => e['kind'] == kind)['id'] as String;

  Event plansEvent({bool hasGroup = true, bool hasPrices = true}) =>
      Event.withoutSignature(
        kind: 30164,
        pubkey: me,
        content: 'kept',
        createdAt: 1,
        tags: [
          ['d', 'gateway'],
          if (hasPrices) ..._pricing,
          ['future', 'tag'],
          ['group', 'other', 'wss://other.example.org'],
          if (hasGroup) ['group', 'g', relay.url],
        ],
      );

  void setInfo(List<List<String>> flags) {
    relay.stored.removeWhere((e) => e['kind'] == 39000);
    relay.push(
      relay.event(
        39000,
        tags: [
          ['name', 'Studio Lina'],
          ['about', 'Hello'],
          ['parent', 'top'],
          ['supported_kinds', '9', '9000'],
          ...flags,
        ],
      ),
    );
  }

  void setAdmins(List<List<String>> admins) {
    relay.stored.removeWhere((e) => e['kind'] == 39001);
    relay.push(
      relay.event(
        39001,
        tags: [
          for (final admin in admins) ['p', ...admin],
        ],
      ),
    );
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
    relay.isPrivate = true;
    ignoresPrivate = false;
    relay.onWrite = (event) {
      if (event['kind'] == 9002) {
        setInfo([
          for (final tag in tagsOf(event))
            if (_membersOnly.any((f) => f[0] == tag[0]) &&
                !(ignoresPrivate && tag[0] == 'private'))
              tag,
        ]);
      }
      return (isAccepted: true, message: '');
    };
    groupId = GroupId('g', relay.url);
    setInfo(_membersOnly);
    setAdmins([
      [me, 'admin'],
      [_carol, 'moderator'],
    ]);
    memory = CommunitySyncMemory();
    numbers = CreatorCommunityData(
      groupId: groupId,
      waiting: [
        CommunityPerson(pubkey: _bob, at: 1),
        CommunityPerson(pubkey: _carol, at: 1),
      ],
      ended: [
        CommunityPerson(pubkey: _omar, at: 1, isDue: true),
        CommunityPerson(pubkey: _mia, at: 1),
      ],
    );
    numbersLoads = 0;
    planEvents = [plansEvent()];
    arePlansKnown = true;
    failedPublishes = 0;
    published = [];
    plansReplaced = [];
    infos = [];
    changed = 0;
    apiCalls = [];
    answer = (_) => (status: 200, body: null);
    repository = CreatorCommunitiesRepository(
      relays: GroupRelayService(
        createCore: () => NostrCore(db: nc.db, loadRemoteCache: false),
        signer: () =>
            TimedSigner.of(currentSigner, timeout: const Duration(seconds: 2)),
        autoSignIn: (_) => true,
        isOwnRelay: (_) => true,
        okTimeout: const Duration(milliseconds: 500),
        queryTimeout: const Duration(seconds: 2),
        connectTimeout: const Duration(seconds: 1),
      ),
    );
  });

  tearDown(() async {
    for (final cubit in opened) {
      await cubit.close();
    }
    opened.clear();
    await repository.dispose();
    await relay.stop();
    currentSigner = null;
  });

  Future<CommunitySyncCubit> open([
    CommunityTask task = CommunityTask.sync,
    Duration freshFor = const Duration(minutes: 2),
  ]) async {
    final cubit = CommunitySyncCubit(
      groupId: groupId,
      task: task,
      repository: repository,
      plans: CreatorPlansRepository(
        fetch: (_) async => CreatorPlansFetchResult(
          events: planEvents,
          asked: 2,
          answered: arePlansKnown ? 2 : 0,
        ),
        publish: (event) async {
          published.add(event);
          if (failedPublishes-- > 0) return false;
          planEvents = [event];
          return true;
        },
      ),
      api: CreatorCommunitiesApi(
        request: (_, path, data) async {
          final name = path.split('/').last;
          apiCalls.add((name, data!));
          await gate?.future;
          return answer(name);
        },
        renewSession: () async => false,
      ),
      memory: memory,
      loadNumbers: () async {
        numbersLoads++;
        return numbers;
      },
      knownPlans: () => null,
      onPlans: plansReplaced.add,
      onInfo: infos.add,
      onChanged: () => changed++,
      retryDelay: Duration.zero,
      signTimeout: const Duration(seconds: 2),
      freshFor: freshFor,
    );
    opened.add(cubit);
    await cubit.start();
    return cubit;
  }

  group('sync', () {
    test('adds, removes and refills, then tells our API once', () async {
      final cubit = await open();
      expect(cubit.state.status, CommunitySyncStatus.ready);
      expect(cubit.state.approvals, 3);
      expect(cubit.state.peopleIn(CommunityStepKind.addPeople), 2);
      expect(cubit.state.peopleIn(CommunityStepKind.removePeople), 1);
      expect(cubit.state.newCodes, 10);

      await cubit.run();
      expect(cubit.state.failure, isNull);
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(cubit.state.codesReady, 10);
      expect(kinds(), [9000, 9001, 9009]);
      // The moderator keeps the role.
      expect(people(9000), [
        ['p', _bob],
        ['p', _carol, 'moderator'],
      ]);
      expect(people(9001), [
        ['p', _omar],
      ]);
      final codes = tagsOf(
        relay.written.last,
      ).where((t) => t[0] == 'code').map((t) => t[1]).toSet();
      expect(codes, hasLength(10));
      expect(codes.every(RegExp(r'^[0-9a-f]{16}$').hasMatch), isTrue);

      expect(apiCalls.single.$1, 'community-sync');
      expect(apiCalls.single.$2['relay'], groupId.relay);
      expect(apiCalls.single.$2['group_id'], 'g');
      expect(savedIds(0), [for (final e in relay.written) e['id']]);
      // In the same second the relay can keep the older member list.
      expect(
        relay.written[1]['created_at'],
        greaterThan(relay.written[0]['created_at'] as int),
      );
      expect(changed, 1);
      expect(memory.unsaved, isEmpty);
    });

    test('asks the signer for nothing before it is started', () async {
      await open();
      expect(signer.signed, isEmpty);
      expect(relay.signIns, 0);
    });

    test('sends only what is needed', () async {
      numbers = CreatorCommunityData(
        groupId: groupId,
        freeCodes: 7,
        ended: [CommunityPerson(pubkey: _mia, at: 1)],
      );
      final cubit = await open();
      expect(cubit.state.approvals, 1);
      await cubit.run();
      expect(kinds(), [9009]);
      expect(
        tagsOf(relay.written.single).where((t) => t[0] == 'code'),
        hasLength(3),
      );
      expect(cubit.state.codesReady, 10);
    });

    test('never removes the creator, someone who paid, or a bad key', () async {
      numbers = CreatorCommunityData(
        groupId: groupId,
        freeCodes: 10,
        waiting: [
          CommunityPerson(pubkey: _bob, at: 1),
          const CommunityPerson(pubkey: 'not a key', at: 1),
        ],
        ended: [
          CommunityPerson(pubkey: me, at: 1, isDue: true),
          CommunityPerson(pubkey: _bob, at: 1, isDue: true),
        ],
      );
      final cubit = await open();
      await cubit.run();
      expect(kinds(), [9000]);
      expect(people(9000), [
        ['p', _bob],
      ]);
    });

    test('moderators and admins stay when their own ends', () async {
      setAdmins([
        [me, 'admin'],
        [_carol, 'moderator'],
        [_mia],
      ]);
      numbers = CreatorCommunityData(
        groupId: groupId,
        freeCodes: 10,
        ended: [
          for (final pubkey in [_carol, _mia, _omar])
            CommunityPerson(pubkey: pubkey, at: 1, isDue: true),
        ],
      );
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(people(9001), [
        ['p', _omar],
      ]);
      expect(cubit.state.peopleIn(CommunityStepKind.removePeople), 1);
    });

    test('signs nothing when only a moderator would be removed', () async {
      numbers = CreatorCommunityData(
        groupId: groupId,
        freeCodes: 10,
        ended: [CommunityPerson(pubkey: _carol, at: 1, isDue: true)],
      );
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      // Shown as up to date.
      expect(cubit.state.steps, isEmpty);
      expect(cubit.state.hasSigned, isFalse);
      expect(changed, 0);
      expect(relay.written, isEmpty);
      expect(apiCalls, isEmpty);
    });

    test('a moderator does not come back when it is loaded again', () async {
      numbers = CreatorCommunityData(
        groupId: groupId,
        ended: [CommunityPerson(pubkey: _carol, at: 1, isDue: true)],
      );
      signer.refused.add(9009);
      final cubit = await open(CommunityTask.sync, Duration.zero);
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.notSigned);
      expect(cubit.state.approvals, 1);
      signer.refused.clear();
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(kinds(), [9009]);
    });

    test('the first codes are saved later without signing in', () async {
      numbers = CreatorCommunityData.unregistered(groupId);
      answer = (_) => (status: 503, body: null);
      final first = await open();
      await first.run();
      await first.close();
      final asked = relay.received.length;
      answer = (_) => (status: 200, body: null);
      numbers = CreatorCommunityData(groupId: groupId, freeCodes: 10);
      final next = await open();
      expect(next.state.status, CommunitySyncStatus.done);
      expect(relay.received, hasLength(asked));
      expect((apiCalls.last.$2['admins_event'] as Map)['kind'], 39001);
    });

    test('removes nobody while the roles are unknown', () async {
      numbers = CreatorCommunityData(
        groupId: groupId,
        freeCodes: 10,
        ended: [CommunityPerson(pubkey: _omar, at: 1, isDue: true)],
      );
      relay.stored.removeWhere((e) => e['kind'] == 39001);
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.noAnswer);
      expect(relay.written, isEmpty);
    });

    test('with nothing to do everything is up to date', () async {
      numbers = CreatorCommunityData(groupId: groupId, freeCodes: 10);
      final cubit = await open();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(cubit.state.steps, isEmpty);
      await cubit.run();
      expect(relay.written, isEmpty);
      expect(changed, 0);
    });

    test('leaves a community alone that is out of the subscription', () async {
      planEvents = [plansEvent(hasGroup: false)];
      final cubit = await open();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(cubit.state.steps, isEmpty);
      expect(plansReplaced, hasLength(1));
    });

    test('does not guess when our API or the plans are unknown', () async {
      final known = numbers;
      numbers = null;
      final cubit = await open();
      expect(cubit.state.failure, CommunitySyncFailure.numbersUnknown);
      numbers = known;
      arePlansKnown = false;
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.plansUnknown);
      expect(relay.written, isEmpty);
      arePlansKnown = true;
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.ready);
      expect(relay.written, isEmpty);
    });

    test('a refused signature keeps what was done before it', () async {
      signer.refused.add(9001);
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.failed);
      expect(cubit.state.failure, CommunitySyncFailure.notSigned);
      expect(cubit.state.approvals, 2);
      expect(cubit.state.isDone(CommunityStepKind.addPeople), isTrue);
      expect(savedIds(0), [idOf(9000)]);

      signer.refused.clear();
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(kinds(), [9000, 9001, 9009]);
      expect(savedIds(1), [idOf(9001), idOf(9009)]);
      expect(changed, 1);
    });

    test('says why the relay refused and goes on from there', () async {
      final accept = relay.onWrite;
      relay.onWrite = (event) => event['kind'] == 9001
          ? (isAccepted: false, message: 'insufficient permissions')
          : accept(event);
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.refused);
      expect(cubit.state.relayMessage, 'insufficient permissions');
      relay.onWrite = accept;
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(kinds(), [9000, 9001, 9001, 9009]);
    });

    test('people who are in or out already count as done', () async {
      relay.onWrite = (event) => switch (event['kind']) {
        9000 => (
          isAccepted: false,
          message: 'blocked: all targets are members already',
        ),
        9001 => (
          isAccepted: false,
          message: 'blocked: all targets have left already',
        ),
        _ => (isAccepted: true, message: ''),
      };
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(savedIds(0), hasLength(3));
    });

    test('a refusal for one is no excuse for the other', () async {
      relay.onWrite = (_) =>
          (isAccepted: false, message: 'all targets have left already');
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.refused);
      expect(apiCalls, isEmpty);
    });

    test('without our API nothing has to be signed again', () async {
      answer = (_) => (status: 503, body: null);
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.notSaved);
      expect(cubit.state.doneCount, 3);
      expect(cubit.state.approvals, 0);
      final signatures = signer.signed.length;

      answer = (_) => (status: 200, body: null);
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(signer.signed, hasLength(signatures));
      expect(savedIds(1), savedIds(0));
      expect(relay.written, hasLength(3));
    });

    test('the next window saves what our API missed, before loading', () async {
      answer = (_) => (status: 503, body: null);
      final first = await open();
      await first.run();
      await first.close();
      expect(changed, 1);

      final second = await open();
      expect(second.state.failure, CommunitySyncFailure.notSaved);
      expect(numbersLoads, 1);
      answer = (_) => (status: 200, body: null);
      numbers = CreatorCommunityData(groupId: groupId, freeCodes: 10);
      await second.run();
      expect(second.state.status, CommunitySyncStatus.done);
      expect(relay.written, hasLength(3));
      expect(savedIds(apiCalls.length - 1), hasLength(3));
    });

    test('what our API refuses for good is not sent forever', () async {
      answer = (_) => (status: 403, body: {'error': 'not_creator'});
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.otherCreator);
      expect(memory.unsaved, isNotEmpty);
      await cubit.close();
      expect(memory.unsaved, isEmpty);
    });

    test('the first codes also bring the admin list', () async {
      numbers = CreatorCommunityData.unregistered(groupId);
      final cubit = await open();
      expect(cubit.state.approvals, 1);
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      final (name, data) = apiCalls.single;
      expect(name, 'community-codes');
      expect((data['event'] as Map)['id'], idOf(9009));
      final admins = data['admins_event'] as Map;
      expect(admins['kind'], 39001);
      expect(admins['pubkey'], FakeCommunityRelay.self);
    });

    test('codes the relay took without an answer are not sent twice', () async {
      numbers = CreatorCommunityData(groupId: groupId);
      relay.isSilent = true;
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.noAnswer);
      relay
        ..isSilent = false
        ..stored.add(relay.written.single);
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(relay.written, hasLength(1));
      expect(savedIds(0), [idOf(9009)]);
    });

    test('codes the relay never got are the same ones again', () async {
      numbers = CreatorCommunityData(groupId: groupId);
      relay.isSilent = true;
      final cubit = await open();
      await cubit.run();
      relay.isSilent = false;
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      List<String> codes(Map<String, dynamic> event) => [
        for (final tag in tagsOf(event))
          if (tag[0] == 'code') tag[1],
      ];
      expect(codes(relay.written.last), codes(relay.written.first));
    });

    test('a signature that is too late says so', () async {
      relay.onWrite = (_) =>
          (isAccepted: false, message: 'moderation action is too old');
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.tooSlow);
    });

    test('a signer that never answered is asked again', () async {
      signer.unanswered.add(9000);
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.tooSlow);
      expect(relay.written, isEmpty);
      signer.unanswered.clear();
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(kinds(), [9000, 9001, 9009]);
    });

    test('a signature that comes after giving up is never sent', () async {
      signer.late = Completer<void>();
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.tooSlow);
      await cubit.close();
      signer.late!.complete();
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(relay.written, isEmpty);
    });

    test('Try again asks who is still due, also after a signature', () async {
      signer.refused.add(9001);
      final cubit = await open(CommunityTask.sync, Duration.zero);
      await cubit.run();
      expect(cubit.state.doneCount, 1);
      // Omar paid again while the window was open.
      signer.refused.clear();
      numbers = CreatorCommunityData(groupId: groupId, freeCodes: 4);
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.ready);
      expect(cubit.state.approvals, 1);
      expect(kinds(), [9000]);
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(kinds(), [9000, 9009]);
      expect(cubit.state.peopleIn(CommunityStepKind.addPeople), 2);
      expect(cubit.state.peopleIn(CommunityStepKind.removePeople), 0);
      expect(cubit.state.codesReady, 10);
    });

    test('a slow save never drops what another window added', () async {
      answer = (_) => (status: 503, body: null);
      final first = await open();
      await first.run();
      final old = memory.unsaved.first;
      await first.close();

      gate = Completer<void>();
      answer = (_) => (status: 200, body: null);
      final slow = open();
      await eventually(() => apiCalls.length == 2);
      final added = Event.withoutSignature(
        kind: 9009,
        pubkey: me,
        content: '',
        createdAt: 5,
        tags: const [],
      )..id = 'new';
      memory.unsaved
        ..clear()
        ..add(added);
      numbers = null;
      gate!.complete();
      gate = null;
      await slow;
      expect(apiCalls, hasLength(3));
      expect(savedIds(1), contains(old.id));
      expect(savedIds(2), ['new']);
    });

    test('makes no invites for a community that became public', () async {
      setInfo(const []);
      numbers = CreatorCommunityData(groupId: groupId);
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.isPublic);
      expect(relay.written, isEmpty);
    });

    test('never repeats what the relay says about codes', () async {
      numbers = CreatorCommunityData(groupId: groupId);
      relay.onWrite = (event) =>
          (isAccepted: false, message: 'bad code ${tagsOf(event).last[1]}');
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.refused);
      expect(cubit.state.relayMessage, isEmpty);
    });

    test('hundreds of people are split over events of 500', () async {
      numbers = CreatorCommunityData(
        groupId: groupId,
        freeCodes: 10,
        waiting: [
          for (var i = 0; i < 501; i++)
            CommunityPerson(
              pubkey: i.toRadixString(16).padLeft(64, '0'),
              at: 1,
            ),
        ],
      );
      final cubit = await open();
      expect(cubit.state.approvals, 2);
      expect(cubit.state.kinds, [CommunityStepKind.addPeople]);
      expect(cubit.state.peopleIn(CommunityStepKind.addPeople), 501);
      signer.onSign = (kind) {
        if (kind == 9000 && signer.signed.contains(9000)) {
          expect(cubit.state.isDone(CommunityStepKind.addPeople), isFalse);
        }
      };
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(kinds(), [9000, 9000]);
      expect(people(9000), hasLength(1));
      expect(savedIds(0), hasLength(2));
    });

    test('stops when the account changes, without another signature', () async {
      final keys = Keychain.generate();
      final other = _Signer(Bip340EventSigner(keys.private, keys.public));
      signer.onSign = (kind) {
        if (kind == 9000) currentSigner = other;
      };
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, isNotNull);
      expect(other.signed, isEmpty);
      expect(kinds(), isNot(contains(9001)));
      expect(apiCalls, isEmpty);
    });

    test('adds nobody when the roles cannot be read', () async {
      setAdmins([
        [_carol, 'admin'],
        [me, 'moderator'],
      ]);
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.notAllowed);
      relay.stored.removeWhere((e) => e['kind'] == 39001);
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.noAnswer);
      expect(relay.written, isEmpty);
    });

    test('ignores an admin list the relay did not sign', () async {
      relay.stored.removeWhere((e) => e['kind'] == 39001);
      relay.push(
        relay.event(
          39001,
          pubkey: 'f' * 64,
          tags: [
            ['p', me, 'admin'],
          ],
        ),
      );
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.noAnswer);
      expect(relay.written, isEmpty);
    });

    test('a refused sign-in says so', () async {
      relay.acceptsSignIn = false;
      final cubit = await open();
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.signInNeeded);
      expect(relay.written, isEmpty);
      relay.acceptsSignIn = true;
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
    });

    test('shows what changed meanwhile instead of signing the old', () async {
      final cubit = await open(CommunityTask.sync, Duration.zero);
      numbers = CreatorCommunityData(
        groupId: groupId,
        freeCodes: 10,
        waiting: [CommunityPerson(pubkey: _bob, at: 1)],
      );
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.ready);
      expect(cubit.state.approvals, 1);
      expect(relay.written, isEmpty);
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(kinds(), [9000]);
    });

    test('closed while it works, it saves that step and stops', () async {
      final signing = Completer<void>();
      signer.onSign = (kind) {
        if (kind == 9000 && !signing.isCompleted) signing.complete();
      };
      final cubit = await open();
      final running = cubit.run();
      await signing.future;
      await cubit.close();
      expect(changed, 0);
      final next = open();
      await running;
      expect(kinds(), [9000]);
      expect(savedIds(0), [idOf(9000)]);
      expect(changed, 1);
      expect(numbersLoads, 1);
      await next;
      expect(numbersLoads, 2);
    });
  });

  group('part of the subscription', () {
    test('makes it private, adds it and creates ten invites', () async {
      planEvents = [plansEvent(hasGroup: false)];
      numbers = CreatorCommunityData.unregistered(groupId);
      setInfo(const []);
      final cubit = await open(CommunityTask.addToSubscription);
      expect(cubit.state.kinds, [
        CommunityStepKind.makePrivate,
        CommunityStepKind.addToPlans,
        CommunityStepKind.codes,
      ]);
      expect(cubit.state.approvals, 3);
      await cubit.run();
      expect(cubit.state.failure, isNull);
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(kinds(), [9002, 9009]);
      final info = tagsOf(relay.written.first);
      for (final tag in [
        ..._membersOnly,
        ['name', 'Studio Lina'],
        ['about', 'Hello'],
        ['parent', 'top'],
      ]) {
        expect(info, contains(equals(tag)));
      }
      final tags = published.single.tags;
      expect(tags, contains(equals(['group', 'g', groupId.relay])));
      expect(tags, contains(equals(['future', 'tag'])));
      expect(tags.where((t) => t[0] == 'group'), hasLength(2));
      expect(tags.where((t) => t[0] == 'price'), hasLength(1));
      expect(published.single.content, 'kept');
      expect(apiCalls.single.$1, 'community-codes');
      expect(infos.single.isPrivate, isTrue);
      expect(changed, 1);
      // Private before anyone can subscribe to it.
      expect(signer.signed.where((k) => k != 22242), [9002, 30164, 9009]);
    });

    test('skips what is right already', () async {
      planEvents = [plansEvent(hasGroup: false)];
      numbers = CreatorCommunityData(groupId: groupId, freeCodes: 10);
      final cubit = await open(CommunityTask.addToSubscription);
      expect(cubit.state.kinds, [CommunityStepKind.addToPlans]);
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(relay.written, isEmpty);
      expect(apiCalls, isEmpty);
    });

    test('stays out when the relay leaves it open to read', () async {
      ignoresPrivate = true;
      planEvents = [plansEvent(hasGroup: false)];
      setInfo(const []);
      final cubit = await open(CommunityTask.addToSubscription);
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.notPrivate);
      expect(published, isEmpty);
      expect(kinds(), [9002]);
    });

    test('stays out when the relay refuses to make it private', () async {
      planEvents = [plansEvent(hasGroup: false)];
      setInfo(const []);
      relay.onWrite = (_) => (isAccepted: false, message: 'blocked: no');
      final cubit = await open(CommunityTask.addToSubscription);
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.refused);
      relay.isSilent = true;
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.noAnswer);
      expect(published, isEmpty);
      expect(apiCalls, isEmpty);
    });

    test('needs plans someone can subscribe to', () async {
      planEvents = [plansEvent(hasGroup: false, hasPrices: false)];
      final cubit = await open(CommunityTask.addToSubscription);
      expect(cubit.state.failure, CommunitySyncFailure.plansUnknown);
      planEvents = [];
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.plansUnknown);
      expect(relay.written, isEmpty);
    });

    test('a signed subscription is sent again, not signed again', () async {
      planEvents = [plansEvent(hasGroup: false)];
      failedPublishes = 3;
      final cubit = await open(CommunityTask.addToSubscription);
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.plansNotUpdated);
      expect(cubit.state.approvals, 1);
      expect(relay.written, isEmpty);
      expect(localDatabaseRepository.getPendingPlans(me), isNotNull);

      // Also in another window.
      await cubit.close();
      final next = await open(CommunityTask.addToSubscription);
      expect(next.state.approvals, 1);
      await next.run();
      expect(next.state.status, CommunitySyncStatus.done);
      expect(published.map((e) => e.id).toSet(), hasLength(1));
      expect(signer.signed.where((k) => k == 30164), hasLength(1));
      expect(localDatabaseRepository.getPendingPlans(me), isNull);
    });
  });

  group('taking it out', () {
    test('and keeping it private only changes the subscription', () async {
      final cubit = await open(CommunityTask.takeOut);
      expect(cubit.state.approvals, 1);
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(relay.written, isEmpty);
      expect(apiCalls, isEmpty);
      expect(numbersLoads, 0);
      final groups = published.single.tags.where((t) => t[0] == 'group');
      expect(groups.map((t) => t[1]), ['other']);
      expect(plansReplaced.last.communities, isNot(contains(groupId)));
    });

    test('and making it public does that last', () async {
      final cubit = await open(CommunityTask.takeOut);
      cubit.setBecomesPublic(isPublic: true);
      expect(cubit.state.approvals, 2);
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      final tags = tagsOf(relay.written.single);
      for (final flag in _membersOnly) {
        expect(tags.any((t) => t[0] == flag[0]), isFalse);
      }
      expect(tags, contains(equals(['parent', 'top'])));
      expect(signer.signed.where((k) => k != 22242), [30164, 9002]);
      expect(infos.single.isPrivate, isFalse);
    });

    test('never becomes public while it is still in the plans', () async {
      failedPublishes = 3;
      final cubit = await open(CommunityTask.takeOut);
      cubit.setBecomesPublic(isPublic: true);
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.plansNotUpdated);
      expect(relay.written, isEmpty);
      cubit.setBecomesPublic(isPublic: false);
      expect(cubit.state.becomesPublic, isTrue);
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(kinds(), [9002]);
      expect(published.map((e) => e.id).toSet(), hasLength(1));
    });

    test('goes on with making it public after a refusal', () async {
      final accept = relay.onWrite;
      relay.onWrite = (_) => (isAccepted: false, message: 'blocked: no');
      final cubit = await open(CommunityTask.takeOut);
      cubit.setBecomesPublic(isPublic: true);
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.refused);
      expect(cubit.state.approvals, 1);
      expect(published, hasLength(1));
      relay.onWrite = accept;
      await cubit.run();
      expect(cubit.state.status, CommunitySyncStatus.done);
      expect(published, hasLength(1));
      expect(kinds(), [9002, 9002]);
    });

    test('a refused signature changes nothing', () async {
      signer.refused.add(30164);
      final cubit = await open(CommunityTask.takeOut);
      await cubit.run();
      expect(cubit.state.failure, CommunitySyncFailure.notSigned);
      expect(published, isEmpty);
      await cubit.close();
      expect(changed, 0);
    });

    test('what was signed for it goes on without the choice', () async {
      failedPublishes = 3;
      final cubit = await open(CommunityTask.takeOut);
      await cubit.run();
      await cubit.close();
      final next = await open(CommunityTask.takeOut);
      expect(next.state.approvals, 0);
      await next.run();
      expect(next.state.status, CommunitySyncStatus.done);
      expect(signer.signed.where((k) => k == 30164), hasLength(1));
    });
  });
}
