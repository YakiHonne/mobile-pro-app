import 'dart:async';

import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/plans_cubit/plans_cubit.dart';
import 'package:yaki_pro/models/creator_plans.dart';
import 'package:yaki_pro/models/yakipro_plans_model.dart';
import 'package:yaki_pro/repositories/creator_plans_repository.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';

final _me = Keychain('1' * 64);
final _other = Keychain('2' * 64);

const _gold = YakiProPrice(name: 'Gold', amount: 5, interval: 'monthly');
const _sats = YakiProPrice(name: 'Sats', amount: 1000, interval: 'monthly');

const _group = ['group', 'abc', 'wss://premium.yakihonne.com'];
const _group2 = ['group', 'def', 'wss://pyramid.fiatjaf.com', 'extra'];
const _unknown = ['something-new', 'a', 'b'];
const _lightning = [
  ['method', 'lightning', 'Lightning', 'lightning'],
  ['price', 'lightning', 'p1', 'Sats', '1000', 'monthly'],
  ['currency', 'lightning', 'SATS'],
  ['discount', 'lightning', 'p1', '10', 'percentage'],
];
const _stable = [
  ['method', 'stable_coin', 'Stable Coin', 'crypto'],
  ['price', 'stable_coin', 'usdc_1', 'Web', '4', 'monthly'],
  ['currency', 'stable_coin', 'usdc'],
];
const _fiat = [
  ['method', 'fiat', 'Fiat', 'fiat'],
  ['price', 'fiat', 'price_1', 'Old', '3', 'monthly'],
];

class _Signer extends Bip340EventSigner {
  _Signer([Keychain? keys])
    : super((keys ?? _me).private, (keys ?? _me).public);

  Future<void> Function()? before;
  int signed = 0;

  @override
  Future<void> sign(Event event) async {
    await before?.call();
    signed++;
    await super.sign(event);
  }
}

enum Answer { all, onlyNew, empty, refused, lost, notSaved }

/// The payments API of one creator.
class _Server {
  final prices = <Map<String, dynamic>>[];
  bool isActive = false;
  bool isDown = false;
  Answer answer = Answer.onlyNew;
  bool refusesStatus = false;
  bool losesStatusAnswer = false;
  bool refusesRemoval = false;
  bool losesRemovalAnswer = false;
  Future<void>? provider;
  String fiatCurrency = 'usd';
  void Function()? onList;
  void Function()? onPost;
  void Function()? onStatus;
  void Function()? onRemove;
  final calls = <String>[];
  String? currency;

  void add(String id, String name, num amount) => prices.add({
    'id': id,
    'name': name,
    'amount': amount,
    'interval': 'monthly',
  });

  Future<List<dynamic>?> list() async {
    onList?.call();
    return isDown
        ? null
        : [
            {
              'provider': 'stripe-fiat',
              'active': isActive,
              'currency': fiatCurrency,
              'pricing': [...prices],
            },
          ];
  }

  Future<dynamic> post({
    required List<Map<String, dynamic>> pricings,
    required String currency,
    required String method,
  }) async {
    calls.add('post $method ${pricings.length}');
    this.currency = currency;
    onPost?.call();
    if (answer == Answer.refused) return null;
    if (answer == Answer.notSaved) throw TimeoutException('post');
    final created = [
      for (final p in pricings)
        {...p, 'id': 'new_${prices.length + pricings.indexOf(p)}'},
    ];
    prices.addAll(created);
    return switch (answer) {
      Answer.all => [...prices],
      Answer.onlyNew => created,
      Answer.empty => <dynamic>[],
      _ => throw TimeoutException('post'),
    };
  }

  Future<bool> status({required String method}) async {
    calls.add('status $method');
    onStatus?.call();
    if (refusesStatus) return false;
    isActive = !isActive;
    return !losesStatusAnswer;
  }

