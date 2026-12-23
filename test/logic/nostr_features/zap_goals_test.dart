import 'dart:convert';

// Used to construct a BOLT11 fixture for the app's decoder.
// ignore: depend_on_referenced_packages
import 'package:bech32/bech32.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/db/nostr_cache_manager.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/nostr_core.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:yaki_pro/common/nostr_features/zap_goals.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/models/article_model.dart';
import 'package:yaki_pro/models/yakipro_subscription_model.dart';
import 'package:yaki_pro/models/yakipro_user_model.dart';
import 'package:yaki_pro/views/widgets/zap_goal_fields.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final author = _signer(1);
  final provider = _signer(2);
  final sender = _signer(3);

  setUp(() {
    currentSigner = null;
    currentUserRelayList = UserRelayList(
      pubkey: author.getPublicKey(),
      relays: {},
      createdAt: 0,
      refreshedTimestamp: 0,
    );
  });

  Future<Event> articleVersion(
    int timestamp, {
    List<String>? goal,
    String content = 'Article',
  }) async => (await Event.genEvent(
    signer: author,
    kind: EventKind.LONG_FORM,
    createdAt: timestamp,
    content: content,
    tags: [
      ['d', 'article'],
      ?goal,
    ],
  ))!;

  Future<Event> signedGoal({
    List<List<String>>? tags,
    int kind = zapGoalKind,
  }) async => (await Event.genEvent(
    signer: author,
    kind: kind,
    content: 'Funding goal',
    tags:
        tags ??
        [
          ['amount', '100000'],
          ['relays', 'wss://relay.example'],
        ],
  ))!;

  group('article goal tags', () {
    test('article keeps the complete goal tag through local storage', () async {
      final tag = ['goal', 'goal-id', 'wss://relay.example', 'extension'];
      final event = await articleVersion(1800000000, goal: tag);
      final article = Article.fromJson(Article.fromEvent(event).toJson());

      expect(article.goalTags, [tag]);
      expect(
        article.address,
        '${EventKind.LONG_FORM}:${author.getPublicKey()}:article',
      );
    });

    test('a newer remote version adds or removes the goal', () async {
      final tag = ['goal', 'goal-id', 'wss://relay.example'];
      final local = Article.fromEvent(await articleVersion(1800000000));
      final added = await articleVersion(1800000001, goal: tag);
      final removed = await articleVersion(1800000002);

      expect(local.goalTagForVersion(null), isNull);
      expect(local.goalTagForVersion(added), tag);
      expect(Article.fromEvent(added).goalTagForVersion(removed), isNull);
    });

    test('an older remote version never overrides the local goal', () async {
      final tag = ['goal', 'goal-id'];
      final local = Article.fromEvent(
        await articleVersion(1800000005, goal: tag),
      );
      final older = await articleVersion(1800000001);

      expect(local.goalTagForVersion(older), tag);
    });

    test('equal timestamps resolve to the lowest id', () async {
      final first = await articleVersion(
        1800000000,
        goal: ['goal', 'first'],
        content: 'one',
      );
      final second = await articleVersion(
        1800000000,
        goal: ['goal', 'second'],
        content: 'two',
      );
      final (low, high) = first.id.compareTo(second.id) < 0
          ? (first, second)
          : (second, first);
      final lowTag = low.tags.firstWhere((tag) => tag.first == 'goal');
      final highTag = high.tags.firstWhere((tag) => tag.first == 'goal');

      expect(Article.fromEvent(high).goalTagForVersion(low), lowTag);
      expect(Article.fromEvent(low).goalTagForVersion(high), lowTag);
      expect(Article.fromEvent(high).goalTagForVersion(high), highTag);
    });

    test('a version of another article is ignored', () async {
      final local = Article.fromEvent(await articleVersion(1800000000));
      final other = (await Event.genEvent(
        signer: author,
        kind: EventKind.LONG_FORM,
        createdAt: 1800000009,
        content: 'Other',
        tags: [
          ['d', 'another'],
          ['goal', 'other-goal'],
        ],
      ))!;

      expect(local.goalTagForVersion(other), isNull);
    });

    test('a cached article picks up a goal added elsewhere and respects '
        'removal', () async {
      const relay = 'wss://relay.example';
      final earlier = await articleVersion(1800000000);
      final articleAddress = Article.fromEvent(earlier).address;
      final goal = (await ZapGoals.sign(
        ZapGoalDraft(BigInt.from(100), 'Funding goal', null),
        author,
        [relay],
        articleAddress: articleAddress,
      ))!;
      expect(goal.aTags, [articleAddress]);
      final added = await articleVersion(
        1800000001,
        goal: ['goal', goal.id, relay],
      );
      final removed = await articleVersion(1800000002);

      final core = _GoalRelay([added, goal]);
      nc = core;
      final cached = Article.fromEvent(earlier);
      final lookup = ZapGoals.forArticle(cached);
      expect(ZapGoals.forArticle(cached), same(lookup));
      expect(
        (await lookup.timeout(const Duration(seconds: 2)))?.event.id,
        goal.id,
      );

      core.events = [removed, goal];
      expect(await ZapGoals.forArticle(Article.fromEvent(added)), isNull);
    });
  });

  group('ZapGoal.parse', () {
    test('accepts a signed wss goal and exposes its fields', () async {
      final event = await signedGoal(
        tags: [
          ['amount', '21000'],
          ['relays', 'wss://relay.example', 'ws://insecure.example'],
          ['closed_at', '1700000000'],
        ],
      );
      final goal = ZapGoal.parse(event)!;

      expect(goal.satsText, '21');
      expect(goal.relays, ['wss://relay.example']);
      expect(goal.closedAt, 1700000000);
      expect(goal.closed, isTrue);
    });

    test('rejects a wrong kind, bad amount, or missing wss relay', () async {
      expect(ZapGoal.parse(await signedGoal(kind: 1)), isNull);
      expect(
        ZapGoal.parse(
          await signedGoal(
            tags: [
              ['amount', '0'],
              ['relays', 'wss://relay.example'],
            ],
          ),
        ),
        isNull,
      );
      expect(
        ZapGoal.parse(
          await signedGoal(
            tags: [
              ['amount', 'abc'],
              ['relays', 'wss://relay.example'],
            ],
          ),
        ),
        isNull,
      );
      expect(
        ZapGoal.parse(
          await signedGoal(
            tags: [
              ['amount', '1000'],
              ['relays', 'ws://insecure.example'],
            ],
          ),
        ),
        isNull,
      );
      expect(
        ZapGoal.parse(
          await signedGoal(
            tags: [
              ['amount', '1000'],
            ],
          ),
        ),
        isNull,
      );
    });

    test('rejects an event that was modified after signing', () async {
      final event = await signedGoal();
      expect(ZapGoal.parse(event), isNotNull);

      event.tags[0][1] = '999000';
      expect(ZapGoal.parse(event), isNull);
    });
  });

  group('verifiedReceipt', () {
    final articleAddress =
        '${EventKind.LONG_FORM}:${author.getPublicKey()}:article';

    Future<Event> zapRequest({
      List<List<String>> extra = const [],
      String amount = '21000',
    }) async => (await Event.genEvent(
      signer: sender,
      kind: EventKind.ZAP_REQUEST,
      content: '',
      createdAt: 1800000000,
      tags: [
        ['p', author.getPublicKey()],
        ['amount', amount],
        ...extra,
      ],
    ))!;

    Future<Event> receipt(
      Event request, {
      List<List<String>> extra = const [],
      EventSigner? signer,
      int time = 1800000001,
      String? invoiceFor,
    }) async {
      final description = request.toJsonString();
      return (await Event.genEvent(
        signer: signer ?? provider,
        kind: EventKind.ZAP,
        content: '',
        createdAt: time,
        tags: [
          ['p', author.getPublicKey()],
          ['description', description],
          ['bolt11', _invoice(invoiceFor ?? description)],
          ...extra,
        ],
      ))!;
    }

    int? verified(
      Event event, {
      String? goalId,
      String? address,
      int? closedAt,
    }) => ZapGoals.verifiedReceipt(
      event,
      provider.getPublicKey(),
      author.getPublicKey(),
      goalId: goalId,
      articleAddress: address,
      closedAt: closedAt,
    )?.millisats;

    test('counts earlier authorized receipts and rejects forgeries', () async {
      final request = await zapRequest(
        extra: [
          ['a', articleAddress],
        ],
      );
      final tags = [
        ['a', articleAddress],
      ];
      final valid = await receipt(request, extra: tags);
      final forged = await receipt(request, extra: tags, signer: sender);
      final late = await receipt(request, extra: tags, time: 1800000003);

      int? check(Event event, String address) => verified(
        event,
        goalId: 'new-goal-id',
        address: address,
        closedAt: 1800000002,
      );

      expect(check(valid, articleAddress), 21000);
      expect(check(forged, articleAddress), isNull);
      expect(check(late, articleAddress), isNull);
      expect(
        check(
          valid,
          '${EventKind.LONG_FORM}:${sender.getPublicKey()}:elsewhere',
        ),
        isNull,
      );
    });

    test('matches a goal through the e tag on request and receipt', () async {
      final request = await zapRequest(
        extra: [
          ['e', 'goal-id'],
        ],
      );
      final matching = await receipt(
        request,
        extra: [
          ['e', 'goal-id'],
        ],
      );
      final missingOnReceipt = await receipt(request);

      expect(verified(matching, goalId: 'goal-id'), 21000);
      expect(verified(matching, goalId: 'other-goal'), isNull);
      expect(verified(missingOnReceipt, goalId: 'goal-id'), isNull);
    });

    test('rejects a receipt closed before it was paid', () async {
      final request = await zapRequest(
        extra: [
          ['e', 'goal-id'],
        ],
      );
      final event = await receipt(
        request,
        extra: [
          ['e', 'goal-id'],
        ],
        time: 1800000010,
      );

      expect(verified(event, goalId: 'goal-id', closedAt: 1800000009), isNull);
      expect(verified(event, goalId: 'goal-id', closedAt: 1800000010), 21000);
    });

    test('rejects an invoice whose description hash differs', () async {
      final request = await zapRequest(
        extra: [
          ['e', 'goal-id'],
        ],
      );
      final event = await receipt(
        request,
        extra: [
          ['e', 'goal-id'],
        ],
        invoiceFor: 'modified description',
      );

      expect(verified(event, goalId: 'goal-id'), isNull);
    });

    test('rejects an invoice amount that differs from the request', () async {
      final request = await zapRequest(
        amount: '22000',
        extra: [
          ['e', 'goal-id'],
        ],
      );
      final event = await receipt(
        request,
        extra: [
          ['e', 'goal-id'],
        ],
      );

      expect(verified(event, goalId: 'goal-id'), isNull);
    });
  });

  test(
    'hasLightningAddress accepts valid lud16/lud06 and rejects empty/bad',
    () {
      final pubkey = author.getPublicKey();
      final words = convertBits(
        utf8.encode('https://example.com/lnurlp/alice'),
        8,
        5,
        true,
      );
      final validLud06 = Bech32Encoder().convert(Bech32('lnurl', words), 1024);

      expect(
        ZapGoals.hasLightningAddress(
          Metadata.empty(pubkey: pubkey).copyWith(lud16: 'alice@yakipro.com'),
        ),
        isTrue,
      );
      expect(
        ZapGoals.hasLightningAddress(
          Metadata.empty(pubkey: pubkey).copyWith(lud06: validLud06),
        ),
        isTrue,
      );
      expect(
        ZapGoals.hasLightningAddress(Metadata.empty(pubkey: pubkey)),
        isFalse,
      );
      expect(
        ZapGoals.hasLightningAddress(
          Metadata.empty(
            pubkey: pubkey,
          ).copyWith(lud16: 'not-an-address', lud06: 'lnurl1invalid'),
        ),
        isFalse,
      );
    },
  );

  group('canCreate', () {
    final pubkey = author.getPublicKey();
    final big = BigInt.from(freeZapGoalLimit + 1);

    void withStatus(YakiProSubscriptionStatus? status) {
      subscriptionCubit = _FakeSubscriptionCubit(status);
    }

    void withUser(YakiProUser? user) {
      yakiProAuthCubit = _FakeAuthCubit(user);
    }

    setUp(() {
      currentSigner = author;
      withStatus(null);
      withUser(null);
    });

    test('goals up to the free cap need no plan or signer', () {
      currentSigner = null;
      expect(ZapGoals.canCreate(BigInt.from(freeZapGoalLimit), pubkey), isTrue);
      expect(ZapGoals.canCreate(BigInt.one, 'someone-else'), isTrue);
    });

    test('goals above the cap need a subscription', () {
      expect(ZapGoals.canCreate(big, pubkey), isFalse);

      withStatus(const YakiProSubscriptionStatus(active: false));
      expect(ZapGoals.canCreate(big, pubkey), isFalse);
    });

    test('active basic and premium plans qualify', () {
      withStatus(const YakiProSubscriptionStatus(active: true, plan: 'basic'));
      expect(ZapGoals.canCreate(big, pubkey), isTrue);

      withStatus(
        const YakiProSubscriptionStatus(active: true, plan: 'premium'),
      );
      expect(ZapGoals.canCreate(big, pubkey), isTrue);

      withStatus(const YakiProSubscriptionStatus(active: true, plan: 'free'));
      expect(ZapGoals.canCreate(big, pubkey), isFalse);
    });

    test('a trial qualifies', () {
      withStatus(const YakiProSubscriptionStatus(inTrial: true));
      expect(ZapGoals.canCreate(big, pubkey), isTrue);
    });

    test('falls back to the signed-in account when status is unknown', () {
      withUser(
        YakiProUser(id: 'id', pubkey: pubkey, plan: 'premium', active: true),
      );
      expect(ZapGoals.canCreate(big, pubkey), isTrue);

      withUser(YakiProUser(id: 'id', pubkey: '', plan: 'basic', active: true));
      expect(ZapGoals.canCreate(big, pubkey), isTrue);

      withUser(YakiProUser(id: 'id', pubkey: pubkey, inTrial: true));
      expect(ZapGoals.canCreate(big, pubkey), isTrue);

      withUser(YakiProUser(id: 'id', pubkey: pubkey));
      expect(ZapGoals.canCreate(big, pubkey), isFalse);
    });

    test('ignores an account that belongs to another pubkey', () {
      withUser(
        YakiProUser(
          id: 'id',
          pubkey: sender.getPublicKey(),
          plan: 'premium',
          active: true,
        ),
      );
      expect(ZapGoals.canCreate(big, pubkey), isFalse);
    });

    test('is false when the signed-in pubkey is not the goal owner', () {
      withStatus(
        const YakiProSubscriptionStatus(active: true, plan: 'premium'),
      );
      expect(ZapGoals.canCreate(big, sender.getPublicKey()), isFalse);

      currentSigner = null;
      expect(ZapGoals.canCreate(big, pubkey), isFalse);
    });

    test('is false when the auth cubit is not initialised', () {
      yakiProAuthCubit = _ThrowingAuthCubit();
      expect(ZapGoals.canCreate(big, pubkey), isFalse);
    });
  });

  group('ZapGoalFields.read', () {
    ZapGoalDraft? read(String amount, String description, [DateTime? date]) {
      final amountController = TextEditingController(text: amount);
      final descriptionController = TextEditingController(text: description);
      addTearDown(amountController.dispose);
      addTearDown(descriptionController.dispose);
      return ZapGoalFields.read(amountController, descriptionController, date);
    }

    test('returns a draft for a positive amount and a description', () {
      final draft = read('2100', '  Studio fund ')!;

      expect(draft.sats, BigInt.from(2100));
      expect(draft.description, 'Studio fund');
      expect(draft.closedAt, isNull);
    });

    test('converts a future end date to unix seconds', () {
      final date = DateTime.now().add(const Duration(days: 3));
      final draft = read('10', 'Goal', date)!;

      expect(draft.closedAt, date.millisecondsSinceEpoch ~/ 1000);
    });

    test('rejects empty, zero, negative or non-numeric amounts', () {
      expect(read('', 'Goal'), isNull);
      expect(read('0', 'Goal'), isNull);
      expect(read('-5', 'Goal'), isNull);
      expect(read('abc', 'Goal'), isNull);
    });

    test('rejects a blank description or a past end date', () {
      expect(read('10', '   '), isNull);
      expect(
        read('10', 'Goal', DateTime.now().subtract(const Duration(days: 1))),
        isNull,
      );
    });
  });
}

