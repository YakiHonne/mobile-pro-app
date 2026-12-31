// ignore_for_file: implementation_imports, invalid_use_of_visible_for_testing_member

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/checkout_cubit/checkout_cubit.dart';
import 'package:yaki_pro/logic/checkout_cubit/store_purchases.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/models/yakipro_pricing_plan_model.dart';
import 'package:yaki_pro/models/yakipro_user_model.dart';
import 'package:yaki_pro/repositories/store_purchase_api.dart';
import 'package:yaki_pro/utils/desktop_platform.dart';
import 'package:yaki_pro/utils/utils.dart';

final alice = 'a' * 64;
final bob = 'b' * 64;
const aliceToken = '11111111-2222-4333-8444-555555555555';
const bobToken = '99999999-8888-4777-8666-555555555555';
const pro = 'yakipro_pro_monthly';
const creator = 'yakipro_creator_monthly';

const PricingPlan proPlan = (
  id: '',
  plan: 'premium',
  priceId: '',
  iapProductId: pro,
  name: 'Pro',
  price: r'$19',
  satsRaw: 0,
  sats: '',
  period: '/ month',
  desc: '',
  highlighted: false,
  features: <({String text, bool dim})>[],
);

class FakeSigner implements EventSigner {
  FakeSigner(this.pubkey);
  final String pubkey;
  @override
  String getPublicKey() => pubkey;
  @override
  bool canSign() => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Our server, with one session at a time like the real cookie.
class FakeServer {
  String session = alice;
  bool isDown = false;
  bool hasToken = true;
  bool isExpired = false;
  int renewals = 0;
  int statusReads = 0;
  final plans = <String, String>{};
  final blocked = <String>{};
  final androidTokens = <String, String>{};
  final appleIds = <String, String>{};

  /// Every receipt that was sent, with the account it was filed under.
  final receipts = <(String account, String receipt)>[];
  StoreApiAnswer Function(String receipt, String product)? onValidate;
  Future<void>? validateDelay;
  String method = 'iap';

  Map<String, dynamic> status() => {
    'pubkey': session,
    'active': plans.containsKey(session),
    'plan': plans[session] ?? 'free',
    'access_blocked': blocked.contains(session),
    'last_payment_method': plans.containsKey(session) ? method : '',
    'android_purchase_token': androidTokens[session] ?? '',
    'apple_original_transaction_id': appleIds[session] ?? '',
    if (hasToken)
      'store_account_token': session == alice ? aliceToken : bobToken,
  };

  Future<StoreApiAnswer> request(
    String method,
    String path,
    Map<String, dynamic>? data,
  ) async {
    if (isDown) throw TimeoutException('down');
    if (isExpired) return (status: 401, body: {'message': 'login'});
    if (path.endsWith('/subscription-status')) {
      statusReads++;
      return (status: 200, body: status());
    }
    final receipt = data!['receipt'] as String;
    final product = data['product_id'] as String;
    receipts.add((session, receipt));
    await validateDelay;
    final answer = onValidate?.call(receipt, product);
    if (answer != null) return answer;
    plans[session] = product == pro ? 'premium' : 'basic';
    blocked.remove(session);
    return (status: 200, body: status());
  }

  Future<bool> renew() async {
    renewals++;
    if (isDown) return false;
    isExpired = false;
    session = currentSigner!.getPublicKey();
    return true;
  }
}

class FakeStore extends InAppPurchasePlatform {
  var updates = StreamController<List<PurchaseDetails>>.broadcast();
  List<OpenPurchase> open = [];
  List<PurchaseDetails> owned = [];
  final closed = <String?>[];
  final sold = <PurchaseParam>[];
  final loaded = <String>[];
  final prices = <String, String>{};
  Future<void> Function()? onQuery;
  bool isRestoreBroken = false;
  bool isCloseBroken = false;
  bool isOpenListBroken = false;
  AppleSubscription? currentApple;
  final appleIds = <String>{};
  Future<bool> Function(PurchaseParam param)? onBuy;

  void hold(PurchaseDetails purchase, {DateTime? expiresAt}) =>
      open.add((details: purchase, expiresAt: expiresAt));

  /// The store tells the app about a purchase and keeps it open.
  void deliver(PurchaseDetails purchase) {
    hold(purchase);
    updates.add([purchase]);
  }

  Future<List<OpenPurchase>> readOpen() async {
    if (isOpenListBroken) throw StateError('no store');
    return List.of(open);
  }

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => updates.stream;

