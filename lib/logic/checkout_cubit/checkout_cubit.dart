import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/store_kit_wrappers.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:yaki_pro/logic/subscribers_cubit/subscribers_cubit.dart';

import '../../models/yakipro_pricing_plan_model.dart';
import '../../models/yakipro_subscription_model.dart';
import '../../repositories/http_functions_repository.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';

part 'checkout_state.dart';

enum CheckoutPhase {
  paying,
  handedOff,
  failed,
  success,
  onboarding,

  /// The user backed out (store sheet cancelled, or invoice sheet dismissed
  /// unpaid). The screen pops on this — a cubit can't navigate.
  cancelled,
}

enum CheckoutMethod { iap, stripe, lightning }

/// Backend verdict on a store receipt. Deliberately not collapsed into
/// pass/fail — the restore flow and the checkout screen say different things
/// about each rejection.
enum IapValidation { valid, otherAccount, anotherActive, invalid }

/// Sends a receipt to the backend and finishes the transaction with the store,
/// then reports the verdict. Owns no UI state, so both the checkout flow and
/// the restore flow can share it.
///
/// The transaction is finished either way — an unfinished one blocks every
/// later purchase of the same product, and a rejected receipt is no exception.
Future<IapValidation> validateIapPurchase(PurchaseDetails purchase) async {
  if (!isMobileStorePlatform) return IapValidation.invalid;
  lg.i(
    '[IAP] validating ${purchase.productID} status=${purchase.status.name} '
    'id=${purchase.purchaseID} source=${purchase.verificationData.source} '
    'receipt=${purchase.verificationData.serverVerificationData.length}B',
  );

  var outcome = IapValidation.invalid;
  final validated = await HttpFunctionsRepository.yakiProValidateIap(
    platform: Platform.isIOS ? 'ios' : 'android',
    receipt: purchase.verificationData.serverVerificationData,
    productId: purchase.productID,
    pubkey: currentSigner?.getPublicKey() ?? '',
    onReceiptOwnedByOtherAccount: () => outcome = IapValidation.otherAccount,
    onAnotherSubscriptionActive: () => outcome = IapValidation.anotherActive,
  );
  if (validated != null) {
    outcome = IapValidation.valid;
  }

  await ackIapPurchase(purchase);

  lg.i('[IAP] validated ${purchase.productID} -> ${outcome.name}');
  return outcome;
}

/// Finishes a transaction with the store. Never throws — a failed
/// acknowledgement must not take down the flow that called it.
Future<void> ackIapPurchase(PurchaseDetails purchase) async {
  if (!isMobileStorePlatform) return;
  try {
    await InAppPurchase.instance.completePurchase(purchase);
  } catch (e) {
    lg.i('[IAP] completePurchase error: $e');
  }
}

