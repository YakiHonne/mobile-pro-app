import 'dart:async';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/checkout_cubit/checkout_cubit.dart';
import 'package:yaki_pro/logic/checkout_cubit/store_prices.dart';
import 'package:yaki_pro/logic/metadata_cubit/metadata_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/models/yakipro_pricing_plan_model.dart';
import 'package:yaki_pro/repositories/http_functions_repository.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/desktop_platform.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/pricing/pricing_screen.dart';
import 'package:yaki_pro/views/pricing/widgets/checkout_screen.dart';
import 'package:yaki_pro/views/pricing/widgets/plan_card.dart';
import 'package:yaki_pro/views/pricing/widgets/plans_not_loaded.dart';
import 'package:yaki_pro/views/subscription/widgets/restore_purchases.dart';
import 'package:yaki_pro/views/subscription/widgets/subscription_section.dart';

import 'au35_fakes.dart';

class _Metadata extends Cubit<MetadataState> implements MetadataCubit {
  _Metadata() : super(const MetadataState());
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Adapter implements HttpClientAdapter {
  _Adapter(this.answer);
  final Future<ResponseBody> Function(RequestOptions) answer;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => answer(options);
  @override
  void close({bool force = false}) {}
}

PricingPlan _plan(String plan, String name, String price, String product) => (
  id: plan,
  plan: plan,
  priceId: 'server_price_$plan',
  iapProductId: product,
  name: name,
  price: price,
  satsRaw: 18000,
  sats: '18,000',
  period: '/ month',
  desc: '',
  highlighted: plan == 'premium',
  features: const [(text: 'AI Writing Assistant', dim: false)],
);

final _basic = _plan('basic', 'Creator', r'$11.99', creator);
final _premium = _plan('premium', 'Premium', r'$22.99', pro);

GooglePlayProductDetails _playOffer(List<(String, int)> phases) =>
    GooglePlayProductDetails.fromProductDetails(
      ProductDetailsWrapper(
        description: '',
        name: '',
        productId: pro,
        productType: ProductType.subs,
        title: '',
        subscriptionOfferDetails: [
          SubscriptionOfferDetailsWrapper(
            basePlanId: 'monthly',
            offerTags: const [],
            offerIdToken: 'token',
            pricingPhases: [
              for (final (price, micros) in phases)
                PricingPhaseWrapper(
                  billingCycleCount: 1,
                  billingPeriod: 'P1M',
                  formattedPrice: price,
                  priceAmountMicros: micros,
                  priceCurrencyCode: 'EUR',
                  recurrenceMode: RecurrenceMode.finiteRecurring,
                ),
            ],
          ),
        ],
      ),
    ).single;

void main() {
  late World world;

  // First, because the shared connection must not start in a widget test.
  test('plans that cannot be loaded or read come back empty', () async {
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => Directory.systemTemp.createTempSync().path,
        );
    dotenv.testLoad(fileInput: 'YAKIPRO_API_URL=https://api.invalid');
    currentSigner = FakeSigner(alice);
    final dio = await HttpFunctionsRepository.getYakiProDio();
    Future<List<PricingPlan>> ask(
      int status,
      String body, {
      bool isJson = true,
    }) {
      dio.httpClientAdapter = _Adapter(
        (_) async => ResponseBody.fromString(
          body,
          status,
          headers: {
            'content-type': [isJson ? 'application/json' : 'text/plain'],
          },
        ),
      );
      return HttpFunctionsRepository.yakiProGetSubscriptionPlans();
    }

    expect(await ask(503, 'no available server', isJson: false), isEmpty);
    expect(await ask(200, 'no available server', isJson: false), isEmpty);
    expect(await ask(200, '{}'), isEmpty);
    expect(await ask(200, '{"plans":[{"plan":"basic"}]}'), isEmpty);
    dio.httpClientAdapter = _Adapter(
      (o) async => throw DioException.connectionTimeout(
        timeout: Duration.zero,
        requestOptions: o,
      ),
    );
    expect(
      await HttpFunctionsRepository.yakiProGetSubscriptionPlans(),
      isEmpty,
    );
    final plans = await ask(
      200,
      '{"plans":[{"plan":"basic","name":"Creator","usd_price":11.99,'
      '"price_id":"p1","yakipro_iap_prod_id":"$creator"}]}',
    );
    expect(plans.single.price, r'$11.99');
    expect(plans.single.priceId, 'p1');
    currentSigner = null;
  });

  group('the price on Play', () {
    test('is the lasting one, not a free trial or a first discount', () {
      expect(
        storePriceOf(
          _playOffer([('Free', 0), ('0,99 €', 990000), ('24,99 €', 24990000)]),
        ),
        '24,99 €',
      );
      expect(storePriceOf(_playOffer([('24,99 €', 24990000)])), '24,99 €');
    });
  });

