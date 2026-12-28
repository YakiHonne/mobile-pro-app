import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/plans_cubit/plans_cubit.dart';
import 'package:yaki_pro/models/creator_plans.dart';
import 'package:yaki_pro/models/yakipro_plans_model.dart';
import 'package:yaki_pro/repositories/creator_plans_repository.dart';

const _price = YakiProPrice(name: 'Monthly', amount: 5, interval: 'month');
const _lnPrice = YakiProPrice(
  id: 'p1',
  name: 'Sats',
  amount: 1000,
  interval: 'monthly',
  currency: 'SATS',
  discount: 10,
);

const _group = ['group', 'abc', 'wss://premium.yakihonne.com'];
const _group2 = ['group', 'def', 'wss://pyramid.fiatjaf.com', 'extra'];
const _unknown = ['something-new', 'a', 'b'];
const _lightningTags = [
  ['method', 'lightning', 'Lightning', 'lightning'],
  ['price', 'lightning', 'p1', 'Sats', '1000', 'monthly'],
  ['currency', 'lightning', 'SATS'],
  ['discount', 'lightning', 'p1', '10', 'percentage'],
];
const _fiatTags = [
  ['method', 'fiat', 'Fiat', 'fiat'],
  ['price', 'fiat', 'old', 'Old', '3', 'monthly'],
];

const _apiFiat = {
  'provider': 'stripe-fiat',
  'active': false,
  'currency': 'usd',
  'pricing': <dynamic>[],
};