  @override
  Future<ProductDetailsResponse> queryProductDetails(Set<String> ids) async {
    loaded.addAll(ids);
    await onQuery?.call();
    return ProductDetailsResponse(
      productDetails: [
        for (final id in ids)
          ProductDetails(
            id: id,
            title: '',
            description: '',
            price: prices[id] ?? '',
            rawPrice: 1,
            currencyCode: 'USD',
          ),
      ],
      notFoundIDs: [],
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    sold.add(purchaseParam);
    return await onBuy?.call(purchaseParam) ?? true;
  }

  @override
  Future<void> restorePurchases({String? applicationUserName}) async {
    if (isRestoreBroken) throw StateError('no store');
    updates.add(owned);
  }

  @override
  Future<BillingResultWrapper> completePurchase(PurchaseDetails p) async {
    if (isCloseBroken) {
      return const BillingResultWrapper(
        responseCode: BillingResponse.networkError,
      );
    }
    closed.add(p.purchaseID);
    open.removeWhere((o) => o.details.purchaseID == p.purchaseID);
    return const BillingResultWrapper(responseCode: BillingResponse.ok);
  }
}

class FakeAuth extends YakiProAuthCubit {
  FakeAuth(this.server);
  final FakeServer server;

  void signIn(String pubkey) {
    currentSigner = FakeSigner(pubkey);
    server.session = pubkey;
    emit(YakiProAuthState(status: YakiProAuthStatus.loggedIn, pubkey: pubkey));
  }

  void signOut() {
    currentSigner = null;
    reset();
  }

  @override
  Future<void> refreshSubscriptionStatus() async {
    if (server.isDown || !state.isLoggedIn) return;
    final data = server.status();
    emit(
      state.copyWith(
        user: YakiProUser(
          id: '',
          pubkey: server.session,
          active: data['active'] as bool,
          plan: data['plan'] as String,
          accessBlocked: data['access_blocked'] as bool,
          lastPaymentMethod: data['last_payment_method'] as String,
        ),
      ),
    );
  }
}

int _time = 1000;

PurchaseDetails purchase(
  String id, {
  String product = pro,
  String? tag = aliceToken,
  bool isUnpaid = false,
  bool isAcknowledged = false,
  PurchaseStatus status = PurchaseStatus.purchased,
  int? at,
}) {
  final time = '${at ?? DateTime.now().millisecondsSinceEpoch + _time++}';
  if (debugMobileStore == MobileStore.apple) {
    return SK2PurchaseDetails(
      productID: product,
      purchaseID: isUnpaid ? null : id,
      transactionDate: time,
      status: isUnpaid ? PurchaseStatus.pending : status,
      appAccountToken: tag?.toUpperCase(),
      verificationData: PurchaseVerificationData(
        localVerificationData: '',
        serverVerificationData: 'receipt-$id',
        source: 'app_store',
      ),
    );
  }
  return GooglePlayPurchaseDetails(
    productID: product,
    purchaseID: id,
    transactionDate: time,
    status: status,
    verificationData: PurchaseVerificationData(
      localVerificationData: '',
      serverVerificationData: 'receipt-$id',
      source: 'google_play',
    ),
    billingClientPurchase: PurchaseWrapper(
      orderId: id,
      packageName: '',
      purchaseTime: 0,
      purchaseToken: 'receipt-$id',
      signature: '',
      products: [product],
      isAutoRenewing: true,
      originalJson: '',
      isAcknowledged: isAcknowledged,
      purchaseState: isUnpaid
          ? PurchaseStateWrapper.pending
          : PurchaseStateWrapper.purchased,
      obfuscatedAccountId: tag,
    ),
  );
}

class World {
  World(MobileStore platform) {
    debugMobileStore = platform;
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    InAppPurchase.instance;
    debugDefaultTargetPlatformOverride = null;
    InAppPurchasePlatform.instance = store;
    yakiProAuthCubit = auth = FakeAuth(server)..signIn(alice);
    subscriptionCubit = SubscriptionCubit(
      fetchStatus: () async => server.isDown ? null : server.status(),
      fetchUsage: () async => null,
    );
    openApp();
  }

  final server = FakeServer();
  final store = FakeStore();
  late final FakeAuth auth;
  int activations = 0;
  int includedServices = 0;

  /// A fresh start of the app: nothing is kept but what the store and the
  /// preferences hold.
  void openApp() {
    storePurchases.stop();
    storePurchases = StorePurchases(
      api: StorePurchaseApi(
        request: server.request,
        renewSession: server.renew,
      ),
      readOpen: store.readOpen,
      readApple: () async =>
          (current: store.currentApple, originalIds: store.appleIds),
      onActivated: () => activations++,
    );
  }

  CheckoutCubit checkout([PricingPlan plan = proPlan]) => CheckoutCubit(
    plan: plan,
    method: CheckoutMethod.iap,
    includedServices: () => includedServices++,
  );

  void dispose() {
    storePurchases.stop();
    storePurchases = StorePurchases();
    debugMobileStore = null;
    currentSigner = null;
  }
}

Matcher isPhase(CheckoutPhase phase) =>
    isA<CheckoutState>().having((s) => s.phase, 'phase', phase);

Matcher isWaitingFor(CheckoutWait wait) => isA<CheckoutState>()
    .having((s) => s.phase, 'phase', CheckoutPhase.waiting)
    .having((s) => s.wait, 'wait', wait);