  group('store prices', () {
    setUp(() => world = World(MobileStore.apple));
    tearDown(() => world.dispose());

    test('leave out what the store does not price', () async {
      world.store.prices[pro] = '24,99 €';
      expect(await loadStorePrices([pro, creator, '']), {pro: '24,99 €'});
      expect(world.store.loaded, [pro, creator]);
    });

    test('are empty when the store fails, and never ask for nothing', () async {
      world.store.onQuery = () async => throw StateError('no store');
      expect(await loadStorePrices([pro]), isEmpty);
      world.store.loaded.clear();
      expect(await loadStorePrices(['']), isEmpty);
      expect(world.store.loaded, isEmpty);
    });
  });

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    bool isDesktop = false,
    double textScale = 1,
    Size size = const Size(390, 1400),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    metadataCubit = _Metadata();
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    themeCubit = ThemeCubit();
    debugDesktopPlatform = isDesktop;
    addTearDown(() => debugDesktopPlatform = null);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<YakiProAuthCubit>.value(value: yakiProAuthCubit),
          BlocProvider<ThemeCubit>.value(value: themeCubit),
        ],
        child: TranslationProvider(
          child: MaterialApp(
            navigatorKey: YNavigator.navigatorKey,
            navigatorObservers: [BotToastNavigatorObserver()],
            builder: (context, child) => BotToastInit()(
              context,
              MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: Sizer(
                  builder: (_, _, _) => ResponsiveBreakpoints.builder(
                    breakpoints: kResponsiveBreakpoints,
                    child: child!,
                  ),
                ),
              ),
            ),
            home: child,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  World open(MobileStore store) {
    world = World(store);
    addTearDown(world.dispose);
    return world;
  }

  group('plans screen', () {
    for (final isBlocked in [false, true]) {
      testWidgets(
        'no plans shows an error and Try again (blocked: $isBlocked)',
        (tester) async {
          open(MobileStore.apple);
          var calls = 0;
          await show(
            tester,
            PricingScreen(
              blocking: isBlocked,
              loadPlans: () async => ++calls < 3 ? [] : [_basic, _premium],
            ),
          );
          expect(find.text(t.pricing_plans_load_error), findsOneWidget);
          expect(find.byType(PlanCard), findsNothing);
          expect(
            find.byType(RestorePurchasesButton),
            isBlocked ? findsOneWidget : findsNothing,
          );
          final deleteAccount = find.text(t.deleteAccount.capitalizeFirst());
          expect(deleteAccount, isBlocked ? findsOneWidget : findsNothing);
          expect(find.text(t.termsOfUse), findsOneWidget);
          expect(find.text(t.privacyPolicy), findsOneWidget);
          expect(find.text(t.pricing_footer), findsNothing);
          if (isBlocked) {
            await tester.tap(deleteAccount);
            await tester.pump(const Duration(seconds: 1));
            expect(find.byType(CupertinoAlertDialog), findsOneWidget);
            YNavigator.navigatorKey.currentState!.pop();
            await tester.pump();
            await tester.pump(const Duration(seconds: 1));
          }
          await tester.tap(find.text(t.checkout_retry));
          await tester.pump();
          await tester.pump();
          expect(calls, 2);
          expect(find.byType(PlansNotLoaded), findsOneWidget);
          await tester.tap(find.text(t.checkout_retry));
          await tester.pump();
          await tester.pump();
          expect(find.byType(PlansNotLoaded), findsNothing);
          expect(find.text(t.pricing_footer), findsOneWidget);
          expect(find.byType(PlanCard), findsWidgets);
          world.dispose();
        },
      );
    }

    for (final store in MobileStore.values) {
      testWidgets('shows the ${store.name} price, never ours', (tester) async {
        open(store).store.prices.addAll({creator: '12,99 €', pro: '24,99 €'});
        await show(
          tester,
          PricingScreen(loadPlans: () async => [_basic, _premium]),
        );
        expect(find.text('12,99 €'), findsOneWidget);
        expect(find.textContaining(r'$'), findsNothing);
        world.dispose();
      });
    }

    testWidgets('waits for the price, then says the store will show it', (
      tester,
    ) async {
      final answer = Completer<void>();
      open(MobileStore.apple).store.onQuery = () => answer.future;
      await show(tester, PricingScreen(loadPlans: () async => [_basic]));
      expect(find.textContaining(r'$'), findsNothing);
      expect(find.text(t.pricing_store_price_later), findsNothing);
      expect(find.text(t.pricing_cta_subscribe), findsOneWidget);
      answer.completeError(StateError('no store'));
      await tester.pump();
      await tester.pump();
      expect(find.text(t.pricing_store_price_later), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);
      final button = tester.widget<TextButton>(
        find.widgetWithText(TextButton, t.pricing_cta_subscribe),
      );
      expect(button.onPressed, isNotNull);
      world.dispose();
    });

    testWidgets('a store that never answers stops waiting', (tester) async {
      open(MobileStore.apple).store.onQuery = () => Completer<void>().future;
      await show(tester, PricingScreen(loadPlans: () async => [_basic]));
      await tester.pump(const Duration(seconds: 21));
      await tester.pump();
      expect(find.text(t.pricing_store_price_later), findsOneWidget);
      world.dispose();
    });

    testWidgets('desktop keeps our price and never asks the store', (
      tester,
    ) async {
      open(MobileStore.apple);
      debugMobileStore = null;
      await show(
        tester,
        PricingScreen(loadPlans: () async => [_basic]),
        isDesktop: true,
      );
      expect(find.text(r'$11.99'), findsOneWidget);
      expect(world.store.loaded, isEmpty);
      world.dispose();
    });

    testWidgets('a long price fits at large text', (tester) async {
      open(MobileStore.google);
      await show(
        tester,
        Scaffold(
          body: SizedBox(
            width: 280,
            child: PlanCard(
              plan: withPrice(_basic, 'Rp 1.379.000,00'),
              isLn: false,
              isCurrent: false,
              isUpgrade: false,
              onCheckout: () {},
            ),
          ),
        ),
        textScale: 1.5,
      );
      expect(find.text('Rp 1.379.000,00'), findsOneWidget);
      expect(tester.takeException(), isNull);
      world.dispose();
    });
  });

  group('checkout', () {
    Future<void> pay(WidgetTester tester, PricingPlan plan) async {
      await show(
        tester,
        CheckoutScreen(
          plan: plan,
          method: CheckoutMethod.iap,
          createCubit: () => world.checkout(plan),
        ),
        size: const Size(390, 844),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('shows the price of the product being sold', (tester) async {
      open(MobileStore.apple).store.prices[pro] = '24,99 €';
      await pay(tester, withPrice(_premium, ''));
      expect(world.store.sold, hasLength(1));
      expect(find.text('24,99 € / month'), findsOneWidget);
      expect(find.textContaining(r'$'), findsNothing);
      world.store.deliver(purchase('1'));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(t.pricing_footer), findsOneWidget);
      expect(find.text('24,99 € / month'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      world.dispose();
    });

    testWidgets('leaves the total out while the price is unknown', (
      tester,
    ) async {
      open(MobileStore.apple);
      await pay(tester, withPrice(_premium, ''));
      expect(find.text(t.checkout_method), findsOneWidget);
      expect(find.text(t.checkout_total), findsNothing);
      await tester.pumpWidget(const SizedBox());
      world.dispose();
    });
  });

  testWidgets('Lightning checkout shows sats like the card', (tester) async {
    open(MobileStore.apple);
    dotenv.testLoad(fileInput: 'YAKIPRO_LIGHTNING_ADDR=pay@example.invalid');
    final checkout = CheckoutCubit(
      plan: _premium,
      method: CheckoutMethod.lightning,
      accountKey: () => alice,
      lightningStatus: () => Completer<Map<String, dynamic>?>().future,
      lightningFetch: (_) => Completer<Map<String, dynamic>?>().future,
    );
    await show(
      tester,
      CheckoutScreen(
        plan: _premium,
        method: CheckoutMethod.lightning,
        createCubit: () => checkout,
      ),
      isDesktop: true,
      size: const Size(390, 844),
    );
    if (checkout.state.phase != CheckoutPhase.paying) {
      fail('checkout ended early: ${checkout.state.error}');
    }
    expect(find.text('18,000 ${t.pricing_sats_period}'), findsOneWidget);
    expect(find.textContaining(r'$'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
    world.dispose();
  });

  group('switching plan', () {
    late List<(String, String)> sent;
    late Map<String, dynamic> status;

    setUp(() {
      sent = [];
      status = {
        'active': true,
        'plan': 'basic',
        'last_payment_method': 'stripe',
        'next_subscription': 1801612800,
      };
    });

    Future<void> showSwitcher(
      WidgetTester tester, {
      Future<List<PricingPlan>> Function()? loadPlans,
    }) async {
      open(MobileStore.apple);
      debugMobileStore = null;
      subscriptionCubit = SubscriptionCubit(
        fetchStatus: () async => status,
        fetchUsage: () async => null,
        change: (plan, price) async {
          sent.add((plan, price));
          return true;
        },
      );
      await subscriptionCubit.refreshStatus();
      await show(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: SubscriptionSection(
              onUpgrade: () {},
              loadPlans: loadPlans ?? () async => [_basic, _premium],
            ),
          ),
        ),
        isDesktop: true,
      );
    }

    Future<void> tapSwitch(WidgetTester tester) async {
      await tester.tap(find.text(t.sub_switch));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    Future<void> tap(WidgetTester tester, String label) async {
      await tester.tap(find.text(label));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
    }

    testWidgets('asks first, then sends the plan of our server', (
      tester,
    ) async {
      await showSwitcher(tester);
      expect(find.text(r'$11.99'), findsOneWidget);
      expect(find.text(r'$22.99'), findsOneWidget);
      expect(find.text(r'$9'), findsNothing);
      expect(find.text(r'$19'), findsNothing);
      await tapSwitch(tester);
      expect(sent, isEmpty);
      expect(find.text(t.sub_switch_title(plan: 'Premium')), findsOneWidget);
      expect(
        find.text(
          t.sub_switch_desc(
            price: r'$22.99 / month',
            date: fmtSubDate(1801612800),
            current: 'Creator',
          ),
        ),
        findsOneWidget,
      );
      final text = tester.renderObject<RenderParagraph>(
        find.textContaining(r'$22.99 / month'),
      );
      expect(text.didExceedMaxLines, isFalse);
      await tap(tester, t.sub_switch_confirm);
      expect(sent, [('premium', 'server_price_premium')]);
      expect(find.text(t.sub_switch_confirm), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      world.dispose();
    });

    for (final key in ['cancel_at_period_end', 'pending_plan']) {
      testWidgets('is not offered with $key', (tester) async {
        status[key] = key == 'pending_plan' ? 'premium' : true;
        await showSwitcher(tester);
        final button = tester.widget<TextButton>(
          find.widgetWithText(TextButton, t.sub_switch),
        );
        expect(button.style?.backgroundBuilder, isNotNull);
        await tapSwitch(tester);
        expect(find.text(t.sub_switch_confirm), findsNothing);
        expect(sent, isEmpty);
        world.dispose();
      });
    }

    testWidgets('the confirm button is not drawn as a danger', (tester) async {
      await showSwitcher(tester);
      await tapSwitch(tester);
      final context = tester.element(find.text(t.sub_switch_confirm));
      expect(
        DefaultTextStyle.of(context).style.color,
        Theme.of(context).primaryColor,
      );
      world.dispose();
    });

    testWidgets('Cancel sends nothing', (tester) async {
      await showSwitcher(tester);
      await tapSwitch(tester);
      await tester.tap(find.text(t.cancel.capitalizeFirst()).last);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text(t.sub_switch_confirm), findsNothing);
      expect(sent, isEmpty);
      world.dispose();
    });

    testWidgets('without a renewal date none is invented', (tester) async {
      status['next_subscription'] = 0;
      await showSwitcher(tester);
      await tapSwitch(tester);
      expect(
        find.text(
          t.sub_switch_desc_no_date(
            price: r'$22.99 / month',
            current: 'Creator',
          ),
        ),
        findsOneWidget,
      );
      world.dispose();
    });

    for (final what in ['account', 'subscription']) {
      testWidgets('sends nothing if the $what changed meanwhile', (
        tester,
      ) async {
        await showSwitcher(tester);
        await tapSwitch(tester);
        if (what == 'account') {
          currentSigner = FakeSigner(bob);
        } else {
          status = {...status, 'pending_plan': 'premium'};
          await subscriptionCubit.refreshStatus();
          await tester.pump();
        }
        await tap(tester, t.sub_switch_confirm);
        expect(sent, isEmpty);
        await tester.pump(const Duration(seconds: 5));
        world.dispose();
      });
    }

    testWidgets('no plans: an error, Try again and nothing to switch', (
      tester,
    ) async {
      var calls = 0;
      await showSwitcher(
        tester,
        loadPlans: () async => ++calls == 1 ? [] : [_basic, _premium],
      );
      expect(find.byType(PlansNotLoaded), findsOneWidget);
      expect(find.text(t.sub_switch), findsNothing);
      await tap(tester, t.checkout_retry);
      expect(find.text(t.sub_switch), findsOneWidget);
      world.dispose();
    });

    testWidgets('a plan without a price id cannot be chosen', (tester) async {
      await showSwitcher(
        tester,
        loadPlans: () async => [
          _basic,
          (
            id: '',
            plan: 'premium',
            priceId: '',
            iapProductId: pro,
            name: 'Premium',
            price: r'$22.99',
            satsRaw: 0,
            sats: '',
            period: '/ month',
            desc: '',
            highlighted: true,
            features: const [],
          ),
        ],
      );
      await tapSwitch(tester);
      expect(find.text(t.sub_switch_confirm), findsNothing);
      world.dispose();
    });
  });
}
