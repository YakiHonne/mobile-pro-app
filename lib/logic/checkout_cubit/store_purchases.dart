import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_platform_interface/in_app_purchase_platform_interface.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../repositories/store_purchase_api.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import '../subscribers_cubit/subscribers_cubit.dart';

enum PurchaseOwner { mine, other, unknown }

/// A purchase the store still keeps open: not finished on iOS, not acknowledged
/// on Android.
typedef OpenPurchase = ({PurchaseDetails details, DateTime? expiresAt});

typedef _Buyer = ({String product, String pubkey, int at});

typedef AppleSubscription = ({
  String originalId,
  String? tag,
  DateTime expiresAt,
});

typedef AppleHistory = ({AppleSubscription? current, Set<String> originalIds});

typedef PurchaseHandler = Future<void> Function(List<PurchaseDetails>);

String? purchaseAccountTag(PurchaseDetails purchase) {
  final tag = switch (purchase) {
    SK2PurchaseDetails() => purchase.appAccountToken,
    GooglePlayPurchaseDetails() =>
      purchase.billingClientPurchase.obfuscatedAccountId,
    _ => null,
  };
  return tag == null || tag.isEmpty ? null : tag;
}

/// The Play plugin reports every restored purchase as `restored`, unpaid ones
/// included, so the status alone is not proof of payment.
bool isUnpaidPurchase(PurchaseDetails purchase) =>
    purchase.status == PurchaseStatus.pending ||
    (purchase is GooglePlayPurchaseDetails &&
        purchase.billingClientPurchase.purchaseState !=
            PurchaseStateWrapper.purchased);

StorePurchases storePurchases = StorePurchases();

/// The only listener of the store's purchase stream, and the only place that
/// closes a purchase. Checkout and Restore take over the stream while they are
/// open; the rest of the time it checks open purchases with our server, so a
/// late payment still gets its plan.
class StorePurchases {
  StorePurchases({
    StorePurchaseApi? api,
    Future<List<OpenPurchase>> Function()? readOpen,
    Future<AppleHistory> Function()? readApple,
    String? Function()? accountKey,
    Future<bool> Function()? refreshPlan,
    void Function()? onActivated,
  }) : _api = api ?? StorePurchaseApi(),
       _readOpen = readOpen ?? _readOpenFromStore,
       _readApple = readApple ?? _readAppleFromStore,
       _accountKey = accountKey ?? _signedInAccount,
       _refreshPlan = refreshPlan ?? _refreshPlanState,
       _onActivated = onActivated ?? _announceActivation;

  static const _storeTimeout = Duration(seconds: 15);
  static const _buyersKey = 'iap_buyers';

  @visibleForTesting
  static const retryDelays = [
    Duration(seconds: 20),
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
  ];

  final StorePurchaseApi _api;
  final Future<List<OpenPurchase>> Function() _readOpen;
  final Future<AppleHistory> Function() _readApple;
  final String? Function() _accountKey;

  /// Reports whether the refresh turned a plan on.
  final Future<bool> Function() _refreshPlan;
  final void Function() _onActivated;

  StreamSubscription<List<PurchaseDetails>>? _updates;
  StreamSubscription<String?>? _accounts;
  AppLifecycleListener? _lifecycle;
  Timer? _retry;
  int _retries = 0;
  PurchaseHandler? _foreground;
  Future<void>? _checking;
  bool _isCheckWanted = false;
  bool _isCloseFailed = false;

  static bool get isSupported => isMobileStorePlatform && kIapEnabled;

  static String? _signedInAccount() {
    final state = yakiProAuthCubit.state;
    final pubkey = currentSigner?.getPublicKey();
    return state.isLoggedIn && state.pubkey == pubkey ? pubkey : null;
  }

  // -- Listening --

  /// Runs for the whole life of the app.
  void start() {
    if (!isSupported) return;
    stop();
    try {
      _listen();
    } catch (e) {
      // A phone without a working store must still open the app.
      lg.i('[IAP] store not available: ${e.runtimeType}');
      return;
    }
    _lifecycle = AppLifecycleListener(onResume: checkOpen);
    var known = _accountKey();
    _accounts = yakiProAuthCubit.stream.map((_) => _accountKey()).listen((
      account,
    ) {
      if (account == known) return;
      known = account;
      _stopRetrying();
      if (account != null) unawaited(checkOpen());
    });
    unawaited(checkOpen());
  }

