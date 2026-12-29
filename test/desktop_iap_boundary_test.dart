import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/checkout_cubit/checkout_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/views/pricing/widgets/lightning_invoice_sheet.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/models/yakipro_subscription_model.dart';
import 'package:yaki_pro/utils/desktop_platform.dart';
import 'package:yaki_pro/views/subscription/widgets/subscription_section.dart';

class _SubscriptionFixture extends SubscriptionCubit {
  void setStatus(YakiProSubscriptionStatus status) =>
      emit(SubscriptionState(subscriptionStatus: status));
}

class _StoreProbe extends InAppPurchasePlatform {
  int calls = 0;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream {
    calls++;
    return const Stream.empty();
  }

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> identifiers) {
    calls++;
    throw StateError('Unexpected store query');
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) {
    calls++;
    throw StateError('Unexpected purchase');
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) {
    calls++;
    throw StateError('Unexpected restore');
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) {
    calls++;
    throw StateError('Unexpected acknowledgement');
  }
}

void main() {
  test('only native iOS and Android select their mobile stores', () {
    for (final (os, expected) in <(String, MobileStore?)>[
      ('ios', MobileStore.apple),
      ('android', MobileStore.google),
      ('macos', null),
      ('windows', null),
      ('linux', null),
      ('fuchsia', null),
    ]) {
      expect(
        mobileStoreForPlatform(operatingSystem: os, isWeb: false),
        expected,
      );
      expect(mobileStoreForPlatform(operatingSystem: os, isWeb: true), isNull);
    }
  });

  test('desktop direct IAP and restore stop before store access', () async {
    expect(isDesktopPlatform, isTrue);
    expect(isMobileStorePlatform, isFalse);
    // Initialize the wrapper without registering the host StoreKit plugin,
    // then install a probe that fails if any store operation is attempted.
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    InAppPurchase.instance;
    debugDefaultTargetPlatformOverride = null;
    final store = _StoreProbe();
    InAppPurchasePlatform.instance = store;
    yakiProAuthCubit = YakiProAuthCubit();
    final checkout = CheckoutCubit(
      plan: (
        id: '',
        plan: '',
        priceId: '',
        iapProductId: '',
        name: '',
        price: '',
        satsRaw: 0,
        sats: '',
        period: '',
        desc: '',
        highlighted: false,
        features: <({String text, bool dim})>[],
      ),
      method: CheckoutMethod.iap,
    );
    await checkout.start();
    expect(checkout.state.phase, CheckoutPhase.failed);
    final subscription = SubscriptionCubit();
    expect(await subscription.restorePurchases(), RestoreOutcome.failed);
    expect(subscription.state.restoringPurchases, isFalse);
    expect(store.calls, 0);
    await checkout.close();
    await subscription.close();
    await yakiProAuthCubit.close();
  });

  test('desktop Stripe checkout reports a failed launcher', () async {
    yakiProAuthCubit = YakiProAuthCubit();
    var linkCalls = 0;
    var launchCalls = 0;
    final checkout = CheckoutCubit(
      plan: (
        id: '',
        plan: '',
        priceId: '',
        iapProductId: '',
        name: '',
        price: '',
        satsRaw: 0,
        sats: '',
        period: '',
        desc: '',
        highlighted: false,
        features: <({String text, bool dim})>[],
      ),
      method: CheckoutMethod.stripe,
      accountKey: () => 'synthetic',
      stripeStatus: () async => {'active': false},
      stripeLink: (_) async {
        linkCalls++;
        return 'https://example.invalid';
      },
      stripeLaunch: (_) async {
        launchCalls++;
        return false;
      },
    );
    await checkout.start();
    expect(checkout.state.phase, CheckoutPhase.failed);
    expect(checkout.state.error, t.pricing_error_checkout);
    expect(linkCalls, 1);
    expect(launchCalls, 1);
    await checkout.close();
    await yakiProAuthCubit.close();
  });

  test('desktop receipt helpers do not validate or acknowledge', () async {
    final store = _StoreProbe();
    InAppPurchasePlatform.instance = store;
    final purchase = PurchaseDetails(
      purchaseID: 'synthetic',
      productID: 'synthetic',
      verificationData: PurchaseVerificationData(
        localVerificationData: '',
        serverVerificationData: '',
        source: 'synthetic',
      ),
      transactionDate: null,
      status: PurchaseStatus.purchased,
    );
    expect(await validateIapPurchase(purchase), IapValidation.invalid);
    await ackIapPurchase(purchase);
    expect(store.calls, 0);
  });

  testWidgets('desktop Lightning invoice and confirmation use fake services', (
    tester,
  ) async {
    dotenv.testLoad(fileInput: 'YAKIPRO_LIGHTNING_ADDR=test@example.invalid');
    yakiProAuthCubit = YakiProAuthCubit();
    var fetchCalls = 0;
    var invoiceCalls = 0;
    var paidCalls = 0;
    var current = true;
    final events = StreamController<Map<String, dynamic>>();
    final checkout = CheckoutCubit(
      plan: (
        id: '',
        plan: 'basic',
        priceId: '',
        iapProductId: '',
        name: 'Basic',
        price: '',
        satsRaw: 1,
        sats: '1',
        period: '',
        desc: '',
        highlighted: false,
        features: <({String text, bool dim})>[],
      ),
      method: CheckoutMethod.lightning,
      accountKey: () => 'synthetic',
      lightningFetch: (_) async {
        fetchCalls++;
        return {'callback': 'https://example.invalid'};
      },
      lightningInvoice:
          ({required callback, required amountSats, required comment}) async {
            invoiceCalls++;
            return 'synthetic-invoice';
          },
      lightningStatus: () async => null,
    );
    await checkout.start();
    expect(checkout.state.invoice, 'synthetic-invoice');
    expect(fetchCalls, 1);
    expect(invoiceCalls, 1);
    checkout.invoiceShown();
    expect(checkout.state.invoice, isNull);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: LightningInvoiceSheet(
              invoice: 'synthetic-invoice',
              planName: 'Basic',
              sats: '1',
              pubkey: 'synthetic',
              onPaymentHint: () async => paidCalls++,
              isCurrent: () => current,
              paymentStream: (_) => events.stream,
            ),
          ),
        ),
      ),
    );
    expect(find.text('synthetic-invoice'), findsOneWidget);
    events.add({'status': 'paid'});
    events.add({'status': 'paid'});
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(paidCalls, 1);
    expect(
      find.textContaining('does not confirm this invoice'),
      findsOneWidget,
    );
    expect(find.text('Payment confirmed!'), findsNothing);
    current = false;
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('synthetic-invoice'), findsNothing);
    expect(find.textContaining('The account changed'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    checkout.lightningDismissed();
    expect(checkout.state.phase, CheckoutPhase.cancelled);
    await checkout.lightningPaymentHint();
    expect(checkout.state.phase, CheckoutPhase.cancelled);
    await checkout.close();
    unawaited(events.close());
    await yakiProAuthCubit.close();
  });

  testWidgets('desktop hides restore and mobile store management', (
    tester,
  ) async {
    final subscription = _SubscriptionFixture();
    subscriptionCubit = subscription;
    subscription.setStatus(
      const YakiProSubscriptionStatus(active: true, lastPaymentMethod: 'iap'),
    );
    addTearDown(subscription.close);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SubscriptionSection(onUpgrade: () {}),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(RestorePurchasesButton), findsNothing);
    expect(find.text('Manage on App Store'), findsNothing);
    expect(find.text('Manage on Google Play'), findsNothing);
    expect(find.text('Google Play'), findsNothing);
    expect(find.text('App Store'), findsNothing);
    expect(find.text(t.checkout_method_iap), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