class _Signer implements EventSigner {
  _Signer([this.key = 'creator']);
  final String key;
  @override
  String getPublicKey() => key;
  @override
  bool canSign() => true;
  @override
  Future<void> sign(Event event) async => event.sig = 'signed';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Event _event(
  List<List<String>> tags, {
  int createdAt = 100,
  String pubkey = 'creator',
  String gateway = 'gateway',
  String content = '',
}) => Event.withoutSignature(
  kind: EventKind.CREATOR_PLANS,
  pubkey: pubkey,
  content: content,
  createdAt: createdAt,
  tags: [
    ['d', gateway],
    ['u', 'https://old/'],
    ['gateway', gateway],
    ...tags,
  ],
);

CreatorPlansRepository _relays(
  List<Event> Function() events, {
  int answered = 5,
  Future<bool> Function(Event)? publish,
}) => CreatorPlansRepository(
  fetch: (_) async =>
      CreatorPlansFetchResult(events: events(), asked: 5, answered: answered),
  publish: publish ?? (_) async => fail('must not be published'),
);

void main() {
  setUpAll(() {
    dotenv.testLoad(
      fileInput:
          'YAKIPRO_GATEWAY_PUBKEY=gateway\nYAKIPRO_GATEWAY_URL=https://gw/',
    );
  });

  setUp(() => currentSigner = _Signer());
  tearDown(() => currentSigner = null);

  PlansCubit build({
    dynamic Function(String method)? post,
    Future<bool> Function(String method)? status,
    Future<bool> Function()? remove,
    Future<bool> Function()? publish,
    void Function(List<List<String>> tags)? onTags,
    CreatorPlansRepository? repository,
    Future<List<dynamic>?> Function()? subPlans,
    bool useOverride = true,
  }) {
    final cubit = PlansCubit(
      postProducts:
          ({required pricings, required currency, required method}) async =>
              post == null ? pricings : post(method),
      changeProductStatus: ({required method}) async =>
          status == null ? true : await status(method),
      removeProductRequest: ({required priceId, required method}) async =>
          remove == null ? true : await remove(),
      publishPlans: useOverride
          ? (tags) async {
              onTags?.call(tags);
              return publish == null ? true : await publish();
            }
          : null,
      getSubPlans: subPlans ?? () async => [_apiFiat],
      getProvider: () async => null,
      repository: repository ?? _relays(() => []),
    );
    addTearDown(cubit.close);
    cubit.emit(
      cubit.state.copyWith(plans: const YakiProPlans(fiatCurrency: 'usd')),
    );
    return cubit;
  }

  Future<bool> save(
    PlansCubit cubit, {
    bool enableFiat = false,
    List<YakiProPrice> ln = const [],
  }) => cubit.save(
    fiat: [_price],
    crypto: [_price],
    ln: ln,
    enableFiat: enableFiat,
    enableCrypto: false,
    enableLn: ln.isNotEmpty,
  );

  Future<bool> remove(PlansCubit cubit, {String method = 'fiat'}) =>
      cubit.removeProduct(
        priceId: 'price_1',
        method: method,
        currentFiat: const [_price],
        currentCrypto: const [],
        currentLn: const [],
        enableFiat: true,
        enableCrypto: false,
        enableLn: false,
      );

  group('save', () {
    test('fails cleanly when the backend returns no products', () async {
      var published = false;
      final cubit = build(
        post: (method) => method == 'crypto' ? null : [_price.toJson()],
        publish: () async => published = true,
      );

      expect(await save(cubit), isFalse);
      expect(published, isFalse, reason: 'unsaved tiers must not be published');
      expect(cubit.state.status, PlansStatus.loaded);
      expect(cubit.state.errorMessage, 'Failed to save pricing plans');
    });

    test('fails when a plan status change is rejected', () async {
      var published = false;
      final cubit = build(
        status: (_) async => false,
        publish: () async => published = true,
      );

      expect(await save(cubit, enableFiat: true), isFalse);
      expect(published, isFalse);
      expect(cubit.state.errorMessage, 'Failed to update fiat plan status');
    });

    test('keeps communities and unknown tags, replaces only pricing', () async {
      List<List<String>>? tags;
      final cubit = build(
        repository: _relays(
          () => [
            _event([_group, ..._fiatTags, _unknown, _group2]),
          ],
        ),
        onTags: (t) => tags = t,
      );

      expect(await save(cubit, enableFiat: true), isTrue);
      expect(tags, containsAllInOrder([_group, _unknown, _group2]));
      expect(tags!.where((t) => t[0] == 'd'), hasLength(1));
      expect(tags!.where((t) => t[0] == 'price'), [
        ['price', 'fiat', '', 'Monthly', '5.0', 'month'],
      ]);
    });

    test('keeps a community added elsewhere after the screen loaded', () async {
      final events = [_event([])];
      List<List<String>>? tags;
      final cubit = build(
        repository: _relays(() => events),
        onTags: (t) => tags = t,
      );
      await cubit.load();
      events.add(_event([_group], createdAt: 200));

      expect(await save(cubit), isTrue);
      expect(tags, anyElement(equals(_group)));
    });

    test('changes nothing when too few relays answer', () async {
      var touched = false;
      final cubit = build(
        repository: _relays(() => [], answered: 2),
        post: (_) {
          touched = true;
          return [];
        },
        status: (_) async => touched = true,
        publish: () async => touched = true,
      );

      expect(await save(cubit, enableFiat: true), isFalse);
      expect(touched, isFalse, reason: 'the payments API must not be called');
      expect(cubit.state.isBlockedByLoad, isTrue);
      expect(cubit.state.status, PlansStatus.loaded);
    });

    test('changes nothing when loading throws', () async {
      final cubit = build(
        repository: CreatorPlansRepository(
          fetch: (_) async => throw StateError('offline'),
        ),
        onTags: (_) => fail('must not be published'),
      );

      expect(await save(cubit), isFalse);
      expect(cubit.state.isBlockedByLoad, isTrue);
    });

    test('a first-time creator can save', () async {
      List<List<String>>? tags;
      final cubit = build(onTags: (t) => tags = t);
      await cubit.load();

      expect(await save(cubit, ln: [_lnPrice]), isTrue);
      expect(tags, containsAll([_lightningTags[2]]));
      expect(cubit.state.isBlockedByLoad, isFalse);
    });

    test('stops when the account changes midway', () async {
      final cubit = build(
        post: (_) {
          currentSigner = _Signer('someone-else');
          return [];
        },
        onTags: (_) => fail('must not be published'),
      );

      expect(await save(cubit), isFalse);
      expect(cubit.state.status, PlansStatus.loaded);
    });

    test('the signed event is newer than the one it replaces', () async {
      const future = 9999999999;
      Event? sent;
      final cubit = build(
        useOverride: false,
        repository: _relays(
          () => [
            _event([_group], createdAt: future, content: 'note'),
          ],
          publish: (e) async {
            sent = e;
            return true;
          },
        ),
      );

      expect(await save(cubit, ln: [_lnPrice]), isTrue);
      expect(sent!.createdAt, future + 1);
      expect(sent!.content, 'note');
      expect(sent!.tags, anyElement(equals(_group)));
      expect(cubit.state.plans.ln, [_lnPrice]);
    });
  });

  group('removeProduct', () {
    test('reports failure when the backend delete fails', () async {
      var published = false;
      final cubit = build(
        remove: () async => false,
        publish: () async => published = true,
      );

      expect(await remove(cubit), isFalse);
      expect(
        published,
        isFalse,
        reason: 'the relay event must not drop a tier the backend still has',
      );
      expect(cubit.state.status, PlansStatus.loaded);
      expect(cubit.state.errorMessage, 'Failed to remove plan');
    });

    test('reports failure when the relay publish fails', () async {
      final cubit = build(publish: () async => false);

      expect(await remove(cubit, method: 'lightning'), isFalse);
      expect(cubit.state.errorMessage, 'Failed to publish plans');
    });

    test('keeps communities and unknown tags', () async {
      List<List<String>>? tags;
      final cubit = build(
        repository: _relays(
          () => [
            _event([_group, _unknown, ..._lightningTags]),
          ],
        ),
        onTags: (t) => tags = t,
      );

      expect(await remove(cubit), isTrue);
      expect(tags, containsAllInOrder([_group, _unknown]));
    });

    test('does not delete the product when loading fails', () async {
      final cubit = build(
        repository: _relays(() => [], answered: 0),
        remove: () async => fail('must not be deleted'),
        onTags: (_) => fail('must not be published'),
      );

      expect(await remove(cubit), isFalse);
      expect(cubit.state.isBlockedByLoad, isTrue);
    });
  });

  group('load', () {
    test('reads Lightning prices and discounts', () async {
      final cubit = build(repository: _relays(() => [_event(_lightningTags)]));
      await cubit.load();

      expect(cubit.state.plans.ln, [_lnPrice]);
      expect(cubit.state.isLightningKnown, isTrue);
    });

    test('prices that did not load are unknown, and block saving', () async {
      var answered = 0;
      final cubit = build(
        repository: CreatorPlansRepository(
          fetch: (_) async => CreatorPlansFetchResult(
            events: [_event(_lightningTags)],
            asked: 5,
            answered: answered,
          ),
        ),
        onTags: (_) => fail('must not be published'),
      );
      await cubit.load();
      expect(cubit.state.isLightningKnown, isFalse);

      answered = 5;
      expect(await save(cubit), isFalse);
      expect(cubit.state.isBlockedByLoad, isTrue);

      await cubit.load();
      expect(cubit.state.isLightningKnown, isTrue);
      expect(cubit.state.plans.ln, [_lnPrice]);
    });

    test('a failing payments API keeps the Lightning prices', () async {
      final cubit = build(
        repository: _relays(() => [_event(_lightningTags)]),
        subPlans: () async => null,
      );
      await cubit.load();

      expect(cubit.state.plans.ln, [_lnPrice]);
      expect(cubit.state.isFiatKnown, isFalse);
    });

    test('unknown fiat prices are never published over', () async {
      final cubit = build(
        repository: _relays(() => [_event(_fiatTags)]),
        subPlans: () async => null,
        onTags: (_) => fail('must not be published'),
      );
      await cubit.load();

      expect(await save(cubit), isFalse);
      expect(cubit.state.isBlockedByLoad, isTrue);
    });
  });

  group('CreatorPlans.newestOf', () {
    test('picks the newest event of this creator and gateway', () {
      final newest = _event([_group], createdAt: 300);
      expect(
        CreatorPlans.newestOf(
          [
            _event([], createdAt: 200),
            newest,
            _event([], createdAt: 900, pubkey: 'someone-else'),
            _event([], createdAt: 900, gateway: 'another-gateway'),
          ],
          creator: 'creator',
          gateway: 'gateway',
        )?.event.id,
        newest.id,
      );
    });
  });
}
