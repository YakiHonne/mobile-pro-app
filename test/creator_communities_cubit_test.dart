import 'dart:convert';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/db/db_wrapper.dart';
import 'package:nostr_core_enhanced/db/nostr_cache_manager.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/community_sync_cubit/community_sync_cubit.dart';
import 'package:yaki_pro/logic/creator_communities_cubit/creator_communities_cubit.dart';
import 'package:yaki_pro/models/creator_community.dart';
import 'package:yaki_pro/models/creator_community_data.dart';
import 'package:yaki_pro/models/creator_plans.dart';
import 'package:yaki_pro/repositories/creator_communities_api.dart';
import 'package:yaki_pro/repositories/creator_plans_repository.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/utils/event_authenticity.dart';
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

/// Stands for Amber or a bunker: anything but a key in the app.
class _OutsideSigner implements EventSigner {
  _OutsideSigner(this._signer);

  final EventSigner _signer;

  @override
  String getPublicKey() => _signer.getPublicKey();

  @override
  bool canSign() => true;

  @override
  bool isGuest() => false;

  @override
  Future<void> sign(Event event) => _signer.sign(event);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late FakeCommunityRelay relay;
  late String me;
  late List<List<String>>? planTags;
  late Object? apiBody;
  late GroupsList? groupsList;
  late List<String> userRelays;
  late int apiCalls;
  late int plansTime;
  late List<Event> published;
  late Duration listDelay;
  final opened = <CreatorCommunitiesCubit>[];

  void addCommunity(
    String id, {
    String name = '',
    List<List<String>> flags = const [],
    List<String> roles = const ['admin'],
    int members = 2,
    String? signedBy,
    FakeCommunityRelay? on,
  }) {
    final target = on ?? relay;
    target.stored.addAll([
      target.event(
        39000,
        group: id,
        pubkey: signedBy,
        tags: [
          ['name', name],
          ...flags,
        ],
      ),
      target.event(
        39001,
        group: id,
        pubkey: signedBy,
        tags: [
          ['p', me, ...roles],
        ],
      ),
      target.event(
        39002,
        group: id,
        pubkey: signedBy,
        tags: [
          for (var i = 0; i < members; i++) ['p', '$i' * 64],
        ],
      ),
    ]);
  }