  Future<bool> remove({required String priceId, required String method}) async {
    calls.add('remove $method $priceId');
    onRemove?.call();
    if (refusesRemoval) return false;
    prices.removeWhere((p) => p['id'] == priceId);
    return !losesRemovalAnswer;
  }
}

class _Relays {
  final events = <Event>[];
  int answered = 5;
  bool refuses = false;
  int sent = 0;

  CreatorPlansRepository get repository => CreatorPlansRepository(
    fetch: (_) async => CreatorPlansFetchResult(
      events: [...events],
      asked: 5,
      answered: answered,
    ),
    publish: (event) async {
      sent++;
      if (refuses) return false;
      events.add(event);
      return true;
    },
  );

  List<List<String>> get tags => events.last.tags;
  List<List<String>> named(String name, [String? method]) => [
    for (final tag in tags)
      if (tag[0] == name && (method == null || tag[1] == method)) tag,
  ];
  List<String> ids(String method) => [
    for (final tag in named('price', method)) tag[2],
  ];
}

Future<Event> _event(
  List<List<String>> tags, {
  int createdAt = 100,
  Keychain? by,
  String gateway = 'gateway',
  String content = '',
}) async {
  final event = Event.withoutSignature(
    kind: EventKind.CREATOR_PLANS,
    pubkey: (by ?? _me).public,
    content: content,
    createdAt: createdAt,
    tags: [
      ['d', gateway],
      ['u', 'https://old/'],
      ['gateway', gateway],
      ...tags,
    ],
  );
  await _Signer(by).sign(event);
  return event;
}

