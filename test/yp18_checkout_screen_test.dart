import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/checkout_cubit/checkout_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/pricing/widgets/checkout_screen.dart';
import 'package:yaki_pro/views/pricing/widgets/lightning_invoice_sheet.dart';

const _plan = (
  id: '',
  plan: 'premium',
  priceId: '',
  iapProductId: '',
  name: 'Premium',
  price: '',
  satsRaw: 10,
  sats: '10',
  period: '',
  desc: '',
  highlighted: false,
  features: <({String text, bool dim})>[],
);

/// Shows an invoice, and answers a payment hint when told to.
class _Checkout extends CheckoutCubit {
  _Checkout() : super(plan: _plan, method: CheckoutMethod.lightning);

  Completer<bool>? check;
  bool isDismissed = false;

  @override
  bool get isLightningSessionCurrent => state.phase == CheckoutPhase.paying;

  @override
  Future<void> start() async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    emit(state.copyWith(phase: CheckoutPhase.paying, invoice: 'invoice'));
  }

  @override
  Future<void> lightningPaymentHint() async {
    if (check != null) return;
    check = Completer();
    if (await check!.future) {
      if (!isClosed) emit(state.copyWith(phase: CheckoutPhase.success));
    } else if (isDismissed && !isClosed) {
      emit(state.copyWith(phase: CheckoutPhase.cancelled));
    }
  }

  @override
  void lightningDismissed() {
    if (check != null && !check!.isCompleted) {
      isDismissed = true;
    } else if (state.phase == CheckoutPhase.paying) {
      emit(state.copyWith(phase: CheckoutPhase.cancelled));
    }
  }
}

void main() {
  late _Checkout checkout;

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    yakiProAuthCubit = YakiProAuthCubit();
    checkout = _Checkout();
    await tester.pumpWidget(
      BlocProvider.value(
        value: yakiProAuthCubit,
        child: TranslationProvider(
          child: MaterialApp(
            builder: (context, child) => Sizer(
              builder: (_, _, _) => ResponsiveBreakpoints.builder(
                breakpoints: kResponsiveBreakpoints,
                child: child!,
              ),
            ),
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (inner) => Scaffold(
                        body: TextButton(
                          onPressed: () => Navigator.of(inner).push(
                            MaterialPageRoute<bool>(
                              builder: (_) => CheckoutScreen(
                                plan: _plan,
                                method: CheckoutMethod.lightning,
                                createCubit: () => checkout,
                              ),
                            ),
                          ),
                          child: const Text('plans'),
                        ),
                      ),
                    ),
                  ),
                  child: const Text('home'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('home'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('plans'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(find.byType(LightningInvoiceSheet), findsOneWidget);
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  void hint(WidgetTester tester) => unawaited(
    tester
        .widget<LightningInvoiceSheet>(find.byType(LightningInvoiceSheet))
        .onPaymentHint(),
  );

  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('a confirmed payment closes the invoice and shows success', (
    tester,
  ) async {
    await open(tester);
    hint(tester);
    checkout.check!.complete(true);
    await settle(tester);
    expect(find.byType(LightningInvoiceSheet), findsNothing);
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(checkout.state.phase, CheckoutPhase.success);
    expect(find.text(t.pricing_footer), findsOneWidget);
    expect(tester.takeException(), isNull);
    await finish(tester);
  });

  testWidgets('an unpaid invoice that is closed returns to the plans', (
    tester,
  ) async {
    await open(tester);
    checkout.check ??= Completer()..complete(false);
    Navigator.of(tester.element(find.byType(LightningInvoiceSheet))).pop();
    await settle(tester);
    expect(find.byType(CheckoutScreen), findsNothing);
    expect(find.text('plans'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('a check that ends while leaving closes no other screen', (
    tester,
  ) async {
    await open(tester);
    hint(tester);
    Navigator.of(tester.element(find.byType(LightningInvoiceSheet))).pop();
    await settle(tester);
    expect(find.byType(CheckoutScreen), findsOneWidget);
    Navigator.of(tester.element(find.byType(CheckoutScreen))).pop();
    await tester.pump();
    checkout.check!.complete(false);
    await settle(tester);
    expect(find.text('plans'), findsOneWidget);
    expect(find.text('home'), findsNothing);
    await finish(tester);
  });

  testWidgets('a lost connection starts a check, and coming back another', (
    tester,
  ) async {
    final events = StreamController<Map<String, dynamic>>();
    var hints = 0;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: LightningInvoiceSheet(
              invoice: 'invoice',
              planName: 'Premium',
              sats: '10',
              pubkey: 'a',
              onPaymentHint: () async => hints++,
              isCurrent: () => true,
              paymentStream: (_) => events.stream,
            ),
          ),
        ),
      ),
    );
    events.addError(StateError('lost'));
    unawaited(events.close());
    await tester.pump();
    await tester.pump();
    expect(hints, 1);
    expect(find.text(t.pricing_connection_lost), findsOneWidget);

    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    expect(hints, 2);
    await finish(tester);
  });
}