  void stop() {
    _stopRetrying();
    unawaited(_updates?.cancel());
    unawaited(_accounts?.cancel());
    _lifecycle?.dispose();
    _updates = null;
    _accounts = null;
    _lifecycle = null;
  }

  void _listen() {
    _updates ??= InAppPurchase.instance.purchaseStream.listen((purchases) {
      final foreground = _foreground;
      if (foreground != null) {
        unawaited(foreground(purchases));
      } else {
        // The store's own list is read again instead of using the event: it is
        // complete and lets the purchases be checked in order.
        unawaited(checkOpen());
      }
    }, onError: (Object e) => lg.i('[IAP] stream error: ${e.runtimeType}'));
  }

  /// Sends the stream to [handler] until [release].
  void take(PurchaseHandler handler) {
    _foreground = handler;
    _listen();
  }

  void release(PurchaseHandler handler) {
    if (_foreground != handler) return;
    _foreground = null;
    unawaited(checkOpen());
  }

  /// Completes once no background check is running, so a purchase is never
  /// checked twice at the same time.
  Future<void> get idle => _checking ?? Future<void>.value();

  // -- Reading --

  /// Oldest first: the server keeps the last plan it is told about.
  Future<List<OpenPurchase>> readOpen() async {
    final open = await _readOpen().timeout(_storeTimeout);
    return [...open]..sort(
      (a, b) => _purchaseTime(a.details).compareTo(_purchaseTime(b.details)),
    );
  }

  static int _purchaseTime(PurchaseDetails purchase) =>
      int.tryParse(purchase.transactionDate ?? '') ?? 0;

  static Future<List<OpenPurchase>> _readOpenFromStore() async {
    if (mobileStore == MobileStore.apple) {
      return [
        for (final tx in await SK2Transaction.unfinishedTransactions())
          (
            details: SK2PurchaseDetails(
              productID: tx.productId,
              purchaseID: tx.id,
              transactionDate: tx.purchaseDate,
              status: PurchaseStatus.purchased,
              appAccountToken: tx.appAccountToken,
              verificationData: PurchaseVerificationData(
                localVerificationData: '',
                serverVerificationData: tx.receiptData ?? '',
                source: 'app_store',
              ),
            ),
            expiresAt: switch (int.tryParse(tx.expirationDate ?? '')) {
              final ms? => DateTime.fromMillisecondsSinceEpoch(ms),
              null => null,
            },
          ),
      ];
    }
    // The plugin's own queries report a failed one as "no purchases", so the
    // billing client is asked directly.
    final platform =
        InAppPurchasePlatform.instance as InAppPurchaseAndroidPlatform;
    // ignore: invalid_use_of_visible_for_testing_member
    final billing = platform.billingClientManager;
    Future<PurchasesResultWrapper> query() => billing.runWithClientNonRetryable(
      (client) => client.queryPurchases(ProductType.subs),
    );
    var result = await query();
    if (result.billingResult.responseCode ==
        BillingResponse.serviceDisconnected) {
      // One try: the plugin's own reconnect repeats without end.
      await billing.reconnectWithBillingChoiceMode(
        BillingChoiceMode.playBillingOnly,
      );
      result = await query();
    }
    return openAndroidPurchases(result);
  }

  @visibleForTesting
  static List<OpenPurchase> openAndroidPurchases(
    PurchasesResultWrapper result,
  ) {
    final code = result.billingResult.responseCode;
    if (code != BillingResponse.ok) {
      throw InAppPurchaseException(source: 'google_play', code: code.name);
    }
    return [
      for (final purchase in result.purchasesList)
        if (!purchase.isAcknowledged)
          for (final details in GooglePlayPurchaseDetails.fromPurchase(
            purchase,
          ))
            (details: details, expiresAt: null),
    ];
  }

  /// What this Apple ID has or had in this app, finished or not.
  Future<AppleHistory> readApple() => _readApple().timeout(_storeTimeout);

  static Future<AppleHistory> _readAppleFromStore() async {
    AppleSubscription? current;
    final transactions = await SK2Transaction.transactions();
    for (final tx in transactions) {
      final ms = int.tryParse(tx.expirationDate ?? '');
      final isRefunded =
          tx.jsonRepresentation?.contains('"revocationDate"') ?? false;
      if (ms == null || isRefunded) continue;
      final expiresAt = DateTime.fromMillisecondsSinceEpoch(ms);
      if (expiresAt.isBefore(current?.expiresAt ?? DateTime.now())) continue;
      current = (
        originalId: tx.originalId,
        tag: tx.appAccountToken,
        expiresAt: expiresAt,
      );
    }
    return (
      current: current,
      originalIds: {for (final tx in transactions) tx.originalId},
    );
  }

