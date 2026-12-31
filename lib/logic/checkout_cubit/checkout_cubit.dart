import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models/yakipro_pricing_plan_model.dart';
import '../../models/yakipro_subscription_model.dart';
import '../../repositories/http_functions_repository.dart';
import '../../repositories/store_purchase_api.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import 'store_prices.dart';
import 'store_purchases.dart';

part 'checkout_state.dart';

enum CheckoutPhase {
  paying,

  /// The store payment is not settled yet, and may have been taken. The screen
  /// can be closed: [StorePurchases] carries on.
  waiting,
  handedOff,
  failed,
  success,
  onboarding,

  /// The user backed out (store sheet cancelled, or invoice sheet dismissed
  /// unpaid). The screen pops on this — a cubit can't navigate.
  cancelled,
}

enum CheckoutMethod { iap, stripe, lightning }

enum CheckoutWait {
  /// The store has not said how the payment ended.
  store,

  /// The store reports the payment as pending.
  pending,

  /// Paid, but our server has not confirmed the plan.
  server,
}

/// Owns a single plan purchase end to end: the store/Stripe/Lightning call and
/// the phase it settles into. Route-scoped, not global — while it lives
/// [storePurchases] sends it every store update, so outcomes are attributed to
/// [plan] directly instead of being guessed from the product id.
class CheckoutCubit extends Cubit<CheckoutState> {
  CheckoutCubit({
    required this.plan,
    required this.method,
    PurchaseDetails? activeAndroidPurchase,
    Future<String?> Function(String plan)? stripeLink,
    Future<bool> Function(Uri uri)? stripeLaunch,
    Future<Map<String, dynamic>?> Function()? stripeStatus,
    String? Function()? accountKey,
    Future<void> Function()? stripeRefresh,
    Future<void> Function()? lightningRefresh,
    Future<Map<String, dynamic>?> Function(String address)? lightningFetch,
    Future<String?> Function({
      required String callback,
      required int amountSats,
      required String comment,
    })?
    lightningInvoice,
    Future<Map<String, dynamic>?> Function()? lightningStatus,
    void Function()? includedServices,
    @visibleForTesting this.lightningRetryDelay = const Duration(seconds: 2),
  }) : _lightningStatus =
           lightningStatus ??
           HttpFunctionsRepository.yakiProGetSubscriptionStatus,
       _includedServices = includedServices ?? publishIncludedServices,
       _stripeLink = stripeLink ?? _defaultStripeLink,
       _stripeLaunch = stripeLaunch ?? _defaultStripeLaunch,
       _stripeStatus =
           stripeStatus ?? HttpFunctionsRepository.yakiProGetSubscriptionStatus,
       _accountKey = accountKey ?? _currentAccountKey,
       _stripeRefresh = stripeRefresh ?? _defaultStripeRefresh,
       _lightningRefresh = lightningRefresh ?? _defaultLightningRefresh,
       _lightningFetch = lightningFetch ?? HttpFunctionsRepository.lnurlpFetch,
       _lightningInvoice =
           lightningInvoice ?? HttpFunctionsRepository.lnurlpInvoice,
       _androidPurchase = activeAndroidPurchase,
       super(const CheckoutState()) {
    // Checkout drives its own refreshes; the background resync would emit a
    // pre-purchase user on top of them.
    yakiProAuthCubit.syncPaused = true;
    if (method == CheckoutMethod.iap && StorePurchases.isSupported) {
      storePurchases.take(_handlePurchaseUpdate);
    }
  }

  final PricingPlan plan;
  final CheckoutMethod method;
  final Future<String?> Function(String plan) _stripeLink;
  final Future<bool> Function(Uri uri) _stripeLaunch;
  final Future<Map<String, dynamic>?> Function() _stripeStatus;
  final String? Function() _accountKey;
  final Future<void> Function() _stripeRefresh;
  final Future<void> Function() _lightningRefresh;
  String? _stripeAccount;
  bool _stripeFinishing = false;
  final Future<Map<String, dynamic>?> Function(String address) _lightningFetch;
  final Future<String?> Function({
    required String callback,
    required int amountSats,
    required String comment,
  })
  _lightningInvoice;
  final Future<Map<String, dynamic>?> Function() _lightningStatus;
  final void Function() _includedServices;
  final Duration lightningRetryDelay;