  Map<String, dynamic> apiCommunity(
    String id, {
    int free = 10,
    int waiting = 0,
    bool autoSync = true,
    List<bool> ended = const [],
  }) => {
    'relay': relay.url,
    'group_id': id,
    'settings': {'auto_sync': autoSync, 'grace_days': 3},
    'codes': {'free': free},
    'waiting': [
      for (var i = 0; i < waiting; i++) {'pubkey': '$i' * 64, 'since': 1},
    ],
    'to_remove': [
      for (final due in ended) {'pubkey': 'e', 'ended_at': 1, 'due': due},
    ],
  };

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    published = [];
    plansTime = 1;
    dotenv.testLoad(fileInput: 'YAKIPRO_GATEWAY_PUBKEY=gateway');
    final keys = Keychain.generate();
    currentSigner = Bip340EventSigner(keys.private, keys.public);
    me = keys.public;
    nc = _FakeCore();
    relay = await FakeCommunityRelay.start();
    planTags = [];
    apiBody = {'communities': <Object>[]};
    groupsList = const GroupsList();
    userRelays = [];
    apiCalls = 0;
    listDelay = Duration.zero;
  });

  tearDown(() async {
    for (final cubit in opened) {
      await cubit.close();
    }
    opened.clear();
    await relay.stop();
    currentSigner = null;
  });

  Future<CreatorCommunitiesCubit> load({
    CreatorCommunitiesCubit? cubit,
    Future<void> Function(CreatorCommunitiesCubit cubit)? start,
  }) async {
    final loaded =
        cubit ??
        CreatorCommunitiesCubit(
          premiumRelay: relay.url,
          api: CreatorCommunitiesApi(
            request: (_, _, _) async {
              apiCalls++;
              return apiBody == null
                  ? throw StateError('offline')
                  : (status: 200, body: apiBody);
            },
            renewSession: () async => false,
          ),
          plans: CreatorPlansRepository(
            publish: (event) async {
              published.add(event);
              return true;
            },
            fetch: (creator) async => CreatorPlansFetchResult(
              events: [
                if (planTags case final tags?)
                  Event.withoutSignature(
                    kind: 30164,
                    pubkey: creator,
                    content: '',
                    createdAt: plansTime,
                    tags: [
                      ['d', 'gateway'],
                      ...tags,
                    ],
                  ),
              ],
              asked: 1,
              answered: planTags == null ? 0 : 1,
            ),
          ),
          loadGroupsList: (_) async {
            await Future<void>.delayed(listDelay);
            return groupsList;
          },
          userRelays: () => userRelays,
        );
    if (cubit == null) opened.add(loaded);
    await (start?.call(loaded) ?? loaded.load());
    return loaded;
  }

  test('sorts by access, then name, with the member count', () async {
    addCommunity('p', name: 'Open');
    addCommunity(
      'i',
      name: 'Zeta',
      flags: [
        ['closed'],
      ],
    );
    addCommunity(
      'i2',
      name: 'alpha',
      flags: [
        ['private'],
      ],
    );
    addCommunity('s', name: 'Studio', members: 7);
    planTags = [
      ['group', 's', relay.url],
    ];

    final state = (await load()).state;
    expect(state.communities.map((c) => c.name), [
      'Studio',
      'alpha',
      'Zeta',
      'Open',
    ]);
    expect(state.communities.map((c) => c.access), [
      CommunityAccess.subscribers,
      CommunityAccess.inviteOnly,
      CommunityAccess.inviteOnly,
      CommunityAccess.public,
    ]);
    expect(state.communities.first.membersCount, 7);
    expect(state.unreachable, isEmpty);
    expect(state.isLoading, isFalse);
  });

  test('lists admins only, and only what the relay itself signed', () async {
    addCommunity('admin', name: 'Admin');
    addCommunity('none', name: 'No role', roles: []);
    addCommunity('both', name: 'Both', roles: ['moderator', 'admin']);
    addCommunity('mod', name: 'Moderator', roles: ['moderator']);
    addCommunity('forged', name: 'Forged', signedBy: 'f' * 64);

    expect((await load()).state.communities.map((c) => c.name), [
      'Admin',
      'Both',
      'No role',
    ]);
  });

  test('the newest admin list decides', () async {
    addCommunity('g', name: 'Old');
    relay.stored.add(
      relay.event(
        39001,
        group: 'g',
        createdAt: 1900000000,
        tags: [
          ['p', me, 'moderator'],
        ],
      ),
    );
    expect((await load()).state.communities, isEmpty);
  });

  test('signs in to see private communities', () async {
    relay.isPrivate = true;
    addCommunity('g', name: 'Private');
    expect((await load()).state.communities.single.name, 'Private');
    expect(relay.signIns, greaterThan(0));
  });

  test('does not sign in to the relays of the user\'s own posts', () async {
    final own = await FakeCommunityRelay.start();
    addTearDown(own.stop);
    addCommunity('g', name: 'There', on: own);
    userRelays = [own.url];
    expect((await load()).state.communities.single.name, 'There');
    expect(own.signIns, 0);
  });

  test('names a relay that is down and keeps what it showed before', () async {
    addCommunity('g', name: 'Kept');
    final other = await FakeCommunityRelay.start();
    addTearDown(other.stop);
    addCommunity('o', name: 'Other', on: other);
    groupsList = GroupsList(
      tags: [
        ['r', other.url],
      ],
    );
    final cubit = await load();
    expect(cubit.state.communities, hasLength(2));

    final host = other.url.replaceFirst('ws://', '');
    await other.stop();
    await cubit.load();
    expect(cubit.state.communities.map((c) => c.name), ['Kept', 'Other']);
    expect(cubit.state.unreachable, [host]);
  });

  test('a user relay that is down is not reported', () async {
    userRelays = ['ws://127.0.0.1:1'];
    expect((await load()).state.unreachable, isEmpty);
  });

  test('a relay without communities is not reported', () async {
    final plain = await FakeCommunityRelay.start()
      ..supportedNips = [1];
    addTearDown(plain.stop);
    userRelays = [plain.url];
    await load();
    expect(plain.received, isEmpty);
  });

  test('without known plans the relay and our API decide', () async {
    planTags = null;
    addCommunity(
      's',
      name: 'Studio',
      flags: [
        ['private'],
        ['restricted'],
        ['closed'],
      ],
    );
    addCommunity('p', name: 'Open');
    final state = (await load()).state;
    expect(state.arePlansKnown, isFalse);
    expect(state.communities.first.access, CommunityAccess.subscribers);
    expect(state.communities.last.access, CommunityAccess.public);
  });

  test('the subscription also lists what the user cannot manage', () async {
    addCommunity('mod', name: 'Moderated', roles: ['moderator'], members: 3);
    planTags = [
      ['group', 'mod', relay.url],
      ['group', 'gone', relay.url],
      ['group', '', relay.url],
      ['group', 'short'],
    ];
    final state = (await load()).state;
    expect(state.communities, isEmpty);
    expect(state.included, hasLength(2));
    final moderated = state.included.firstWhere((c) => c.groupId.id == 'mod');
    expect(moderated.name, 'Moderated');
    expect(moderated.membersCount, 3);
  });

  group('changes to sync', () {
    setUp(() {
      addCommunity('s', name: 'Studio');
      planTags = [
        ['group', 's', relay.url],
      ];
    });

    test('counts one per event a sync would send', () async {
      apiBody = {
        'communities': [
          apiCommunity('s', free: 0, waiting: 2, ended: [true, false]),
        ],
      };
      final state = (await load()).state;
      expect(state.communities.single.changes, 3);
      expect(state.communities.single.data!.dueCount, 1);
      expect(state.toSync!.name, 'Studio');
    });

    test('people who are not due yet need no sync', () async {
      apiBody = {
        'communities': [
          apiCommunity('s', ended: [false]),
        ],
      };
      final state = (await load()).state;
      expect(state.communities.single.changes, 0);
      expect(state.toSync, isNull);
    });

    test('no banner when syncing on opening is off', () async {
      apiBody = {
        'communities': [apiCommunity('s', waiting: 1, autoSync: false)],
      };
      final state = (await load()).state;
      expect(state.communities.single.changes, 1);
      expect(state.toSync, isNull);
    });

    test('Later hides the banner until the app is opened again', () async {
      apiBody = {
        'communities': [apiCommunity('s', waiting: 1)],
      };
      final cubit = await load();
      expect(cubit.state.toSync, isNotNull);
      cubit.hideBanner();
      expect(cubit.state.toSync, isNull);
      expect((await load()).state.toSync, isNull);
    });

    test('no numbers and no changes when our API is down', () async {
      apiBody = null;
      final community = (await load()).state.communities.single;
      expect(community.data, isNull);
      expect(community.changes, 0);
      expect(community.access, CommunityAccess.subscribers);
    });

    test('active subscribers are unknown again when our API stops', () async {
      apiBody = {
        'communities': <Object>[],
        'active_subscribers': [
          {'pubkey': 'a'},
          {'pubkey': 'b'},
        ],
      };
      final cubit = await load();
      expect(cubit.state.activeSubscribers, 2);
      apiBody = null;
      expect((await load(cubit: cubit)).state.activeSubscribers, isNull);
    });

    test('a community out of the subscription has nothing to sync', () async {
      planTags = [];
      apiBody = {
        'communities': [apiCommunity('s', waiting: 1)],
      };
      final community = (await load()).state.communities.single;
      expect(community.access, CommunityAccess.public);
      expect(community.changes, 0);
    });
  });

  group('sync settings', () {
    setUp(() {
      addCommunity('s', name: 'Studio');
      planTags = [
        ['group', 's', relay.url],
      ];
      apiBody = {
        'communities': [apiCommunity('s', waiting: 1)],
      };
    });

    CreatorCommunityData data(CreatorCommunitiesCubit cubit) =>
        cubit.state.communities.single.data!;

    test('are saved and shown right away', () async {
      final cubit = await load();
      final id = GroupId('s', relay.url);
      final saving = cubit.saveSettings(id, graceDays: 7);
      expect(data(cubit).graceDays, 7);
      expect(cubit.state.isSavingSettings, isTrue);
      expect(await cubit.saveSettings(id, graceDays: 0), isFalse);
      expect(await saving, isTrue);
      expect(cubit.state.isSavingSettings, isFalse);
    });

    test('go back when our API did not save them', () async {
      final cubit = await load();
      apiBody = null;
      final saving = cubit.saveSettings(
        GroupId('s', relay.url),
        isAutoSync: false,
      );
      expect(data(cubit).isAutoSync, isFalse);
      expect(await saving, isFalse);
      expect(data(cubit).isAutoSync, isTrue);
    });

    test('cannot be saved before the first codes', () async {
      apiBody = {'communities': <Object>[]};
      final cubit = await load();
      expect(data(cubit).isRegistered, isFalse);
      expect(data(cubit).freeCodes, 0);
      expect(cubit.state.communities.single.changes, 1);
      final calls = apiCalls;
      expect(
        await cubit.saveSettings(GroupId('s', relay.url), graceDays: 3),
        isFalse,
      );
      expect(apiCalls, calls);
    });
  });

  group('opening the sync by itself', () {
    setUp(() {
      addCommunity('s', name: 'Studio');
      planTags = [
        ['group', 's', relay.url],
      ];
    });

    Future<CreatorCommunitiesCubit> check() =>
        load(start: (cubit) => cubit.checkPeople());

    test('happens when someone waits, once', () async {
      apiBody = {
        'communities': [apiCommunity('s', waiting: 1)],
      };
      final names = <String>[];
      final cubit = await load(
        start: (cubit) {
          cubit.stream.listen((s) => names.addAll([?s.toOpen?.name]));
          return cubit.checkPeople();
        },
      );
      await Future<void>.delayed(Duration.zero);
      // Never before its name is known.
      expect(names.toSet(), {'Studio'});
      expect(cubit.state.toOpen!.name, 'Studio');
      cubit.setSyncShown();
      expect(cubit.state.toOpen, isNull);
      expect((await check()).state.toOpen, isNull);
    });

    test('is not for a moderator whose own subscription ended', () async {
      relay.stored
        ..removeWhere((e) => e['kind'] == 39001)
        ..add(
          relay.event(
            39001,
            group: 's',
            tags: [
              ['p', me, 'admin'],
              ['p', 'e', 'moderator'],
            ],
          ),
        );
      apiBody = {
        'communities': [
          apiCommunity('s', ended: [true]),
        ],
      };
      final cubit = await check();
      expect(cubit.state.toOpen, isNull);
      expect(cubit.state.communities.single.changes, 0);
      expect(cubit.state.communities.single.data!.ended, isEmpty);
    });

    test('follows roles that are changed in Manage community', () async {
      apiBody = {
        'communities': [
          apiCommunity('s', ended: [true]),
        ],
      };
      final cubit = await load();
      CreatorCommunity studio() => cubit.state.communities.single;
      expect(studio().changes, 1);
      final manage = cubit.manage(studio());
      manage.onChanged(studio().groupId, staff: {me, 'e'});
      expect(studio().changes, 0);
      manage.onChanged(studio().groupId, staff: {me});
      expect(studio().changes, 1);
      await manage.close();
    });

    test('an outside signer hears of removals once roles are known', () async {
      currentSigner = _OutsideSigner(currentSigner!);
      apiBody = {
        'communities': [
          apiCommunity('s', ended: [true]),
        ],
      };
      final cubit = await check();
      expect(relay.signIns, 0);
      expect(cubit.state.toOpen, isNull);
      await cubit.load();
      expect(cubit.state.toOpen, isNotNull);
    });

    test('happens when someone has to be removed', () async {
      apiBody = {
        'communities': [
          apiCommunity('s', ended: [true]),
        ],
      };
      expect((await check()).state.toOpen, isNotNull);
    });

    test('is not for invites, later removals or when it is off', () async {
      for (final community in [
        apiCommunity('s', free: 0),
        apiCommunity('s', ended: [false]),
        apiCommunity('s', waiting: 1, autoSync: false),
      ]) {
        apiBody = {
          'communities': [community],
        };
        expect((await check()).state.toOpen, isNull);
      }
      expect(relay.received, isEmpty);
    });

    test('needs a community that is in the known subscription', () async {
      apiBody = {
        'communities': [apiCommunity('s', waiting: 1)],
      };
      planTags = [];
      expect((await check()).state.toOpen, isNull);
      planTags = null;
      final state = (await check()).state;
      expect(state.toOpen, isNull);
      expect(state.toSync, isNull);
    });

    test('a sync asks an outside signer about no other relay', () async {
      final other = await FakeCommunityRelay.start();
      addTearDown(other.stop);
      groupsList = GroupsList(
        tags: [
          ['group', 'x', other.url],
        ],
      );
      currentSigner = _OutsideSigner(currentSigner!);
      apiBody = {
        'communities': [apiCommunity('s', waiting: 1)],
      };
      final cubit = await check();
      final community = cubit.state.toOpen!;
      final calls = apiCalls;
      cubit.sync(community, CommunityTask.sync)
        ..onChanged()
        ..close();
      await eventually(() => apiCalls > calls);
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(other.received, isEmpty);
      expect(relay.signIns, 0);
    });

    test('what our API missed outlives the home screen', () async {
      apiBody = {
        'communities': [apiCommunity('s', waiting: 1)],
      };
      final first = await check();
      final community = first.state.toOpen!;
      final sync = first.sync(community, CommunityTask.sync);
      await sync.start();
      apiBody = null;
      await sync.run();
      expect(sync.state.failure, CommunitySyncFailure.notSaved);
      await sync.close();
      await first.close();

      apiBody = {
        'communities': [apiCommunity('s')],
      };
      final next = (await check()).sync(community, CommunityTask.sync);
      final calls = apiCalls;
      await next.start();
      // Saves it, then asks for the numbers.
      expect(apiCalls, calls + 2);
      expect(next.state.status, CommunitySyncStatus.done);
      await next.close();
    });

    test('Later also stops it', () async {
      apiBody = {
        'communities': [apiCommunity('s', waiting: 1)],
      };
      final cubit = await check();
      cubit.hideBanner();
      expect(cubit.state.toOpen, isNull);
    });
  });

  test('knows which relays work with subscriptions', () async {
    final cubit = await load();
    expect(cubit.worksWithSubscriptions(GroupId('g', relay.url)), isTrue);
    expect(
      cubit.worksWithSubscriptions(GroupId('g', 'wss://pyramid.fiatjaf.com/')),
      isTrue,
    );
    expect(
      cubit.worksWithSubscriptions(GroupId('g', 'wss://groups.example.org')),
      isFalse,
    );
  });

  test('an answer for the previous account is dropped', () async {
    addCommunity('g', name: 'Mine');
    final cubit = await load();
    final loading = cubit.load();
    final keys = Keychain.generate();
    currentSigner = Bip340EventSigner(keys.private, keys.public);
    await loading;
    expect(cubit.state.isLoading, isTrue);
  });

  test('a relay in both lists is asked signed in', () async {
    final both = await FakeCommunityRelay.start()
      ..isPrivate = true;
    addTearDown(both.stop);
    addCommunity('g', name: 'Private', on: both);
    userRelays = [both.url];
    groupsList = GroupsList(
      tags: [
        ['r', both.url],
      ],
    );
    listDelay = const Duration(milliseconds: 600);
    expect((await load()).state.communities.single.name, 'Private');
  });

  test('says so when signing in is refused, and asks again on retry', () async {
    relay
      ..isPrivate = true
      ..acceptsSignIn = false;
    addCommunity('g', name: 'Private');
    final cubit = await load();
    expect(cubit.state.communities, isEmpty);
    expect(cubit.state.unreachable, hasLength(1));

    relay.acceptsSignIn = true;
    await cubit.load();
    expect(cubit.state.communities.single.name, 'Private');
    expect(cubit.state.unreachable, isEmpty);
  });

  test('a refresh does not sign in again', () async {
    addCommunity('g', name: 'Mine');
    final cubit = await load();
    final signIns = relay.signIns;
    await cubit.load();
    await cubit.load();
    expect(signIns, greaterThan(0));
    expect(relay.signIns, signIns);
  });

  test('the Plans tab asks an outside signer for nothing', () async {
    addCommunity('s', name: 'Studio', members: 5);
    planTags = [
      ['group', 's', relay.url],
    ];
    currentSigner = _OutsideSigner(currentSigner!);
    final cubit = await load(start: (cubit) => cubit.loadForPlans());
    expect(cubit.state.included.single.name, 'Studio');
    expect(cubit.state.included.single.membersCount, 5);
    expect(relay.signIns, 0);
    expect(apiCalls, 0);

    await cubit.loadOnce();
    expect(cubit.state.communities.single.name, 'Studio');
    expect(relay.signIns, greaterThan(0));
    expect(apiCalls, 1);
    await cubit.loadOnce();
    expect(apiCalls, 1);
  });

  test('nothing is opened after closing during a load', () async {
    addCommunity('g', name: 'Mine');
    final cubit = await load();
    final loading = cubit.load();
    await cubit.close();
    await loading;
    final received = relay.received.length;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(relay.received, hasLength(received));
  });

  group('isAuthentic', () {
    Future<Event> signed() async {
      final event = Event.withoutSignature(
        kind: 10009,
        pubkey: me,
        content: '',
        createdAt: 5,
        tags: [
          ['r', 'wss://groups.example'],
        ],
      );
      await currentSigner!.sign(event);
      return event;
    }

    test('accepts what the user signed', () async {
      expect(isAuthentic(await signed()), isTrue);
    });

    test('refuses made up and changed events', () async {
      final event = await signed();
      Event copy({List<List<String>>? tags, String? sig}) => Event(
        id: event.id,
        pubkey: event.pubkey,
        createdAt: event.createdAt,
        kind: event.kind,
        content: event.content,
        tags: tags ?? event.tags,
        sig: sig ?? event.sig,
      );
      expect(isAuthentic(copy()), isTrue);
      expect(isAuthentic(copy(sig: 'c' * 128)), isFalse);
      expect(isAuthentic(copy(sig: '')), isFalse);
      expect(
        isAuthentic(
          copy(
            tags: [
              ['r', 'wss://evil.example'],
            ],
          ),
        ),
        isFalse,
      );
    });
  });

  test('follows what Manage community changes', () async {
    addCommunity('s', name: 'Studio', members: 2);
    addCommunity('o', name: 'Open');
    planTags = [
      ['group', 's', relay.url],
      ['group', 'o', relay.url],
    ];
    final cubit = await load();
    CreatorCommunity studio() =>
        cubit.state.communities.firstWhere((c) => c.groupId.id == 's');
    final manage = cubit.manage(studio());
    expect(manage.isAccessLocked, isTrue);

    relay.stored.addAll([
      relay.event(
        39000,
        group: 's',
        tags: [
          ['name', 'Renamed'],
        ],
      ),
      relay.event(
        39002,
        group: 's',
        tags: [
          for (var i = 0; i < 5; i++) ['p', '$i' * 64],
        ],
      ),
    ]);
    await manage.load();
    expect(studio().name, 'Renamed');
    expect(studio().membersCount, 5);
    expect(studio().isForSubscribers, isTrue);
    expect(cubit.state.included, hasLength(2));

    // The relay can still answer with it for a moment.
    manage.onDeleted(studio().groupId);
    await cubit.load();
    expect(cubit.state.communities.map((c) => c.name), ['Open']);
    manage.onPlansPublished(
      CreatorPlans(
        Event.withoutSignature(
          kind: 30164,
          pubkey: me,
          content: '',
          createdAt: 2,
          tags: [
            ['group', 'o', relay.url],
          ],
        ),
      ),
    );
    expect(cubit.state.included.map((c) => c.groupId.id), ['o']);

    await manage.close();
    await cubit.close();
    manage.onChanged(GroupId('o', relay.url), membersCount: 1);
    manage.onDeleted(GroupId('o', relay.url));
  });

  test('sends plans that were left over after deleting', () async {
    addCommunity('s', name: 'Studio');
    planTags = [
      ['group', 's', relay.url],
    ];
    Future<String> plans(int createdAt, {bool isForged = false}) async {
      final event = Event.withoutSignature(
        kind: 30164,
        pubkey: me,
        content: '',
        createdAt: createdAt,
        tags: [
          ['d', 'gateway'],
        ],
      );
      await currentSigner!.sign(event);
      if (isForged) event.sig = '0' * 128;
      return jsonEncode(event.toJson());
    }

    await localDatabaseRepository.setPendingPlans(me, await plans(2));
    expect((await load()).state.included, isEmpty);
    expect(published, hasLength(1));
    expect(localDatabaseRepository.getPendingPlans(me), isNull);

    plansTime = 2;
    // Not when newer ones exist, and only what the user signed.
    for (final event in [
      await plans(1),
      await plans(3, isForged: true),
      'broken',
    ]) {
      await localDatabaseRepository.setPendingPlans(me, event);
      expect((await load()).state.included, hasLength(1));
      expect(localDatabaseRepository.getPendingPlans(me), isNull);
    }
    expect(published, hasLength(1));
  });

  test('the next change of the plans builds on the ones left over', () async {
    final pending = Event.withoutSignature(
      kind: 30164,
      pubkey: me,
      content: '',
      createdAt: 5,
      tags: [
        ['d', 'gateway'],
        ['group', 'kept', relay.url],
      ],
    );
    await currentSigner!.sign(pending);
    await localDatabaseRepository.setPendingPlans(
      me,
      jsonEncode(pending.toJson()),
    );
    Future<OwnPlans> loadPlans({required bool isReliable}) =>
        CreatorPlansRepository(
          fetch: (_) async => CreatorPlansFetchResult(
            events: const [],
            asked: 1,
            answered: isReliable ? 1 : 0,
          ),
        ).load(me);
    expect((await loadPlans(isReliable: true)).plans?.event.id, pending.id);
    expect((await loadPlans(isReliable: false)).isKnown, isFalse);
  });

  test('a slow answer does not bring replaced plans back', () async {
    addCommunity('s', name: 'Studio');
    planTags = [
      ['group', 's', relay.url],
    ];
    final cubit = await load();
    final manage = cubit.manage(cubit.state.communities.single);
    manage.onPlansPublished(
      CreatorPlans(
        Event.withoutSignature(
          kind: 30164,
          pubkey: me,
          content: '',
          createdAt: 2,
          tags: const [],
        ),
      ),
    );
    await cubit.load();
    expect(cubit.state.included, isEmpty);
    await manage.close();
  });

  group('a community made here', () {
    CreatorCommunity made(String id, {bool isForSubscribers = false}) {
      final groupId = GroupId(id, relay.url);
      return CreatorCommunity(
        groupId: groupId,
        info: GroupInfo(groupId: groupId, name: 'Made here'),
        isForSubscribers: isForSubscribers,
      );
    }

    test('stays while an older answer comes in', () async {
      addCommunity('old', name: 'Old');
      listDelay = const Duration(milliseconds: 200);
      final cubit = await load(
        start: (cubit) async {
          final loading = cubit.load();
          final create = cubit.create();
          create.onCreated(made('new'));
          expect(cubit.state.communities.single.name, 'Made here');
          await loading;
          await create.close();
        },
      );
      expect(cubit.state.communities.map((c) => c.name), ['Made here', 'Old']);
    });

    test('follows the relay after the next load', () async {
      final cubit = await load();
      final create = cubit.create()..onCreated(made('new'));
      final manage = cubit.manage(made('new'));
      manage.onChanged(made('new').groupId, membersCount: 4);
      expect(cubit.state.communities.single.membersCount, 4);
      addCommunity('new', name: 'From the relay');
      await cubit.load();
      expect(cubit.state.communities.single.name, 'From the relay');
      relay.stored.clear();
      await cubit.load();
      expect(cubit.state.communities, isEmpty);
      await create.close();
      await manage.close();
    });

    test('for subscribers gets its numbers and can be deleted', () async {
      final cubit = await load();
      final calls = apiCalls;
      final create = cubit.create();
      final groupId = made('s').groupId;
      create.onPlansPublished(
        CreatorPlans(
          Event.withoutSignature(
            kind: 30164,
            pubkey: me,
            content: '',
            createdAt: 9,
            tags: [
              ['group', groupId.id, groupId.relay],
            ],
          ),
        ),
      );
      addCommunity('s', name: 'Studio');
      apiBody = {
        'communities': [apiCommunity('s')],
      };
      create.onCreated(made('s', isForSubscribers: true));
      expect(cubit.state.communities.single.isForSubscribers, isTrue);
      await eventually(
        () => cubit.state.communities.single.data?.freeCodes == 10,
      );
      expect(apiCalls, calls + 1);
      final manage = cubit.manage(made('s'))..onDeleted(groupId);
      expect(cubit.state.communities, isEmpty);
      await create.close();
      await manage.close();
    });

    test('that was left half made is looked up again', () async {
      final cubit = await load();
      final calls = apiCalls;
      cubit.create().onLeftUnfinished();
      await eventually(() => apiCalls > calls && !cubit.state.isLoading);
    });
  });
}
