import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/plans_cubit/plans_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/repositories/creator_plans_repository.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/plans/plans_screen.dart';
import 'package:yaki_pro/views/plans/widgets/pricing_section.dart';
import 'package:yaki_pro/views/plans/widgets/save_bar.dart';

class _Signer implements EventSigner {
  @override
  String getPublicKey() => 'creator';
  @override
  bool canSign() => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _plans = Event.withoutSignature(
  kind: 30164,
  pubkey: 'creator',
  content: '',
  createdAt: 100,
  tags: [
    ['d', 'gateway'],
    ['price', 'fiat', 'price_1', 'Gold', '5', 'monthly'],
    ['price', 'lightning', 'p1', 'Sats plan', '1000', 'monthly'],
  ],
);

const _apiPlans = <dynamic>[
  {
    'provider': 'stripe-fiat',
    'active': true,
    'currency': 'usd',
    'pricing': [
      {'id': 'price_1', 'name': 'Gold', 'amount': 5, 'interval': 'monthly'},
    ],
  },
];

void main() {
  setUpAll(() async {
    dotenv.testLoad(
      fileInput:
          'YAKIPRO_GATEWAY_PUBKEY=gateway\nYAKIPRO_GATEWAY_URL=https://gw/',
    );
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    yakiProAuthCubit = YakiProAuthCubit();
  });

  setUp(() => currentSigner = _Signer());
  tearDown(() => currentSigner = null);

  Future<void> show(WidgetTester tester, PlansCubit Function() cubit) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      LiquidGlassWidgets.wrap(
        child: TranslationProvider(
          child: MaterialApp(
            builder: (context, child) => ResponsiveBreakpoints.builder(
              breakpoints: kResponsiveBreakpoints,
              child: BotToastInit()(context, child),
            ),
            home: Scaffold(body: PlansScreen(createCubit: cubit)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('Try again after opening offline restores fiat too', (
    tester,
  ) async {
    var isOnline = false;
    await show(
      tester,
      () => PlansCubit(
        getSubPlans: () async => isOnline ? _apiPlans : null,
        getProvider: () async => {'account_id': 'a', 'is_setup': true},
        repository: CreatorPlansRepository(
          fetch: (_) async => CreatorPlansFetchResult(
            events: isOnline ? [_plans] : [],
            asked: 5,
            answered: isOnline ? 5 : 0,
          ),
        ),
      ),
    );
    expect(find.text(t.plans_lightning_not_loaded), findsOneWidget);
    expect(find.byType(PlansPriceCard), findsNothing);

    isOnline = true;
    await tester.tap(find.text(t.checkout_retry));
    await tester.pump();
    await tester.pump();
    await tester.pump();

    expect(find.text('Gold'), findsOneWidget);
    expect(find.text('Sats plan'), findsOneWidget);
    expect(
      find.byType(PlansSaveBar),
      findsNothing,
      reason: 'restored prices are not a pending change',
    );
  });

  testWidgets('prices cannot be deleted while a save is running', (
    tester,
  ) async {
    final cubit = PlansCubit(
      getSubPlans: () async => _apiPlans,
      getProvider: () async => {'account_id': 'a', 'is_setup': true},
      repository: CreatorPlansRepository(
        fetch: (_) async =>
            CreatorPlansFetchResult(events: [_plans], asked: 5, answered: 5),
      ),
    );
    await show(tester, () => cubit);
    final trash = find.byIcon(LucideIcons.trash2).first;

    cubit.emit(cubit.state.copyWith(status: PlansStatus.saving));
    await tester.pump();
    await tester.pump();
    await tester.tap(trash, warnIfMissed: false);
    await tester.pump();
    expect(find.text(t.plans_delete_title), findsNothing);

    cubit.emit(cubit.state.copyWith(status: PlansStatus.loaded));
    await tester.pump();
    await tester.pump();
    await tester.tap(trash);
    await tester.pump();
    expect(find.text(t.plans_delete_title), findsOneWidget);
  });
}