  static Future<String?> _defaultStripeLink(String plan) =>
      HttpFunctionsRepository.yakiProGetSubscriptionLink(plan: plan);

  static Future<bool> _defaultStripeLaunch(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  static String? _currentAccountKey() =>
      currentSigner?.canSign() == true ? currentSigner?.getPublicKey() : null;

  static Future<void> _defaultStripeRefresh() =>
      yakiProAuthCubit.syncUser(force: true);

  static Future<void> _defaultLightningRefresh() async {
    await Future.wait([
      yakiProAuthCubit.refreshSubscriptionStatus(),
      subscriptionCubit.refreshStatus(),
    ]);
  }

  /// Covers the LNURL metadata and invoice requests together.
  @visibleForTesting
  static const lightningSetupTimeout = Duration(seconds: 40);

  @visibleForTesting
  static const lightningStatusTimeout = Duration(seconds: 8);

  @visibleForTesting
  static const storeTimeout = Duration(seconds: 90);

  @visibleForTesting
  static const recheckDelay = Duration(seconds: 20);

  PurchaseDetails? _androidPurchase;
  Timer? _stuck;
  Timer? _recheckTimer;

  bool _awaitingTap = false;

  /// A Play plan switch is in flight, so the outgoing plan's purchase is
  /// expected on the stream alongside the new one. Without this, an unrelated
  /// renewal landing mid-checkout is announced as a plan switch.
  bool _switching = false;

  /// What the store kept open before the tap. iOS sends those again as
  /// `purchased`, and only the id tells them from a fresh charge.
  final Set<String> _preTapIds = {};

  @override
  Future<void> close() async {
    _closing = true;
    ++_generation;
    _stuck?.cancel();
    _recheckTimer?.cancel();
    // A purchase being checked is finished here; whatever is still open is then
    // picked up by [storePurchases].
    await _processing;
    if (method == CheckoutMethod.iap) {
      storePurchases.release(_handlePurchaseUpdate);
    }
    yakiProAuthCubit.syncPaused = false;
    return super.close();
  }

  void _emit(CheckoutState next) {
    final isWaiting = next.phase == CheckoutPhase.waiting;
    if (next.phase != CheckoutPhase.paying) {
      _stuck?.cancel();
      // The charge is settled — anything arriving now is a replay or a
      // renewal, not this user's tap.
      // ponytail: _succeed() awaits the status refresh before emitting, so the
      // gate stays open for that window. Close it earlier if a replay ever
      // lands inside it.
      if (!isWaiting || next.wait == CheckoutWait.server) _awaitingTap = false;
    }
    if (!isWaiting) {
      _recheckTimer?.cancel();
      _recheckTimer = null;
    }
    if (!isClosed) emit(next);
  }

  void _fail(String message) =>
      _emit(state.copyWith(phase: CheckoutPhase.failed, error: message));

  /// Leaves the outcome open and keeps looking for it.
  void _wait(CheckoutWait wait) {
    if (isClosed || _closing) return;
    _emit(state.copyWith(phase: CheckoutPhase.waiting, wait: wait));
    _recheckTimer ??= Timer.periodic(recheckDelay, (_) {
      if (!_isRechecking) unawaited(_enqueue(_recheck));
    });
  }

  Future<void> _succeed() async {
    // Both caches: the auth cubit's user drives the checkout screen, while
    // `usage_limit.dart` gates on subscriptionCubit's own copy.
    await Future.wait([
      yakiProAuthCubit.refreshSubscriptionStatus(),
      subscriptionCubit.refreshStatus(),
    ]);
    _includedServices();
    _emit(state.copyWith(phase: CheckoutPhase.success));
  }

  Future<void> start() async {
    final generation = ++_generation;
    _emit(
      state.copyWith(
        phase: CheckoutPhase.paying,
        error: '',
        notice: '',
        clearInvoice: true,
      ),
    );
    try {
      switch (method) {
        case CheckoutMethod.iap:
          await _startIap();
        case CheckoutMethod.stripe:
          await _startStripe();
        case CheckoutMethod.lightning:
          await _startLightning(generation);
      }
    } catch (e) {
      if (method == CheckoutMethod.iap && _awaitingTap && !isClosed) {
        lg.i('[IAP] purchase call failed: ${e.runtimeType}');
        await _enqueue(_failUnlessPaid);
        return;
      }
      if (!isClosed &&
          generation == _generation &&
          (state.phase == CheckoutPhase.paying || _isWaitingForStore)) {
        _fail(e.toString());
      }
    }
  }

  void startOnboarding() =>
      _emit(state.copyWith(phase: CheckoutPhase.onboarding));

  // -- IAP --

  /// The account that started this checkout.
  String _buyer = '';

  bool get _isWaitingForStore =>
      state.phase == CheckoutPhase.waiting && state.wait == CheckoutWait.store;

  Future<void> _startIap() async {
    _buyer = _accountKey() ?? '';
    if (!StorePurchases.isSupported || _buyer.isEmpty) {
      _fail(t.pricing_error_store);
      return;
    }
    if (!await _settleOpenPurchases() || isClosed) return;

    // Without our server a payment could not be turned into a plan.
    final account = await storePurchases.account(_buyer);
    if (isClosed) return;
    if (account == null) {
      _fail(t.pricing_error_server_down);
      return;
    }

    await yakiProAuthCubit.refreshSubscriptionStatus();
    if (isClosed) return;

    final response = await _queryProduct(plan.iapProductId);
    if (isClosed) return;
    final product = response.productDetails.firstOrNull;
    if (product == null) {
      lg.i(
        '[IAP] no product for ${plan.iapProductId} — '
        'error=${response.error?.code}/${response.error?.message} '
        'notFound=${response.notFoundIDs} '
        'returned=${response.productDetails.length}',
      );
      _fail(t.pricing_error_product_unavailable);
      return;
    }
    _emit(state.copyWith(storePrice: storePriceOf(product)));

    final user = yakiProAuthCubit.state.user;
    if (user != null && user.active && user.lastPaymentMethod == 'stripe') {
      _fail(t.pricing_error_stripe_active);
      return;
    }

    if (user != null && user.isActivePaidSub && user.plan == plan.plan) {
      _fail(t.pricing_error_iap_already_active);
      return;
    }

    // `active`, not `isActivePaidSub` — a Play free trial still has a real
    // purchase token, so a same-rail trial must take the plan-switch path.
    final activeIap =
        user != null && user.active && user.lastPaymentMethod == 'iap';

    if (activeIap && _isAndroid && _androidPurchase == null) {
      await _recoverAndroidPurchase();
      if (isClosed) return;
      if (_androidPurchase == null) {
        _fail(t.pricing_error_iap_manage_in_other_app);
        return;
      }
    }

    final current = _androidPurchase;
    final replaced =
        _isAndroid &&
            current is GooglePlayPurchaseDetails &&
            current.productID != product.id
        ? current
        : null;
    if (replaced != null && !await _canReplace(replaced, account)) return;
    if (!_isAndroid && !await _canSellOnApple(account)) return;
    if (isClosed) return;
    if (_accountKey() != _buyer) {
      _fail(t.pricing_error_store);
      return;
    }
    await storePurchases.rememberBuyer(product.id, _buyer);
    if (isClosed) return;

    _awaitingTap = true;
    _switching = replaced != null;
    // The paying phase is unpoppable, so a store that never answers would trap
    // the user. The payment may still have been taken.
    _stuck?.cancel();
    _stuck = Timer(storeTimeout, () {
      if (state.phase == CheckoutPhase.paying) _wait(CheckoutWait.store);
    });
    await _buy(_purchaseParam(product, account, replaced));
    // Outcome arrives on the stream — stay in `paying`.
  }

  bool get _isAndroid => mobileStore == MobileStore.google;

  /// The paying screen can't be left, so the store must not keep it waiting.
  static Future<ProductDetailsResponse> _queryProduct(String id) =>
      InAppPurchase.instance
          .queryProductDetails({id})
          .timeout(
            const Duration(seconds: 20),
            onTimeout: () => ProductDetailsResponse(
              productDetails: const [],
              notFoundIDs: [id],
            ),
          );

  static PurchaseParam _purchaseParam(
    ProductDetails product,
    StoreAccount account,
    GooglePlayPurchaseDetails? replaced,
  ) {
    if (replaced == null) {
      return PurchaseParam(
        productDetails: product,
        applicationUserName: account.token,
      );
    }
    return GooglePlayPurchaseParam(
      productDetails: product,
      // Same rule as YakiHonne: a plan bought without a token is switched
      // without one.
      applicationUserName: purchaseAccountTag(replaced) == null
          ? null
          : account.token,
      changeSubscriptionParam: ChangeSubscriptionParam(
        oldPurchaseDetails: replaced,
        replacementMode: ReplacementMode.withTimeProration,
      ),
    );
  }

  /// A switch ends the old store subscription, so it must belong to this
  /// account. Play also refuses it until the old plan's details are loaded.
  Future<bool> _canReplace(
    GooglePlayPurchaseDetails old,
    StoreAccount account,
  ) async {
    final owner = await storePurchases.ownerOf(
      old,
      pubkey: _buyer,
      account: account,
    );
    final isOthers = switch (owner) {
      PurchaseOwner.mine => false,
      PurchaseOwner.other => true,
      PurchaseOwner.unknown =>
        account.androidToken.isEmpty
            ? account.appleId?.isNotEmpty ?? false
            : account.androidToken !=
                  old.verificationData.serverVerificationData,
    };
    if (isOthers) {
      _fail(t.pricing_restore_other_account);
      return false;
    }
    final details = await _queryProduct(old.productID);
    if (details.productDetails.any((p) => p.id == old.productID)) return true;
    lg.i('[IAP] no details for the plan being replaced, ${old.productID}');
    _fail(t.pricing_error_store);
    return false;
  }

  Future<void> _buy(PurchaseParam param, {bool isRetry = false}) async {
    try {
      // The outcome still arrives on the stream, but a `false` here means the
      // sheet never opened — nothing will ever arrive, so don't wait 90s to
      // find that out.
      if (!await InAppPurchase.instance.buyNonConsumable(
        purchaseParam: param,
      )) {
        lg.i('[IAP] buyNonConsumable returned false for ${plan.iapProductId}');
        await _enqueue(_failUnlessPaid);
      }
    } on PlatformException catch (e) {
      if (e.code != 'storekit_duplicate_product_object') rethrow;
      // The store holds an unfinished purchase of this plan, possibly paid.
      lg.i('[IAP] unfinished purchase of ${plan.iapProductId}');
      if (isRetry) {
        _fail(t.pricing_error_validation);
      } else if (await _settleOpenPurchases() && !isClosed) {
        await _buy(param, isRetry: true);
      }
    }
  }

  /// Play also reports an error when the payment went through or the plan is
  /// already owned, so "not charged" is said only once nothing is found.
  Future<void> _failUnlessPaid() async {
    if (!_awaitingTap) return;
    try {
      if (!await _settleOpenPurchases(isSelling: false)) return;
    } catch (_) {
      _wait(CheckoutWait.store);
      return;
    }
    _fail(t.pricing_error_store);
  }

  /// Apple refunds nothing by itself, so a purchase our server would refuse
  /// must not be sold. Reports whether it may be.
  Future<bool> _canSellOnApple(StoreAccount account) async {
    final AppleHistory apple;
    try {
      apple = await storePurchases.readApple();
    } catch (e) {
      lg.i('[IAP] Apple purchases not read: ${e.runtimeType}');
      _fail(t.pricing_error_store);
      return false;
    }
    final error = _appleSaleError(apple, account);
    if (error != null) _fail(error);
    return error == null;
  }

  static String? _appleSaleError(AppleHistory apple, StoreAccount account) {
    final current = apple.current;
    final appleId = account.appleId;
    final hasAppleId = appleId != null && appleId.isNotEmpty;

    if (current != null && appleId != current.originalId) {
      final tag = current.tag?.toLowerCase();
      final token = account.token?.toLowerCase();
      final isMine = tag != null && tag == token;
      if (!isMine && tag != null && token != null) {
        return t.pricing_restore_other_account;
      }
      if (!isMine && appleId != null) return t.pricing_error_validation;
    }

    // An active plan tied to a subscription this Apple ID never had here.
    final user = yakiProAuthCubit.state.user;
    if (user == null || !user.active) return null;
    if (hasAppleId && apple.originalIds.contains(appleId)) return null;
    if (user.lastPaymentMethod == 'iap' && (current == null || hasAppleId)) {
      return t.pricing_error_iap_manage_in_other_app;
    }
    return hasAppleId ? t.pricing_error_other_active : null;
  }

  /// Settles what the store still keeps open before anything is sold, so a
  /// payment our server missed gives its plan instead of a second charge.
  /// Reports whether the checkout may go on; if not, its state says why.
  ///
  /// Throws when the store can't be read and [isSelling] is false.
  Future<bool> _settleOpenPurchases({bool isSelling = true}) async {
    await storePurchases.idle;
    final List<OpenPurchase> open;
    try {
      open = await storePurchases.readOpen();
    } catch (e) {
      lg.i('[IAP] open purchases not read: ${e.runtimeType}');
      if (!isSelling) rethrow;
      _fail(t.pricing_error_store);
      return false;
    }
    _preTapIds
      ..clear()
      ..addAll(open.map((p) => p.details.purchaseID).nonNulls);
    if (open.isEmpty) return true;

    final account = await storePurchases.account(_buyer);
    for (final (:details, :expiresAt) in open) {
      if (isClosed) return false;
      final isThisPlan = details.productID == plan.iapProductId;
      final owner = await storePurchases.ownerOf(
        details,
        pubkey: _buyer,
        account: account,
      );
      if (isUnpaidPurchase(details)) {
        if (!isThisPlan) continue;
        owner == PurchaseOwner.other
            ? _fail(t.pricing_restore_other_account)
            : _wait(CheckoutWait.pending);
        return false;
      }
      // Without our server's answer, a tag can't be told to be another's.
      final isUntold = account == null && purchaseAccountTag(details) != null;
      if (owner == PurchaseOwner.unknown && !isThisPlan && !isUntold) continue;
      if (StorePurchases.isOver(expiresAt) &&
          (account == null || owner == PurchaseOwner.other)) {
        await storePurchases.close(details);
        continue;
      }
      if (owner == PurchaseOwner.other) {
        _fail(t.pricing_restore_other_account);
        return false;
      }
      if (account == null) {
        _wait(CheckoutWait.server);
        return false;
      }
      final verdict = await storePurchases.settle(
        details,
        account: account,
        expiresAt: expiresAt,
      );
      final canGoOn = switch (verdict) {
        IapValidation.valid || IapValidation.anotherActive => !isThisPlan,
        IapValidation.otherAccount => !isThisPlan,
        IapValidation.noAnswer => false,
        // Google keeps a refused purchase until it refunds it.
        IapValidation.refused => !isThisPlan || (isSelling && !_isAndroid),
      };
      if (!canGoOn) {
        await _applyVerdict(verdict);
        return false;
      }
    }
    return true;
  }

  Future<void> _applyVerdict(IapValidation verdict) async {
    switch (verdict) {
      case IapValidation.valid:
        await _succeed();
      case IapValidation.otherAccount:
        _fail(t.pricing_restore_other_account);
      case IapValidation.anotherActive:
        _fail(t.pricing_error_iap_already_active);
      case IapValidation.refused:
        _fail(t.pricing_error_validation);
      case IapValidation.noAnswer:
        _wait(CheckoutWait.server);
    }
  }

  // -- Waiting --

  bool _isRechecking = false;

  /// The user asks for the check that also runs by itself.
  Future<void> checkAgain() async {
    if (state.phase != CheckoutPhase.waiting || _isRechecking) return;
    _emit(state.copyWith(phase: CheckoutPhase.paying));
    await _enqueue(_recheck);
    if (state.phase == CheckoutPhase.paying) _wait(state.wait);
  }

  /// Never sells: it only looks at what the store holds and at our server.
  Future<void> _recheck() async {
    if (_closing) return;
    _isRechecking = true;
    try {
      if (!await _settleOpenPurchases(isSelling: false) || _closing) return;
      if (state.wait != CheckoutWait.server) return;
      await yakiProAuthCubit.refreshSubscriptionStatus();
      final user = yakiProAuthCubit.state.user;
      if (user != null && user.isActivePaidSub && user.plan == plan.plan) {
        await _succeed();
      }
    } finally {
      _isRechecking = false;
    }
  }

  /// Asks Play to replay existing purchases so a plan switch can reference
  /// one. `restorePurchases()` resolves before the stream delivers, so poll
  /// briefly for [_handlePurchaseUpdate] to record what arrives.
  Future<void> _recoverAndroidPurchase() async {
    try {
      await InAppPurchase.instance.restorePurchases().timeout(
        const Duration(seconds: 20),
      );
    } catch (e) {
      lg.i('[IAP] restorePurchases during plan switch failed: $e');
      return;
    }
    for (var i = 0; i < 20 && _androidPurchase == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  /// Tail of the transaction-processing chain. The stream can deliver a second
  /// batch while the first is still awaiting the backend, and both mutate the
  /// same checkout state — so batches are queued behind each other rather than
  /// validated concurrently.
  Future<void> _processing = Future<void>.value();

  Future<void> _enqueue(Future<void> Function() job) =>
      _processing = _processing
          .then((_) => job())
          .catchError((Object e) => lg.i('[IAP] job failed: ${e.runtimeType}'));

  Future<void> _handlePurchaseUpdate(List<PurchaseDetails> purchases) =>
      _enqueue(() async {
        for (final purchase in purchases) {
          await _handlePurchase(purchase);
        }
      });

  /// Only the purchase this checkout asked for is checked here. Anything else
  /// stays open for [storePurchases], which knows whose it is.
  Future<void> _handlePurchase(PurchaseDetails purchase) async {
    // Play reports a cancel/error with no purchase attached, so the plugin
    // synthesises a PurchaseDetails with an empty productID. Nothing else
    // arrives without an id, so an empty one belongs to the tap in flight.
    // StoreKit always fills productID, so the leniency stays Android-only.
    final isThisPlan =
        _awaitingTap &&
        (purchase.productID == plan.iapProductId ||
            (_isAndroid && purchase.productID.isEmpty));
    lg.i(
      '[IAP] ${purchase.productID} want=${plan.iapProductId} '
      'status=${purchase.status.name} awaitingTap=$_awaitingTap '
      'switching=$_switching',
    );
    switch (purchase.status) {
      case PurchaseStatus.error:
        if (isThisPlan) await _failUnlessPaid();

      case PurchaseStatus.canceled:
        if (!isThisPlan) return;
        _emit(state.copyWith(phase: CheckoutPhase.cancelled));
        await storePurchases.forgetBuyer(
          plan.iapProductId,
          _buyer,
          isLastOnly: true,
        );

      case PurchaseStatus.pending:
      case PurchaseStatus.purchased:
      case PurchaseStatus.restored:
        if (isUnpaidPurchase(purchase)) {
          if (isThisPlan) _wait(CheckoutWait.pending);
          return;
        }
        if (_isAndroid) _recordAndroidPurchase(purchase);
        if (!_awaitingTap || purchase.productID != plan.iapProductId) return;
        if (!_isAndroid && _preTapIds.contains(purchase.purchaseID)) return;
        await _validate(purchase);
    }
  }

  /// A plan switch needs the outgoing purchase to reference. Once the store is
  /// open, an unrelated renewal must not become that reference.
  void _recordAndroidPurchase(PurchaseDetails purchase) {
    final isOtherProduct = purchase.productID != plan.iapProductId;
    if (purchase.productID.isNotEmpty && (!_awaitingTap || !isOtherProduct)) {
      _androidPurchase = purchase;
    }
    // The outgoing plan settling as part of the switch: the new product's own
    // event is what settles the checkout.
    if (_awaitingTap && isOtherProduct && _switching) {
      _emit(state.copyWith(notice: t.pricing_iap_switching_plan));
    }
  }

  Future<void> _validate(PurchaseDetails purchase) async {
    // The store has answered; what follows has its own time limits.
    _stuck?.cancel();
    final account = await storePurchases.account(_buyer);
    final owner = await storePurchases.ownerOf(
      purchase,
      pubkey: _buyer,
      account: account,
    );
    if (owner == PurchaseOwner.other) {
      _fail(t.pricing_restore_other_account);
    } else if (account == null) {
      _wait(CheckoutWait.server);
    } else {
      await _applyVerdict(
        await storePurchases.settle(purchase, account: account),
      );
    }
  }

  // -- Stripe --

  Future<void> _startStripe() async {
    final account = isDesktopPlatform ? _accountKey() : null;
    bool sameAccount() =>
        account != null && account.isNotEmpty && _accountKey() == account;
    if (isDesktopPlatform) {
      if (!sameAccount()) {
        _fail(t.pricing_error_checkout);
        return;
      }
      final status = await _stripeStatus();
      if (isClosed) return;
      if (!sameAccount() ||
          status == null ||
          status['active'] is! bool ||
          (status['active'] == true &&
              status['last_payment_method'] is! String)) {
        _fail(t.pricing_error_checkout);
        return;
      }
      if (status['active'] == true &&
          (status['last_payment_method'] == 'iap' ||
              status['last_payment_method'] == 'stripe')) {
        _fail(t.pricing_error_other_active);
        return;
      }
    }
    final url = await _stripeLink(plan.plan);
    if (isClosed) return;
    if (url == null || (isDesktopPlatform && !sameAccount())) {
      _fail(t.pricing_error_checkout);
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        !await _stripeLaunch(uri)) {
      _fail(t.pricing_error_checkout);
      return;
    }
    if (isClosed) return;
    if (isDesktopPlatform && !sameAccount()) {
      _fail(t.pricing_error_checkout);
      return;
    }
    _stripeAccount = account;
    // Stripe is fire-and-forget — payment completes in the browser and the
    // webhook flips the subscription, so there's nothing here to wait on.
    // Terminal state with an exit rather than a spinner that never resolves.
    _emit(state.copyWith(phase: CheckoutPhase.handedOff));
  }

  /// Refresh on the user's return; this does not itself confirm payment.
  Future<void> finishStripeHandoff() async {
    if (isClosed ||
        _stripeFinishing ||
        state.phase != CheckoutPhase.handedOff) {
      return;
    }
    if (isDesktopPlatform &&
        (_stripeAccount == null || _stripeAccount != _accountKey())) {
      return;
    }
    _stripeFinishing = true;
    try {
      yakiProAuthCubit.syncPaused = false;
      await _stripeRefresh();
    } finally {
      _stripeFinishing = false;
    }
  }

  // -- Lightning --

  int _generation = 0;
  bool _closing = false;

  Future<void> _startLightning(int generation) async {
    pubkey = _accountKey() ?? '';
    if (pubkey.isEmpty) {
      _fail(t.pricing_error_ln_fetch);
      return;
    }
    // Lightning pays an external LNURL address — nothing server-side can block
    // the sats. Warn before a still-renewing subscription is paid for twice.
    final user = yakiProAuthCubit.state.user;
    if (user != null &&
        user.active &&
        (user.lastPaymentMethod == 'stripe' ||
            user.lastPaymentMethod == 'iap')) {
      _fail(t.pricing_error_other_active);
      return;
    }

    final lnAddr = dotenv.env['YAKIPRO_LIGHTNING_ADDR'] ?? '';
    if (lnAddr.isEmpty) {
      _fail(t.pricing_error_ln_not_configured);
      return;
    }

    _statusBefore = null;
    _isDismissed = false;
    final statusBefore = _readStatusBefore();

    // The paying phase is unpoppable; a stalled LNURL host must not trap the
    // user. Cancelled once the invoice is handed to the sheet.
    _stuck?.cancel();
    _stuck = Timer(CheckoutCubit.lightningSetupTimeout, () {
      if (generation == _generation && state.phase == CheckoutPhase.paying) {
        _fail(t.pricing_error_ln_fetch);
      }
    });

    final lnurlp = await _lightningFetch(lnAddr);
    if (isClosed) return;
    if (generation != _generation || state.phase != CheckoutPhase.paying) {
      return;
    }
    if (!_sameLightningAccount) {
      _fail(t.pricing_error_ln_fetch);
      return;
    }
    final callback = lnurlp?['callback'] as String?;
    final callbackUri = callback == null ? null : Uri.tryParse(callback);
    if (callbackUri == null ||
        callbackUri.scheme != 'https' ||
        callbackUri.host.isEmpty) {
      _fail(
        lnurlp == null ? t.pricing_error_ln_fetch : t.pricing_error_ln_invalid,
      );
      return;
    }

    final invoice = await _lightningInvoice(
      callback: callbackUri.toString(),
      amountSats: plan.satsRaw,
      comment: jsonEncode({'plan': plan.plan, 'pubkey': pubkey}),
    );
    if (isClosed) return;
    if (generation != _generation || state.phase != CheckoutPhase.paying) {
      return;
    }
    if (!_sameLightningAccount) {
      _fail(t.pricing_error_ln_invoice);
      return;
    }
    if (invoice == null || invoice.trim().isEmpty) {
      _fail(t.pricing_error_ln_invoice);
      return;
    }
    _stuck?.cancel();
    // Taken before the invoice is shown: read later, it could already include
    // the payment.
    final before = await statusBefore;
    if (isClosed ||
        generation != _generation ||
        state.phase != CheckoutPhase.paying) {
      return;
    }
    if (!_sameLightningAccount) {
      _fail(t.pricing_error_ln_invoice);
      return;
    }
    _statusBefore = before;
    // The screen listens for this and opens the invoice sheet.
    _emit(state.copyWith(invoice: invoice));
  }

  String pubkey = '';
  bool get _sameLightningAccount =>
      pubkey.isNotEmpty && pubkey == _accountKey();

  bool get isLightningSessionCurrent =>
      !isClosed &&
      !_closing &&
      method == CheckoutMethod.lightning &&
      state.phase == CheckoutPhase.paying &&
      _sameLightningAccount;

  /// Clears the pending invoice once the screen has opened the sheet for it —
  /// otherwise a later phase change re-triggers the listener and reopens it.
  void invoiceShown() => _emit(state.copyWith(clearInvoice: true));

  /// About a minute with the default delay.
  static const _lightningStatusTries = 30;

  /// How many more reads follow once the invoice is closed.
  static const _lightningClosedTries = 3;
  YakiProSubscriptionStatus? _statusBefore;
  bool _isConfirming = false;
  bool _isDismissed = false;

  Future<YakiProSubscriptionStatus?> _readLightningStatus() async {
    try {
      final data = await _lightningStatus();
      // Without the flag, an active plan would read as inactive before paying.
      if (data == null || data['active'] is! bool) return null;
      return YakiProSubscriptionStatus.fromJson(data);
    } catch (_) {
      return null;
    }
  }

  Future<YakiProSubscriptionStatus?> _readStatusBefore() async {
    Future<YakiProSubscriptionStatus?> read() async =>
        await _readLightningStatus() ?? await _readLightningStatus();
    return read().timeout(lightningStatusTimeout, onTimeout: () => null);
  }

  bool _hasJustPaid(
    YakiProSubscriptionStatus before,
    YakiProSubscriptionStatus now,
  ) =>
      now.active &&
      now.plan == plan.plan &&
      now.lastPaymentMethod == 'lightning' &&
      (!before.active ||
          before.plan != now.plan ||
          before.lastPaymentMethod != now.lastPaymentMethod ||
          now.lastSubscription > before.lastSubscription ||
          now.nextSubscription > before.nextSubscription);

  Future<bool> _confirmLightning(bool Function() isLive) async {
    final before = _statusBefore;
    if (before == null) return false;
    // The event can arrive before the server has updated the subscription.
    var closedReads = 0;
    for (var i = 0; i < _lightningStatusTries; i++) {
      if (_isDismissed && closedReads++ >= _lightningClosedTries) return false;
      if (i > 0) await Future<void>.delayed(lightningRetryDelay);
      if (!isLive()) return false;
      final now = await _readLightningStatus();
      if (!isLive()) return false;
      if (now != null && _hasJustPaid(before, now)) return true;
    }
    return false;
  }

  /// Account-scoped events cannot prove which invoice was paid, and a payment
  /// made in another app can drop the connection, so both only start a check:
  /// success needs the server to report that this plan was just paid with
  /// Lightning.
  Future<void> lightningPaymentHint() async {
    if (!isLightningSessionCurrent || _isConfirming) return;
    final generation = _generation;
    bool isLive() => generation == _generation && isLightningSessionCurrent;
    _isConfirming = true;
    var isPaid = false;
    try {
      isPaid = await _confirmLightning(isLive);
      if (isLive()) await _lightningRefresh();
    } catch (_) {
      // The status can be checked later.
    } finally {
      _isConfirming = false;
    }
    if (isPaid && isLive()) {
      _includedServices();
      _emit(state.copyWith(phase: CheckoutPhase.success));
    } else if (_isDismissed && generation == _generation) {
      lightningDismissed();
    }
  }

  void lightningDismissed() {
    // Closing the invoice while its payment is being checked must not lose the
    // success screen.
    if (_isConfirming) {
      _isDismissed = true;
      return;
    }
    if (!isClosed &&
        method == CheckoutMethod.lightning &&
        state.phase == CheckoutPhase.paying) {
      ++_generation;
      _emit(state.copyWith(phase: CheckoutPhase.cancelled, clearInvoice: true));
    }
  }
}