/// Owns a single plan purchase end to end: the store/Stripe/Lightning call and
/// the phase it settles into. Route-scoped, not global — while it lives it is
/// the sole `purchaseStream` listener, so outcomes are attributed to [plan]
/// directly instead of being guessed from the product id.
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
       _includedServices = includedServices ?? _defaultIncludedServices,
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
    if (method == CheckoutMethod.iap && isMobileStorePlatform && kIapEnabled) {
      _iapSub = InAppPurchase.instance.purchaseStream.listen(
        _handlePurchaseUpdate,
        onError: (_) {
          if (_awaitingTap) _fail(t.pricing_error_store);
        },
      );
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

  StreamSubscription<List<PurchaseDetails>>? _iapSub;
  PurchaseDetails? _androidPurchase;
  Timer? _stuck;

  bool _awaitingTap = false;

  /// A Play plan switch is in flight, so the outgoing plan's purchase is
  /// expected on the stream alongside the new one. Without this, an unrelated
  /// renewal landing mid-checkout is announced as a plan switch.
  bool _switching = false;

  final Set<String> _preTapIds = {};

  Future<void> _snapshotPendingTransactions() async {
    if (!Platform.isIOS) return;
    try {
      final pending = await SKPaymentQueueWrapper().transactions();
      _preTapIds.addAll(pending.map((t) => t.transactionIdentifier).nonNulls);
      lg.i('[IAP] pre-tap queue: ${_preTapIds.length} unfinished');
    } catch (e) {
      lg.i('[IAP] pre-tap queue snapshot FAILED, replays will pass: $e');
    }
  }

  @override
  Future<void> close() async {
    _closing = true;
    ++_generation;
    _stuck?.cancel();
    await _iapSub?.cancel();
    // A batch mid-validation still has a transaction to finish with the store;
    // dropping it here would leave it unfinished and block the next purchase of
    // the same product. `_emit` already no-ops once closed.
    await _processing;
    yakiProAuthCubit.syncPaused = false;
    return super.close();
  }

  void _emit(CheckoutState next) {
    if (next.phase != CheckoutPhase.paying) {
      _stuck?.cancel();
      // The charge is settled — anything arriving now is a replay or a
      // renewal, not this user's tap.
      // ponytail: _succeed() awaits the status refresh before emitting, so the
      // gate stays open for that window. Close it earlier if a replay ever
      // lands inside it.
      _awaitingTap = false;
    }
    if (!isClosed) emit(next);
  }

  void _fail(String message) =>
      _emit(state.copyWith(phase: CheckoutPhase.failed, error: message));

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

  // The plan includes our Blossom server; publishing it to relays must not
  // hold up the success screen.
  static void _defaultIncludedServices() {
    unawaited(mediaServersCubit.ensureYakiProBlossomServer());
    unawaited(SubscribersCubit.ensureForcedRelay());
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
      if (!isClosed &&
          generation == _generation &&
          state.phase == CheckoutPhase.paying) {
        _fail(e.toString());
      }
    }
  }

  void startOnboarding() =>
      _emit(state.copyWith(phase: CheckoutPhase.onboarding));

  // -- IAP --

  Future<void> _startIap() async {
    if (!isMobileStorePlatform || !kIapEnabled) {
      _fail(t.pricing_error_store);
      return;
    }
    await yakiProAuthCubit.refreshSubscriptionStatus();
    if (isClosed) return;

    final response = await InAppPurchase.instance.queryProductDetails({
      plan.iapProductId,
    });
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

    if (activeIap && Platform.isAndroid && _androidPurchase == null) {
      await _recoverAndroidPurchase();
      if (isClosed) return;
      if (_androidPurchase == null) {
        _fail(t.pricing_error_iap_manage_in_other_app);
        return;
      }
    }

    final oldPurchase = _androidPurchase;
    final isAndroidPlanSwitch =
        Platform.isAndroid &&
        oldPurchase != null &&
        oldPurchase.productID != product.id;

    await _snapshotPendingTransactions();
    if (isClosed) return;

    _awaitingTap = true;
    _switching = isAndroidPlanSwitch;
    // ponytail: the paying phase is unpoppable, so a store that never answers
    // traps the user. One timeout, no retry ladder.
    _stuck?.cancel();
    _stuck = Timer(const Duration(seconds: 90), () {
      if (state.phase == CheckoutPhase.paying) {
        _fail(t.pricing_error_store);
      }
    });
    await _buy(
      isAndroidPlanSwitch
          ? GooglePlayPurchaseParam(
              productDetails: product,
              changeSubscriptionParam: ChangeSubscriptionParam(
                oldPurchaseDetails: oldPurchase as GooglePlayPurchaseDetails,
                replacementMode: ReplacementMode.withTimeProration,
              ),
            )
          : PurchaseParam(productDetails: product),
    );
    // Outcome arrives on the stream — stay in `paying`.
  }

  Future<void> _buy(PurchaseParam param) async {
    try {
      // The outcome still arrives on the stream, but a `false` here means the
      // sheet never opened — nothing will ever arrive, so don't wait 90s to
      // find that out.
      if (!await InAppPurchase.instance.buyNonConsumable(
        purchaseParam: param,
      )) {
        lg.i('[IAP] buyNonConsumable returned false for ${plan.iapProductId}');
        _fail(t.pricing_error_store);
      }
    } on PlatformException catch (e) {
      lg.i(e);
      if (e.code != 'storekit_duplicate_product_object') rethrow;
      lg.i('[IAP] duplicate product object for ${plan.iapProductId}, draining');
      await _drainQueueFor(plan.iapProductId);
      if (isClosed) return;
      try {
        if (!await InAppPurchase.instance.buyNonConsumable(
          purchaseParam: param,
        )) {
          lg.i('[IAP] buyNonConsumable returned false after drain');
          _fail(t.pricing_error_store);
        }
      } catch (e) {
        lg.i('[IAP] buy failed after drain: $e');
        _fail(t.pricing_error_store);
      }
    }
  }

  Future<void> _drainQueueFor(String productId) async {
    const settled = {
      SKPaymentTransactionStateWrapper.purchased,
      SKPaymentTransactionStateWrapper.failed,
      SKPaymentTransactionStateWrapper.restored,
    };
    final queue = SKPaymentQueueWrapper();
    final List<SKPaymentTransactionWrapper> pending;
    try {
      pending = await queue.transactions();
    } catch (e) {
      lg.i('[IAP] queue read failed: $e');
      return;
    }

    for (final tx in pending) {
      if (tx.payment.productIdentifier != productId ||
          !settled.contains(tx.transactionState)) {
        continue;
      }
      try {
        await queue.finishTransaction(tx);
        // Snapshotted before the drain — left in, a re-delivery of this id
        // would read as a replay and swallow a purchase the user paid for.
        _preTapIds.remove(tx.transactionIdentifier);
        lg.i('[IAP] finished stale ${tx.transactionIdentifier}');
      } catch (e) {
        lg.i('[IAP] finish ${tx.transactionIdentifier} failed: $e');
      }
    }

    if (pending.isNotEmpty) {
      await Future.delayed(const Duration(seconds: 2));
    }
  }

  /// Asks Play to replay existing purchases so a plan switch can reference
  /// one. `restorePurchases()` resolves before the stream delivers, so poll
  /// briefly for [_handlePurchaseUpdate] to record what arrives.
  Future<void> _recoverAndroidPurchase() async {
    try {
      await InAppPurchase.instance.restorePurchases();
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

  void _handlePurchaseUpdate(List<PurchaseDetails> purchases) {
    _processing = _processing
        .then((_) => _processBatch(purchases))
        .catchError((Object e) => lg.i('[IAP] batch failed: $e'));
  }

  Future<void> _processBatch(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      // Play reports a cancel/error with no purchase attached, so the plugin
      // synthesises a PurchaseDetails with an empty productID. Nothing else
      // arrives without an id, so an empty one belongs to the tap in flight.
      // StoreKit always fills productID, so the leniency stays Android-only.
      final isThisPlan =
          _awaitingTap &&
          (purchase.productID == plan.iapProductId ||
              (Platform.isAndroid && purchase.productID.isEmpty));
      switch (purchase.status) {
        case PurchaseStatus.pending:
          break;

        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          // `purchased` and `restored` carry different guarantees on each
          // store, so each side decides for itself what counts as this user's
          // purchase.
          if (Platform.isIOS) {
            await _handleIosSettled(purchase);
          } else {
            await _handleAndroidSettled(purchase);
          }

        case PurchaseStatus.error:
          // No identity to match on — Apple only fills transactionIdentifier
          // for purchased/restored, so a replayed failure can't be told from a
          // fresh one. Logged so a repro says which path killed the checkout.
          lg.i(
            '[IAP] error ${purchase.productID} awaitingTap=$_awaitingTap '
            'id=${purchase.purchaseID} err=${purchase.error}',
          );
          // Apple/Google require every observed transaction to be finished,
          // even failed ones, or it stays stuck in the queue.
          await ackIapPurchase(purchase);
          if (isThisPlan) _fail(t.pricing_error_store);

        case PurchaseStatus.canceled:
          lg.i(
            '[IAP] canceled ${purchase.productID} awaitingTap=$_awaitingTap '
            'id=${purchase.purchaseID}',
          );
          await ackIapPurchase(purchase);
          if (isThisPlan) {
            _emit(state.copyWith(phase: CheckoutPhase.cancelled));
          }
      }
    }
  }

  /// iOS: the queue replays unfinished transactions unprompted, and a replay
  /// arrives as `purchased` — indistinguishable from a fresh charge except by
  /// identity. Anything already in the queue at tap time, or for a product
  /// this checkout didn't ask for, is noise: acknowledged so the queue drains,
  /// never validated.
  Future<void> _handleIosSettled(PurchaseDetails purchase) async {
    final isReplay =
        purchase.purchaseID != null && _preTapIds.contains(purchase.purchaseID);

    lg.i(
      '[IAP][ios] ${purchase.productID} want=${plan.iapProductId} '
      'status=${purchase.status.name} awaitingTap=$_awaitingTap '
      'id=${purchase.purchaseID} replay=$isReplay '
      'preTap=${_preTapIds.length}',
    );

    // Sent with this checkout's `product_id`, a foreign transaction fails the
    // backend's product check and surfaces as the user's purchase failing.
    if (isReplay || !_awaitingTap || purchase.productID != plan.iapProductId) {
      if (_awaitingTap && !isReplay) {
        lg.i(
          '[IAP][ios] SWALLOWED ${purchase.productID} mid-checkout for '
          '${plan.iapProductId} — wrong product, acknowledged not validated',
        );
      }
      await ackIapPurchase(purchase);
      return;
    }

    // ponytail: a genuine renewal minted mid-checkout isn't in the snapshot
    // and reaches here. Validating a renewal receipt is harmless, so it stays
    // uncaught.
    await _validate(purchase);
  }

  /// Android: Play only pushes what was asked for — the buy itself, or the
  /// explicit `restorePurchases()` in [_recoverAndroidPurchase] — so there are
  /// no unprompted replays to filter and no pre-tap snapshot. Every arrival is
  /// recorded as [_androidPurchase]: a plan switch needs the outgoing
  /// purchase to reference.
  Future<void> _handleAndroidSettled(PurchaseDetails purchase) async {
    final isOtherProduct = purchase.productID != plan.iapProductId;

    if (!_awaitingTap || !isOtherProduct) {
      _androidPurchase = purchase;
    }

    lg.i(
      '[IAP][android] ${purchase.productID} want=${plan.iapProductId} '
      'status=${purchase.status.name} awaitingTap=$_awaitingTap '
      'switching=$_switching id=${purchase.purchaseID}',
    );

    if (!_awaitingTap || isOtherProduct) {
      await ackIapPurchase(purchase);
      // The outgoing plan settling as part of the switch. Its receipt is
      // deliberately not validated — it confirms the plan being left, and the
      // new product's own event is what settles the checkout.
      if (_awaitingTap && _switching) {
        _emit(state.copyWith(notice: t.pricing_iap_switching_plan));
      }
      return;
    }

    await _validate(purchase);
  }

  /// Validates the transaction this checkout was waiting for and settles the
  /// checkout on the verdict. The validation itself lives in
  /// [validateIapPurchase] — only the mapping to checkout state is here.
  Future<void> _validate(PurchaseDetails purchase) async {
    switch (await validateIapPurchase(purchase)) {
      case IapValidation.valid:
        await _succeed();
      case IapValidation.otherAccount:
        _fail(t.pricing_restore_other_account);
      case IapValidation.anotherActive:
        _fail(t.pricing_error_iap_already_active);
      case IapValidation.invalid:
        _fail(t.pricing_error_validation);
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