class _FakeSubscriptionCubit extends Fake implements SubscriptionCubit {
  _FakeSubscriptionCubit(YakiProSubscriptionStatus? status)
    : state = SubscriptionState(subscriptionStatus: status);

  @override
  final SubscriptionState state;

  @override
  Stream<SubscriptionState> get stream => const Stream.empty();
}

class _FakeAuthCubit extends Fake implements YakiProAuthCubit {
  _FakeAuthCubit(YakiProUser? user) : state = YakiProAuthState(user: user);

  @override
  final YakiProAuthState state;
}

class _ThrowingAuthCubit extends Fake implements YakiProAuthCubit {
  @override
  YakiProAuthState get state => throw StateError('not initialised');
}

class _GoalRelay extends Fake implements NostrCore {
  _GoalRelay(this.events);

  List<Event> events;

  @override
  final NostrDB db = _EmptyGoalCache();

  @override
  List<String> activeRelays() => [];

  @override
  List<String> missingRelays(List<String> currentRelays) => [];

  @override
  Future<String> doQuery(
    List<Filter> filters,
    List<String> relays, {
    int timeOut = 5,
    bool includeExpired = true,
    EventsSource source = EventsSource.cacheFirst,
    void Function()? onFinished,
    void Function(Event, String)? eventCallBack,
    void Function(String, OKEvent, String, List<String>)? eoseCallBack,
    int? startingTimeout,
    Duration? connectTimeout,
  }) async {
    for (final event in events) {
      if (filters.any(
        (filter) => filter.kinds?.contains(event.kind) ?? false,
      )) {
        eventCallBack?.call(event, relays.first);
      }
    }
    return 'test-subscription';
  }
}

class _EmptyGoalCache extends Fake implements NostrDB {
  @override
  Future<Event?> loadEventById(String id, bool r) async => null;

  @override
  Future<UserRelayList?> loadUserRelayList(String pubkey) async => null;
}

Bip340EventSigner _signer(int n) {
  final privateKey = n.toRadixString(16).padLeft(64, '0');
  return Bip340EventSigner(privateKey, Keychain.getPublicKey(privateKey));
}

String _invoice(String description) {
  final hash = sha256.convert(utf8.encode(description));
  final words = convertBits(hash.bytes, 8, 5, true);
  return Bech32Encoder().convert(
    Bech32('lnbc210n', [
      ...List<int>.filled(7, 0),
      23,
      words.length >> 5,
      words.length & 31,
      ...words,
      ...List<int>.filled(104, 0),
    ]),
    1024,
  );
}
