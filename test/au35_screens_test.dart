import 'dart:async';
import 'dart:io';

import 'package:bot_toast/bot_toast.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/checkout_cubit/checkout_cubit.dart';
import 'package:yaki_pro/logic/metadata_cubit/metadata_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/repositories/http_functions_repository.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/repositories/store_purchase_api.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/desktop_platform.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/pricing/pricing_screen.dart';
import 'package:yaki_pro/views/pricing/widgets/checkout_screen.dart';
import 'package:yaki_pro/views/subscription/widgets/restore_purchases.dart';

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

void main() {
  late World world;

  // First, because the shared connection must not start in a widget test.
  test('the real request reads an error answer instead of throwing', () async {
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) async => Directory.systemTemp.createTempSync().path,
        );
    dotenv.testLoad(fileInput: 'YAKIPRO_API_URL=https://api.invalid');
    currentSigner = FakeSigner(alice);
    final dio = await HttpFunctionsRepository.getYakiProDio();
    Future<IapValidation> ask(
      Future<ResponseBody> Function(RequestOptions) answer,
    ) {
      dio.httpClientAdapter = _Adapter(answer);
      return StorePurchaseApi().validate(
        account: StoreAccount(pubkey: alice),
        isApple: true,
        receipt: 'r',
        productId: pro,
      );
    }

    ResponseBody json(int status, String body) => ResponseBody.fromString(
      body,
      status,
      headers: {
        'content-type': ['application/json'],
      },
    );
    expect(await ask((_) async => json(200, '{}')), IapValidation.valid);
    expect(await ask((_) async => json(503, '{}')), IapValidation.noAnswer);
    expect(
      await ask((_) async => json(402, '{"appleStatus":"jws_expired"}')),
      IapValidation.refused,
    );
    expect(
      await ask(
        (o) async => throw DioException.connectionTimeout(
          timeout: Duration.zero,
          requestOptions: o,
        ),
      ),
      IapValidation.noAnswer,
    );
    currentSigner = null;
  });

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    world = World(MobileStore.apple);
    addTearDown(world.dispose);
    metadataCubit = _Metadata();
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    themeCubit = ThemeCubit();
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
  }

  Widget blockedApp() => BlocBuilder<YakiProAuthCubit, YakiProAuthState>(
    builder: (_, state) => state.user?.accessBlocked == true
        ? const PricingScreen(blocking: true)
        : const Scaffold(body: Text('home')),
  );

  Future<void> tapRestore(WidgetTester tester) async {
    await tester.ensureVisible(find.byType(RestorePurchasesButton));
    await tester.pump();
    await tester.tap(find.text(t.pricing_restore_purchases));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> showBlocked(WidgetTester tester) async {
    // The plans come from the network, which a widget test does not have.
    await show(tester, blockedApp());
    world.server.blocked.add(alice);
    await world.auth.refreshSubscriptionStatus();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(PricingScreen), findsOneWidget);
  }

  testWidgets('Restore on the blocked screen lets the user in', (tester) async {
    await showBlocked(tester);
    world.store.owned = [purchase('1', status: PurchaseStatus.restored)];
    await tapRestore(tester);
    expect(find.text('home'), findsOneWidget);
    expect(find.byType(PricingScreen), findsNothing);
    world.dispose();
  });

  testWidgets('a failed check offers to try again', (tester) async {
    await showBlocked(tester);
    world.store.owned = [purchase('1', status: PurchaseStatus.restored)];
    world.server.isDown = true;
    await tapRestore(tester);
    expect(find.text(t.pricing_restore_check_failed), findsOneWidget);
    expect(find.text(t.pricing_restore_nothing), findsNothing);
    world.server.isDown = false;
    await tester.tap(find.text(t.checkout_retry));
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('home'), findsOneWidget);
    world.dispose();
  });

  testWidgets('the open plans screen has no Restore button', (tester) async {
    await show(tester, const PricingScreen());
    await tester.pump();
    expect(find.byType(RestorePurchasesButton), findsNothing);
  });

  for (final (wait, canCheck) in [
    (CheckoutWait.store, false),
    (CheckoutWait.pending, false),
    (CheckoutWait.server, true),
  ]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('waiting for ${wait.name} at text size $scale', (
        tester,
      ) async {
        late CheckoutCubit checkout;
        await show(
          tester,
          Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<bool>(
                  builder: (_) => CheckoutScreen(
                    plan: proPlan,
                    method: CheckoutMethod.iap,
                    createCubit: () => checkout = world.checkout(),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
          textScale: scale,
        );
        await tester.tap(find.text('open'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        switch (wait) {
          case CheckoutWait.store:
            await tester.pump(CheckoutCubit.storeTimeout);
          case CheckoutWait.pending:
            world.store.updates.add([purchase('1', isUnpaid: true)]);
          case CheckoutWait.server:
            world.server.isDown = true;
            world.store.deliver(purchase('1'));
        }
        await tester.pump();
        await tester.pump();
        expect(checkout.state.wait, wait);
        expect(find.text(t.checkout_wait_title), findsOneWidget);
        expect(find.text(t.checkout_failed), findsNothing);
        expect(find.text(t.pricing_error_store), findsNothing);
        expect(
          find.text(t.checkout_check_again),
          canCheck ? findsOneWidget : findsNothing,
        );
        await tester.tap(find.text(t.ok));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('open'), findsOneWidget);
        world.dispose();
      });
    }
  }
}