  // -- Who bought it --

  /// Written before the store opens. It names the buyer when the server gave no
  /// account token to send with the purchase.
  Future<void> rememberBuyer(String productId, String pubkey) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _buyersKey,
      _encodeBuyers([
        ..._buyers(prefs),
        (
          product: productId,
          pubkey: pubkey,
          at: DateTime.now().millisecondsSinceEpoch,
        ),
      ]),
    );
  }

  /// Forgets the buyer's last tap when it was cancelled: an earlier one may
  /// still be waiting for its payment. A closed purchase forgets them all.
  Future<void> forgetBuyer(
    String productId,
    String pubkey, {
    bool isLastOnly = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final buyers = _buyers(prefs);
    bool isTheirs(_Buyer b) => b.product == productId && b.pubkey == pubkey;
    if (isLastOnly) {
      final last = buyers.lastIndexWhere(isTheirs);
      if (last >= 0) buyers.removeAt(last);
    } else {
      buyers.removeWhere(isTheirs);
    }
    await prefs.setString(_buyersKey, _encodeBuyers(buyers));
  }

  static String _encodeBuyers(List<_Buyer> buyers) => jsonEncode([
    for (final buyer in buyers) [buyer.product, buyer.pubkey, buyer.at],
  ]);

  static List<_Buyer> _buyers(SharedPreferences prefs) {
    final oldest = DateTime.now()
        .subtract(const Duration(days: 60))
        .millisecondsSinceEpoch;
    try {
      return [
        for (final row in jsonDecode(prefs.getString(_buyersKey) ?? '[]'))
          if (row case [String product, String pubkey, int at] when at > oldest)
            (product: product, pubkey: pubkey, at: at),
      ];
    } catch (_) {
      return [];
    }
  }

  /// The last one who tapped before the purchase was made. A day of slack,
  /// because the phone's clock can be wrong, but only when nobody else tapped.
  static String? _buyerOf(PurchaseDetails purchase, List<_Buyer> all) {
    final time = _purchaseTime(purchase);
    final buyers = [
      for (final buyer in all)
        if (buyer.product == purchase.productID) buyer,
    ]..sort((a, b) => a.at.compareTo(b.at));
    final before = buyers.where((b) => b.at <= time).lastOrNull;
    if (before != null) return before.pubkey;
    if ({for (final b in buyers) b.pubkey}.length != 1) return null;
    final slack = const Duration(days: 1).inMilliseconds;
    return buyers.first.at - slack <= time ? buyers.first.pubkey : null;
  }

  Future<PurchaseOwner> ownerOf(
    PurchaseDetails purchase, {
    required String pubkey,
    StoreAccount? account,
  }) async {
    PurchaseOwner owner(bool isMine) =>
        isMine ? PurchaseOwner.mine : PurchaseOwner.other;

    final tag = purchaseAccountTag(purchase);
    final token = account?.token;
    if (tag != null && token != null) {
      return owner(tag.toLowerCase() == token.toLowerCase());
    }
    final buyer = _buyerOf(
      purchase,
      _buyers(await SharedPreferences.getInstance()),
    );
    return buyer == null ? PurchaseOwner.unknown : owner(buyer == pubkey);
  }

  // -- Checking and closing --

  /// Null when our server did not answer for [pubkey].
  Future<StoreAccount?> account(String pubkey) => _api.account(pubkey);

  /// Whether a purchase has nothing left to give. The slack covers a wrong
  /// clock on the phone.
  static bool isOver(DateTime? expiresAt) =>
      expiresAt != null &&
      DateTime.now().isAfter(expiresAt.add(const Duration(days: 3)));

  /// Asks our server about a paid purchase, and closes it only on a verdict or
  /// when its paid time is over, so it can't block the next purchase for ever.
  Future<IapValidation> settle(
    PurchaseDetails purchase, {
    required StoreAccount account,
    DateTime? expiresAt,
  }) async {
    var verdict = await _api.validate(
      account: account,
      isApple: mobileStore == MobileStore.apple,
      receipt: purchase.verificationData.serverVerificationData,
      productId: purchase.productID,
    );
    if (verdict == IapValidation.noAnswer && isOver(expiresAt)) {
      verdict = IapValidation.refused;
    }
    final isClosing = switch (verdict) {
      IapValidation.valid || IapValidation.otherAccount => true,
      IapValidation.noAnswer => false,
      // Google refunds what stays unacknowledged for 3 days, so a purchase that
      // gives no plan is left to it. Apple refunds nothing, and an unfinished
      // purchase blocks the next one.
      IapValidation.refused ||
      IapValidation.anotherActive => mobileStore == MobileStore.apple,
    };
    if (isClosing && await close(purchase)) {
      await forgetBuyer(purchase.productID, account.pubkey);
    }
    return verdict;
  }

  /// Never throws: a purchase that failed to close stays in the open list and
  /// is checked again. The timeout is needed because the iOS plugin does not
  /// answer when it no longer finds the purchase.
  Future<bool> close(PurchaseDetails purchase) async {
    try {
      final Object? result =
          await (InAppPurchase.instance.completePurchase(purchase)
                  as Future<Object?>)
              .timeout(_storeTimeout);
      if (result is BillingResultWrapper &&
          result.responseCode != BillingResponse.ok) {
        lg.i('[IAP] not acknowledged: ${result.responseCode.name}');
        _isCloseFailed = true;
        return false;
      }
      return true;
    } catch (e) {
      lg.i('[IAP] close failed: ${e.runtimeType}');
      _isCloseFailed = true;
      return false;
    }
  }

  /// Checks the open purchases of the signed-in account.
  Future<void> checkOpen() {
    if (!isSupported) return Future<void>.value();
    _isCheckWanted = true;
    return _checking ??= _runChecks().whenComplete(() {
      _checking = null;
      if (_isCheckWanted && _foreground == null) unawaited(checkOpen());
    });
  }

  Future<void> _runChecks() async {
    while (_isCheckWanted && _foreground == null) {
      _isCheckWanted = false;
      var isDone = false;
      try {
        isDone = await _checkOnce();
      } catch (e) {
        lg.i('[IAP] check failed: ${e.runtimeType}');
      }
      isDone ? _stopRetrying() : _retryLater();
    }
  }

  /// Reports false when something is left to try again.
  Future<bool> _checkOnce() async {
    final pubkey = _accountKey();
    if (pubkey == null) return true;
    bool isStopped() => _foreground != null || _accountKey() != pubkey;

    final open = [
      for (final purchase in await readOpen())
        if (!isUnpaidPurchase(purchase.details)) purchase,
    ];
    if (open.isEmpty || isStopped()) return true;
    final account = await _api.account(pubkey, isBackground: true);
    if (account == null) return false;

    _isCloseFailed = false;
    var isValid = false;
    var isAnswered = true;
    for (final (:details, :expiresAt) in open) {
      if (isStopped()) break;
      final owner = await ownerOf(details, pubkey: pubkey, account: account);
      if (owner != PurchaseOwner.mine) continue;
      final verdict = await settle(
        details,
        account: account,
        expiresAt: expiresAt,
      );
      if (verdict == IapValidation.valid) isValid = true;
      if (verdict == IapValidation.noAnswer) {
        // Checked later on its own, it would replace the plan bought after it.
        isAnswered = false;
        break;
      }
    }
    if (isValid && _accountKey() == pubkey && await _refreshPlan()) {
      _onActivated();
    }
    return isAnswered && !_isCloseFailed;
  }

  void _retryLater() {
    if (_updates == null) return;
    _retry?.cancel();
    final delay = retryDelays[_retries.clamp(0, retryDelays.length - 1)];
    _retries++;
    _retry = Timer(delay, checkOpen);
  }

  void _stopRetrying() {
    _retry?.cancel();
    _retry = null;
    _retries = 0;
  }

  // -- After a late payment --

  static Future<bool> _refreshPlanState() async {
    final before = yakiProAuthCubit.state.user;
    await Future.wait([
      yakiProAuthCubit.refreshSubscriptionStatus(),
      subscriptionCubit.refreshStatus(),
    ]);
    final now = yakiProAuthCubit.state.user;
    return now != null &&
        now.isActivePaidSub &&
        !(before != null && before.isActivePaidSub && before.plan == now.plan);
  }

  static void _announceActivation() {
    publishIncludedServices();
    BotToastUtils.showSuccess(t.pricing_payment_confirmed);
  }
}

/// The plan includes our Blossom server; publishing it to relays must not hold
/// up the success screen.
void publishIncludedServices() {
  unawaited(mediaServersCubit.ensureYakiProBlossomServer());
  unawaited(SubscribersCubit.ensureForcedRelay());
}