void main() {
  late _Server server;
  late _Relays relays;
  late _Signer signer;

  setUpAll(() {
    dotenv.testLoad(
      fileInput:
          'YAKIPRO_GATEWAY_PUBKEY=gateway\nYAKIPRO_GATEWAY_URL=https://gw/',
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    server = _Server();
    relays = _Relays();
    currentSigner = signer = _Signer();
  });
  tearDown(() => currentSigner = null);

  PlansCubit build({Duration signTimeout = const Duration(seconds: 5)}) {
    final cubit = PlansCubit(
      postProducts: server.post,
      changeProductStatus: server.status,
      removeProductRequest: server.remove,
      getSubPlans: server.list,
      getProvider: () async {
        await server.provider;
        return null;
      },
      repository: relays.repository,
      retryDelay: Duration.zero,
      signTimeout: signTimeout,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  Future<PlansCubit> open({Duration? signTimeout}) async {
    final cubit = build(signTimeout: signTimeout ?? const Duration(seconds: 5));
    await cubit.load();
    return cubit;
  }

  String? pending() => localDatabaseRepository.getPendingPlans(_me.public);

  group('save', () {
    test('a first price is saved, switched on and published', () async {
      final cubit = await open();
      expect(cubit.state.needsPublish, isFalse);
      cubit.edit(
        const PlansEdits(fiat: [_gold], ln: [_sats], enableFiat: true),
      );

      expect(await cubit.save(), PlansSaveResult.done);
      expect(server.calls, ['post fiat 1', 'status fiat']);
      expect(server.currency, 'USD');
      expect(relays.ids('fiat'), ['new_0']);
      expect(relays.named('currency', 'fiat').single[2], 'usd');
      expect(relays.ids('lightning'), ['p1']);
      expect(relays.named('u').single[1], 'https://gw/${_me.public}');
      expect(cubit.state.edits, const PlansEdits());
      expect(cubit.state.hasChangesToSave, isFalse);
      expect(cubit.state.plans.fiat.single.id, 'new_0');
      expect(cubit.state.isFiatEnabled, isTrue);
      expect(pending(), isNull);
    });

    for (final answer in [Answer.all, Answer.onlyNew, Answer.empty]) {
      test('older prices stay when the API answers with $answer', () async {
        server
          ..add('price_1', 'Old', 3)
          ..isActive = true
          ..answer = answer;
        relays.events.add(await _event(_fiat));
        final cubit = await open();
        cubit.edit(const PlansEdits(fiat: [_gold]));

        expect(await cubit.save(), PlansSaveResult.done);
        expect(relays.ids('fiat'), ['price_1', 'new_1']);
      });
    }

    test('keeps communities and unknown tags', () async {
      relays.events.add(await _event([_group, _unknown, _group2]));
      final cubit = await open();
      cubit.edit(const PlansEdits(ln: [_sats]));

      expect(await cubit.save(), PlansSaveResult.done);
      expect(relays.tags, containsAllInOrder([_group, _unknown, _group2]));
      expect(relays.named('d'), hasLength(1));
      expect(relays.named('gateway'), hasLength(1));
    });

    test('keeps what was changed elsewhere since the screen opened', () async {
      final cubit = await open();
      relays.events.add(
        await _event([
          _group,
          ..._lightning,
          ..._stable,
          ..._fiat,
        ], createdAt: 200),
      );
      server
        ..add('price_1', 'Old', 3)
        ..isActive = true;
      cubit.edit(const PlansEdits(ln: [_sats]));

      expect(await cubit.save(), PlansSaveResult.done);
      expect(relays.ids('lightning'), ['p1', 'p2']);
      expect(relays.named('discount', 'lightning'), [_lightning[3]]);
      expect(relays.named('method', 'lightning'), hasLength(1));
      expect(relays.tags, containsAllInOrder(_stable));
      expect(relays.ids('fiat'), ['price_1']);
      expect(relays.tags, anyElement(equals(_group)));
    });

    test('a price deleted elsewhere does not come back', () async {
      relays.events.add(await _event(_lightning));
      final cubit = await open();
      expect(cubit.state.ln, hasLength(1));
      relays.events.add(await _event([_group], createdAt: 200));
      server
        ..add('price_1', 'Old', 3)
        ..isActive = true;
      cubit.edit(const PlansEdits(enableFiat: false));

      expect(await cubit.save(), PlansSaveResult.done);
      expect(relays.ids('lightning'), isEmpty);
      expect(server.isActive, isFalse);
    });

    test('a switch already flipped elsewhere is not flipped back', () async {
      final cubit = await open();
      server
        ..add('price_1', 'Old', 3)
        ..isActive = true;
      cubit.edit(const PlansEdits(enableFiat: true));

      expect(await cubit.save(), PlansSaveResult.done);
      expect(server.calls, isEmpty);
      expect(relays.ids('fiat'), ['price_1']);
    });

    test('turning Lightning off removes only Lightning', () async {
      relays.events.add(await _event([..._lightning, ..._stable, _group]));
      final cubit = await open();
      cubit.edit(const PlansEdits(enableLn: false));

      expect(await cubit.save(), PlansSaveResult.done);
      expect(relays.tags.where((t) => t.contains('lightning')), isEmpty);
      expect(relays.tags, containsAllInOrder([..._stable, _group]));
    });

    test('the new event is newer than the one it replaces', () async {
      const future = 9999999999;
      relays.events.add(
        await _event([_group], createdAt: future, content: 'note'),
      );
      final cubit = await open();
      cubit.edit(const PlansEdits(ln: [_sats]));

      expect(await cubit.save(), PlansSaveResult.done);
      expect(relays.events.last.createdAt, future + 1);
      expect(relays.events.last.content, 'note');
    });

    test('changes nothing when too few relays answer', () async {
      final cubit = await open();
      relays.answered = 2;
      const edits = PlansEdits(fiat: [_gold], enableFiat: true);
      cubit.edit(edits);

      expect(await cubit.save(), PlansSaveResult.notLoaded);
      expect(server.calls, isEmpty);
      expect(relays.sent, 0);
      expect(cubit.state.edits, edits);
      expect(cubit.state.status, PlansStatus.loaded);
    });

    test('changes nothing when relays have older plans than seen', () async {
      relays.events.add(await _event(_lightning, createdAt: 200));
      final cubit = await open();
      relays.events
        ..clear()
        ..add(await _event([]));
      cubit.edit(const PlansEdits(ln: [_sats]));

      expect(await cubit.save(), PlansSaveResult.notLoaded);
      expect(relays.sent, 0);
    });

    test('fiat stays as it is when the payments API is down', () async {
      server
        ..add('price_1', 'Old', 3)
        ..isActive = true;
      relays.events.add(await _event(_fiat));
      final cubit = await open();
      server.isDown = true;
      cubit.edit(const PlansEdits(ln: [_sats]));
      expect(await cubit.save(), PlansSaveResult.done);
      expect(relays.ids('fiat'), ['price_1']);
      expect(relays.ids('lightning'), ['p1']);

      cubit.edit(const PlansEdits(fiat: [_gold]));
      expect(await cubit.save(), PlansSaveResult.notLoaded);

      cubit.edit(const PlansEdits(enableFiat: false));
      expect(await cubit.save(), PlansSaveResult.notLoaded);
      expect(server.calls, isEmpty);
      expect(relays.sent, 1);
    });

    test('Lightning alone does not need the payments API', () async {
      server.isDown = true;
      final cubit = await open();
      expect(cubit.state.isFiatKnown, isFalse);
      cubit.edit(const PlansEdits(ln: [_sats]));

      expect(await cubit.save(), PlansSaveResult.done);
      expect(relays.ids('lightning'), ['p1']);
    });

    test('a refused price is not published and can be saved again', () async {
      server.answer = Answer.refused;
      final cubit = await open();
      const edits = PlansEdits(fiat: [_gold], ln: [_sats], enableFiat: true);
      cubit.edit(edits);

      expect(await cubit.save(), PlansSaveResult.failed);
      expect(relays.sent, 0);
      expect(cubit.state.edits, edits);
      expect(server.calls, ['post fiat 1']);

      server.answer = Answer.onlyNew;
      expect(await cubit.save(), PlansSaveResult.done);
      expect(server.prices, hasLength(1));
      expect(relays.ids('fiat'), ['new_0']);
    });

    test('a price saved without an answer is not made twice', () async {
      server
        ..answer = Answer.lost
        ..isActive = true;
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold]));

      expect(await cubit.save(), PlansSaveResult.done);
      expect(server.prices, hasLength(1));
      expect(relays.ids('fiat'), ['new_0']);
    });

    test('not even when the API went down right after it', () async {
      server
        ..answer = Answer.lost
        ..isActive = true
        ..onPost = () => server.isDown = true;
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold]));
      expect(await cubit.save(), PlansSaveResult.failed);
      expect(cubit.state.edits.fiat, [_gold]);

      server.isDown = false;
      expect(await cubit.save(), PlansSaveResult.done);
      expect(server.prices, hasLength(1));
      expect(relays.ids('fiat'), ['new_0']);
    });

    test('nor shown twice after loading again', () async {
      server
        ..answer = Answer.lost
        ..onPost = () => server.isDown = true;
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold]));
      await cubit.save();

      server.isDown = false;
      await cubit.load();
      expect(cubit.state.fiat, hasLength(1));
      expect(cubit.state.edits.fiat, isEmpty);
    });

    test('a refused switch keeps the saved price, once', () async {
      server.refusesStatus = true;
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold], enableFiat: true));

      expect(await cubit.save(), PlansSaveResult.failed);
      expect(relays.sent, 0);
      expect(cubit.state.edits, const PlansEdits(enableFiat: true));
      expect(cubit.state.fiat.single.id, 'new_0');

      server.refusesStatus = false;
      expect(await cubit.save(), PlansSaveResult.done);
      expect(server.prices, hasLength(1));
      expect(relays.ids('fiat'), ['new_0']);
    });

    test(
      'a switch that worked without an answer is not flipped back',
      () async {
        server
          ..add('price_1', 'Old', 3)
          ..losesStatusAnswer = true;
        final cubit = await open();
        cubit.edit(const PlansEdits(enableFiat: true));

        expect(await cubit.save(), PlansSaveResult.done);
        expect(server.calls, ['status fiat']);
        expect(server.isActive, isTrue);
        expect(relays.ids('fiat'), ['price_1']);
      },
    );

    test('a refused signature can be finished without a new price', () async {
      server.isActive = true;
      signer.before = () async => throw StateError('refused');
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold], ln: [_sats]));

      expect(await cubit.save(), PlansSaveResult.notPublished);
      expect(relays.sent, 0);
      expect(pending(), isNull);
      expect(cubit.state.needsPublish, isTrue);
      expect(cubit.state.hasChangesToSave, isTrue);
      expect(cubit.state.edits, const PlansEdits(ln: [_sats]));

      signer.before = null;
      expect(await cubit.save(), PlansSaveResult.done);
      expect(server.calls, ['post fiat 1']);
      expect(relays.ids('fiat'), ['new_0']);
      expect(relays.ids('lightning'), ['p1']);
      expect(cubit.state.needsPublish, isFalse);
    });

    test(
      'a refused signature with nothing saved leaves only the edit',
      () async {
        signer.before = () async => throw StateError('refused');
        final cubit = await open();
        cubit.edit(const PlansEdits(ln: [_sats]));

        expect(await cubit.save(), PlansSaveResult.notPublished);
        expect(cubit.state.needsPublish, isFalse);
        expect(cubit.state.edits.ln, [_sats]);
      },
    );

    test('a signer that never answers does not lock the screen', () async {
      signer.before = () => Completer<void>().future;
      final cubit = await open(signTimeout: const Duration(milliseconds: 20));
      cubit.edit(const PlansEdits(ln: [_sats]));

      expect(await cubit.save(), PlansSaveResult.notPublished);
      expect(cubit.state.status, PlansStatus.loaded);
    });

    test('what no relay took is sent later with the same signature', () async {
      server.isActive = true;
      relays.refuses = true;
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold], ln: [_sats]));

      expect(await cubit.save(), PlansSaveResult.notPublished);
      expect(relays.sent, 3);
      expect(pending(), isNotNull);
      expect(cubit.state.edits, const PlansEdits());
      expect(cubit.state.needsPublish, isTrue);

      final reopened = await open();
      expect(reopened.state.needsPublish, isTrue);
      expect(reopened.state.fiat.single.id, 'new_0');
      expect(reopened.state.ln.single.id, 'p1');

      relays.refuses = false;
      final signed = signer.signed;
      expect(await reopened.save(), PlansSaveResult.done);
      expect(signer.signed, signed);
      expect(server.calls, ['post fiat 1']);
      expect(relays.ids('fiat'), ['new_0']);
      expect(pending(), isNull);
      expect(reopened.state.needsPublish, isFalse);
    });

    test(
      'goes on when the screen is closed after the price is saved',
      () async {
        server.isActive = true;
        final cubit = await open();
        server.onPost = cubit.close;
        cubit.edit(const PlansEdits(fiat: [_gold]));

        expect(await cubit.save(), PlansSaveResult.done);
        expect(relays.ids('fiat'), ['new_0']);
      },
    );

    test('two saves at once make one price', () async {
      server.isActive = true;
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold]));
      final results = await Future.wait([cubit.save(), cubit.save()]);

      expect(results, [PlansSaveResult.done, PlansSaveResult.failed]);
      expect(server.prices, hasLength(1));
    });

    test(
      'a load that ends after a save does not bring old plans back',
      () async {
        final cubit = await open();
        server.isActive = true;
        final slow = Completer<void>();
        server.provider = slow.future;
        final loading = cubit.load();
        await pumpEventQueue();
        cubit.edit(const PlansEdits(fiat: [_gold]));
        expect(await cubit.save(), PlansSaveResult.done);
        slow.complete();
        await loading;
        expect(cubit.state.status, PlansStatus.loaded);
        expect(cubit.state.plans.fiat, hasLength(1));
      },
    );

    test(
      'closing the screen during a second try makes no second price',
      () async {
        server
          ..answer = Answer.lost
          ..isActive = true
          ..onPost = () => server.isDown = true;
        final cubit = await open();
        cubit.edit(const PlansEdits(fiat: [_gold]));
        expect(await cubit.save(), PlansSaveResult.failed);

        server
          ..isDown = false
          ..onList = cubit.close;
        expect(await cubit.save(), PlansSaveResult.done);
        expect(server.calls, ['post fiat 1']);
        expect(relays.ids('fiat'), ['new_0']);
      },
    );

    test('a lost answer is understood after the screen is closed', () async {
      server
        ..answer = Answer.lost
        ..isActive = true;
      final cubit = await open();
      server.onPost = cubit.close;
      cubit.edit(const PlansEdits(fiat: [_gold]));
      expect(await cubit.save(), PlansSaveResult.done);
      expect(relays.ids('fiat'), ['new_0']);
    });

    test('a timeout where nothing was saved can be tried again', () async {
      server
        ..answer = Answer.notSaved
        ..isActive = true;
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold]));
      expect(await cubit.save(), PlansSaveResult.failed);
      expect(cubit.state.edits.fiat, [_gold]);
      expect(relays.sent, 0);

      server.answer = Answer.onlyNew;
      expect(await cubit.save(), PlansSaveResult.done);
      expect(server.prices, hasLength(1));
    });

    test('an amount typed in another currency is not saved', () async {
      final cubit = await open();
      server.fiatCurrency = 'jpy';
      cubit.edit(
        const PlansEdits(
          fiat: [
            YakiProPrice(
              name: 'Gold',
              amount: 5,
              interval: 'monthly',
              currency: 'USD',
            ),
          ],
        ),
      );
      expect(await cubit.save(), PlansSaveResult.failed);
      expect(server.calls, isEmpty);
      expect(cubit.state.edits.fiat, isEmpty);
      expect(cubit.state.plans.fiatCurrency, 'jpy');
    });

    test('the switch is not flipped while its state is unclear', () async {
      server.onPost = () => server
        ..isDown = true
        ..isActive = true;
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold], enableFiat: true));
      expect(await cubit.save(), PlansSaveResult.failed);
      expect(cubit.state.edits, const PlansEdits(enableFiat: true));

      server.isDown = false;
      expect(await cubit.save(), PlansSaveResult.done);
      expect(server.calls, ['post fiat 1']);
      expect(server.isActive, isTrue);
      expect(relays.ids('fiat'), ['new_0']);
    });

    test(
      'a new price is dropped when its method is switched off again',
      () async {
        final cubit = await open();
        cubit
          ..switchLightning(true)
          ..edit(cubit.state.edits.withLn([_sats]))
          ..switchLightning(false)
          ..switchFiat(true)
          ..edit(cubit.state.edits.withFiat([_gold]))
          ..switchFiat(false);
        expect(cubit.state.edits, const PlansEdits());
        expect(cubit.state.hasChangesToSave, isFalse);

        cubit
          ..switchLightning(true)
          ..edit(cubit.state.edits.withLn([_sats]));
        expect(await cubit.save(), PlansSaveResult.done);
        cubit
          ..edit(cubit.state.edits.withLn([_sats]))
          ..switchLightning(false);
        expect(cubit.state.edits, const PlansEdits(enableLn: false));
      },
    );

    test('a slow save keeps what was published in the meantime', () async {
      server.isActive = true;
      final cubit = await open();
      final newer = await _event([_group, ..._lightning], createdAt: 200);
      server.onPost = () => relays.events.add(newer);
      cubit.edit(const PlansEdits(fiat: [_gold]));

      expect(await cubit.save(), PlansSaveResult.done);
      expect(relays.ids('fiat'), ['new_0']);
      expect(relays.ids('lightning'), ['p1']);
      expect(relays.tags, anyElement(equals(_group)));
    });

    test('a saved price waits when relays stop answering', () async {
      server.isActive = true;
      final cubit = await open();
      server.onPost = () => relays.answered = 0;
      cubit.edit(const PlansEdits(fiat: [_gold]));
      expect(await cubit.save(), PlansSaveResult.notPublished);
      expect(cubit.state.needsPublish, isTrue);
      expect(relays.sent, 0);

      relays.answered = 5;
      expect(await cubit.save(), PlansSaveResult.done);
      expect(server.calls, ['post fiat 1']);
      expect(relays.ids('fiat'), ['new_0']);
    });

    test('nobody signed in', () async {
      final cubit = await open();
      currentSigner = null;
      cubit.edit(const PlansEdits(fiat: [_gold]));
      expect(await cubit.save(), PlansSaveResult.failed);
      expect(server.calls, isEmpty);
    });
  });

  group('an account switch', () {
    void switchAccount() => currentSigner = _Signer(_other);

    test('while the price is saved stops every further call', () async {
      server.onPost = switchAccount;
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold], enableFiat: true));

      expect(await cubit.save(), PlansSaveResult.failed);
      expect(server.calls, ['post fiat 1']);
      expect(relays.sent, 0);
    });

    test('while the switch is flipped publishes nothing', () async {
      server.onStatus = switchAccount;
      final cubit = await open();
      cubit.edit(const PlansEdits(enableFiat: true));

      expect(await cubit.save(), PlansSaveResult.failed);
      expect(relays.sent, 0);
    });

    test('while the plans are read makes no call', () async {
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold]));
      final saving = cubit.save();
      switchAccount();
      expect(await saving, PlansSaveResult.failed);
      expect(server.calls, isEmpty);
    });

    test('while a price is removed publishes nothing', () async {
      server
        ..add('price_1', 'Old', 3)
        ..isActive = true
        ..onRemove = switchAccount;
      relays.events.add(await _event(_fiat));
      final cubit = await open();

      expect(
        await cubit.removeProduct(priceId: 'price_1', method: 'fiat'),
        PlansSaveResult.failed,
      );
      expect(relays.sent, 0);
    });

    test('while signing publishes nothing for either account', () async {
      server.isActive = true;
      signer.before = () async => switchAccount();
      final cubit = await open();
      cubit.edit(const PlansEdits(fiat: [_gold]));

      expect(await cubit.save(), PlansSaveResult.notPublished);
      expect(relays.sent, 0);
      expect(pending(), isNull);
      expect(localDatabaseRepository.getPendingPlans(_other.public), isNull);

      currentSigner = _Signer();
      final back = await open();
      expect(back.state.needsPublish, isTrue);
      expect(await back.save(), PlansSaveResult.done);
      expect(relays.ids('fiat'), ['new_0']);
      expect(server.prices, hasLength(1));
    });
  });

  group('removeProduct', () {
    setUp(() async {
      server
        ..add('price_1', 'Old', 3)
        ..isActive = true;
      relays.events.add(
        await _event([_group, _unknown, ..._fiat, ..._lightning]),
      );
    });

    test('removes one price and keeps everything else', () async {
      final cubit = await open();
      cubit.edit(const PlansEdits(ln: [_sats]));

      expect(
        await cubit.removeProduct(priceId: 'price_1', method: 'fiat'),
        PlansSaveResult.done,
      );
      expect(server.prices, isEmpty);
      expect(relays.tags.where((t) => t.contains('fiat')), isEmpty);
      expect(relays.ids('lightning'), ['p1']);
      expect(relays.tags, containsAllInOrder([_group, _unknown]));
      expect(
        cubit.state.edits,
        const PlansEdits(ln: [_sats]),
        reason: 'what is not saved yet is neither published nor lost',
      );
    });

    test('a Lightning price needs no API call', () async {
      final cubit = await open();
      expect(
        await cubit.removeProduct(priceId: 'p1', method: 'lightning'),
        PlansSaveResult.done,
      );
      expect(server.calls, isEmpty);
      expect(relays.tags.where((t) => t.contains('lightning')), isEmpty);
      expect(relays.ids('fiat'), ['price_1']);
      expect(cubit.state.isLnEnabled, isFalse);
    });

    test('a refusal keeps the price everywhere', () async {
      server.refusesRemoval = true;
      final cubit = await open();
      expect(
        await cubit.removeProduct(priceId: 'price_1', method: 'fiat'),
        PlansSaveResult.failed,
      );
      expect(relays.sent, 0);
      expect(cubit.state.fiat.single.id, 'price_1');
    });

    test('a removal without an answer is still published', () async {
      server.losesRemovalAnswer = true;
      final cubit = await open();
      expect(
        await cubit.removeProduct(priceId: 'price_1', method: 'fiat'),
        PlansSaveResult.done,
      );
      expect(relays.ids('fiat'), isEmpty);
    });

    test(
      'a removed price that is still shown can be taken out later',
      () async {
        signer.before = () async => throw StateError('refused');
        final cubit = await open();
        expect(
          await cubit.removeProduct(priceId: 'price_1', method: 'fiat'),
          PlansSaveResult.notPublished,
        );
        expect(cubit.state.needsPublish, isTrue);

        signer.before = null;
        final reopened = await open();
        expect(reopened.state.needsPublish, isTrue);
        expect(await reopened.save(), PlansSaveResult.done);
        expect(relays.ids('fiat'), isEmpty);
        expect(server.calls, ['remove fiat price_1']);
      },
    );

    test('does not remove the product when loading fails', () async {
      final cubit = await open();
      relays.answered = 0;
      expect(
        await cubit.removeProduct(priceId: 'price_1', method: 'fiat'),
        PlansSaveResult.notLoaded,
      );
      expect(server.calls, isEmpty);
    });
  });

  group('load', () {
    test('reads Lightning prices and discounts', () async {
      relays.events.add(await _event(_lightning));
      final cubit = await open();
      expect(cubit.state.plans.ln.single.id, 'p1');
      expect(cubit.state.plans.ln.single.discount, 10);
      expect(cubit.state.isLightningKnown, isTrue);
      expect(cubit.state.needsPublish, isFalse);
    });

    test('says what it could not load', () async {
      relays
        ..events.add(await _event(_lightning))
        ..answered = 0;
      server.isDown = true;
      final cubit = await open();
      expect(cubit.state.isLightningKnown, isFalse);
      expect(cubit.state.isFiatKnown, isFalse);
      expect(cubit.state.needsPublish, isFalse);

      relays.answered = 5;
      server.isDown = false;
      await cubit.load();
      expect(cubit.state.isLightningKnown, isTrue);
      expect(cubit.state.isFiatKnown, isTrue);
      expect(cubit.state.ln, hasLength(1));
    });

    test('keeps what was just saved while relays are behind', () async {
      final cubit = await open();
      cubit.edit(const PlansEdits(ln: [_sats]));
      await cubit.save();
      relays.events.clear();
      await cubit.load();
      expect(cubit.state.ln, hasLength(1));
    });

    test('switched-off prices do not count as missing', () async {
      server.add('price_1', 'Old', 3);
      final cubit = await open();
      expect(cubit.state.needsPublish, isFalse);
    });
  });

  test('newestOf picks the newest event of this creator and gateway', () async {
    final newest = await _event([_group], createdAt: 300);
    expect(
      CreatorPlans.newestOf(
        [
          await _event([], createdAt: 200),
          newest,
          await _event([], createdAt: 900, by: _other),
          await _event([], createdAt: 900, gateway: 'another-gateway'),
        ],
        creator: _me.public,
        gateway: 'gateway',
      )?.event.id,
      newest.id,
    );
  });
}
