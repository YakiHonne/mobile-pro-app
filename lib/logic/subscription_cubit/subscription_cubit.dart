import 'dart:async';

import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../models/points_system_models.dart';
import '../../models/yakipro_subscription_model.dart';
import '../../repositories/http_functions_repository.dart';
import '../../repositories/store_purchase_api.dart';
import '../../utils/utils.dart';
import '../checkout_cubit/store_purchases.dart';

part 'subscription_state.dart';

/// Outcome of a restore, which has more than two endings: the caller picks the
/// message. [alreadyActive] means the account is entitled even though this
/// app's store queue turned up nothing (bought in the companion app).
enum RestoreOutcome {
  restored,
  alreadyActive,
  ownedByOtherAccount,

  /// A purchase exists, but its payment is not finished in the store.
  pending,
  nothingFound,

  /// Our server did not answer, so it is not known what there is to restore.
  checkFailed,
  failed,
  busy,
}

/// Why a redeem code cannot be requested right now. The caller picks the
/// message.
enum CodeRequestBlock { notLoggedIn, insufficientPoints, limitReached }

class SubscriptionCubit extends Cubit<SubscriptionState> {
  SubscriptionCubit({
    String? Function()? accountKey,
    String? Function()? signerPubkey,
    Future<Map<String, dynamic>?> Function()? fetchStatus,
    Future<YakiProUsageData?> Function()? fetchUsage,
    Future<bool> Function()? cancel,
    Future<bool> Function()? resume,
    Future<bool> Function(String, String)? change,
    Future<bool> Function()? cancelChange,
    Future<String?> Function()? portal,
    Future<bool> Function()? refreshAccess,
  }) : _refreshAccess = refreshAccess ?? _defaultRefreshAccess,
       _accountKey =
           accountKey ?? signerPubkey ?? (() => currentSigner?.getPublicKey()),
       _fetchStatus =
           fetchStatus ?? HttpFunctionsRepository.yakiProGetSubscriptionStatus,
       _fetchUsage = fetchUsage ?? HttpFunctionsRepository.yakiProGetUsage,
       _cancel = cancel ?? HttpFunctionsRepository.yakiProCancelSubscription,
       _resume = resume ?? HttpFunctionsRepository.yakiProResumeSubscription,
       _change =
           change ??
           ((plan, price) => HttpFunctionsRepository.yakiProChangeSubscription(
             newPlan: plan,
             newPriceId: price,
           )),
       _cancelChange =
           cancelChange ?? HttpFunctionsRepository.yakiProCancelPendingChange,
       _portal = portal ?? HttpFunctionsRepository.yakiProGetBillingPortal,
       super(const SubscriptionState());

  final String? Function() _accountKey;
  final Future<Map<String, dynamic>?> Function() _fetchStatus;
  final Future<YakiProUsageData?> Function() _fetchUsage;
  final Future<bool> Function() _cancel, _resume, _cancelChange;
  final Future<bool> Function(String, String) _change;
  final Future<String?> Function() _portal;
  final Future<bool> Function() _refreshAccess;

  /// Bumped by [reset]. A response that finished after the account changed
  /// carries the previous account's data and is dropped.
  int _generation = 0;

  @override
  void emit(SubscriptionState state) {
    if (!isClosed) super.emit(state);
  }

  /// Captures the account a request is made for; the returned check reports
  /// whether the cubit still belongs to it.
  bool Function() _requestScope() {
    final generation = _generation;
    final pubkey = _accountKey();
    return () =>
        !isClosed && generation == _generation && pubkey == _accountKey();
  }

  bool _current(String? account, int generation) =>
      !isClosed &&
      account != null &&
      account.isNotEmpty &&
      _accountKey() == account &&
      _generation == generation;

  /// Loads both the subscription status and usage data in parallel. Called
  /// when the Subscription screen opens.
  Future<void> loadViewData() async {
    final isCurrent = _requestScope();
    emit(state.copyWith(refreshing: true, usageRefreshing: true));
    try {
      final results = await Future.wait([_fetchStatus(), _fetchUsage()]);
      if (!isCurrent()) return;

      final statusJson = results[0] as Map<String, dynamic>?;
      final usageData = results[1] as YakiProUsageData?;

      emit(
        state.copyWith(
          subscriptionStatus: statusJson != null
              ? YakiProSubscriptionStatus.fromJson(statusJson)
              : state.subscriptionStatus,
          usageData: usageData,
        ),
      );
    } catch (e) {
      lg.i('SubscriptionCubit.loadViewData: $e');
    } finally {
      if (isCurrent()) {
        emit(state.copyWith(refreshing: false, usageRefreshing: false));
      }
    }
  }

  /// Refetches the subscription status after an action (cancel, resume, plan
  /// change, restore purchases…).
  Future<void> refreshStatus() async {
    final account = _accountKey();
    if (account == null || account.isEmpty) return;
    final isCurrent = _requestScope();
    emit(state.copyWith(refreshing: true));
    try {
      final data = await _fetchStatus();
      if (!isCurrent()) return;
      emit(
        state.copyWith(
          subscriptionStatus: data != null
              ? YakiProSubscriptionStatus.fromJson(data)
              : state.subscriptionStatus,
          refreshing: false,
        ),
      );
    } catch (e) {
      lg.i('SubscriptionCubit.refreshStatus: $e');
      if (isCurrent()) emit(state.copyWith(refreshing: false));
    }
  }

  /// Stores a usage snapshot fetched elsewhere, so a caller that already has
  /// fresh data doesn't trigger a second request.
  void setUsageData(YakiProUsageData data) =>
      emit(state.copyWith(usageData: data));

  /// Refetches usage data on demand.
  Future<void> refreshUsage() async {
    final isCurrent = _requestScope();
    emit(state.copyWith(usageRefreshing: true));
    try {
      final data = await _fetchUsage();
      if (!isCurrent()) return;
      emit(state.copyWith(usageData: data, usageRefreshing: false));
    } catch (e) {
      lg.i('SubscriptionCubit.refreshUsage: $e');
      if (isCurrent()) emit(state.copyWith(usageRefreshing: false));
    }
  }

  // ── Billing actions ────────────────────────────────────────────────────────
  //
  // Each reports its outcome by return value rather than through state: an
  // identical failure twice in a row would be deduped by Equatable and the
  // second toast would silently never fire.

  Future<bool> _billingAction({
    required bool busy,
    required void Function(bool) setBusy,
    required Future<bool> Function() request,
  }) async {
    final account = _accountKey();
    final generation = _generation;
    if (busy ||
        state.cancelling ||
        state.resuming ||
        state.changingPlan != null ||
        state.cancellingChange ||
        state.managingBilling ||
        !_current(account, generation)) {
      return false;
    }
    setBusy(true);
    try {
      final ok = await request();
      if (!_current(account, generation)) return false;
      if (ok) await refreshStatus();
      return ok && _current(account, generation);
    } catch (_) {
      return false;
    } finally {
      if (_current(account, generation)) setBusy(false);
    }
  }

  Future<bool> cancelSubscription() => _billingAction(
    busy: state.cancelling,
    setBusy: (v) => emit(state.copyWith(cancelling: v)),
    request: _cancel,
  );

  Future<bool> resumeSubscription() => _billingAction(
    busy: state.resuming,
    setBusy: (v) => emit(state.copyWith(resuming: v)),
    request: _resume,
  );

  Future<String?> billingPortalUrl() async {
    final account = _accountKey();
    final generation = _generation;
    if (state.managingBilling || !_current(account, generation)) return null;
    emit(state.copyWith(managingBilling: true));
    try {
      final url = await _portal();
      return _current(account, generation) ? url : null;
    } catch (_) {
      return null;
    } finally {
      if (_current(account, generation)) {
        emit(state.copyWith(managingBilling: false));
      }
    }
  }

  Future<bool> changePlan(String planId, String priceId) => _billingAction(
    busy: state.changingPlan != null,
    setBusy: (v) => emit(
      state.copyWith(changingPlan: v ? planId : null, clearChangingPlan: !v),
    ),
    request: () => _change(planId, priceId),
  );

  Future<bool> cancelPendingChange() => _billingAction(
    busy: state.cancellingChange,
    setBusy: (v) => emit(state.copyWith(cancellingChange: v)),
    request: _cancelChange,
  );

  // ── Restore purchases ──────────────────────────────────────────────────────

  /// Restores what this app's store has for the signed-in account.
  Future<RestoreOutcome> restorePurchases() async {
    if (!StorePurchases.isSupported) return RestoreOutcome.failed;
    final account = _accountKey();
    final generation = _generation;
    if (account == null || !_current(account, generation)) {
      return RestoreOutcome.failed;
    }
    // Re-entrancy would double-validate receipts. The button is disabled while
    // in flight, but this is a payment path and the cubit is callable without
    // it.
    if (state.restoringPurchases) return RestoreOutcome.busy;

    emit(state.copyWith(restoringPurchases: true));
    try {
      final outcome = await _restore(account, generation);
      return _current(account, generation) ? outcome : RestoreOutcome.failed;
    } catch (e) {
      lg.i('[IAP] restore failed: ${e.runtimeType}');
      return RestoreOutcome.failed;
    } finally {
      if (_current(account, generation)) {
        emit(state.copyWith(restoringPurchases: false));
      }
    }
  }

  Future<RestoreOutcome> _restore(String pubkey, int generation) async {
    bool isCurrent() => _current(pubkey, generation);

    // The store replays every past transaction on restore, and they may arrive
    // in several batches. They are collected so the user gets one outcome.
    final verdicts = <IapValidation>{};
    var isPending = false;
    var isStoreFailed = false;
    var processing = Future<void>.value();

    Future<void> check(PurchaseDetails purchase, StoreAccount account) async {
      final isPaid =
          purchase.status == PurchaseStatus.purchased ||
          purchase.status == PurchaseStatus.restored;
      if (isUnpaidPurchase(purchase)) {
        isPending = true;
      } else if (isPaid && purchase.productID.isNotEmpty) {
        final owner = await storePurchases.ownerOf(
          purchase,
          pubkey: pubkey,
          account: account,
        );
        if (!isCurrent()) return;
        verdicts.add(
          owner == PurchaseOwner.other
              ? IapValidation.otherAccount
              : await storePurchases.settle(purchase, account: account),
        );
      }
    }

    StoreAccount? account;
    Future<void> handle(List<PurchaseDetails> purchases) =>
        processing = processing.then((_) async {
          final buyer = account;
          for (final purchase in purchases) {
            if (buyer == null || !isCurrent()) return;
            try {
              await check(purchase, buyer);
            } catch (e) {
              lg.i('[IAP] restore check failed: ${e.runtimeType}');
              verdicts.add(IapValidation.noAnswer);
            }
          }
        });

    storePurchases.take(handle);
    try {
      await storePurchases.idle;
      account = await storePurchases.account(pubkey);
      if (account == null) return RestoreOutcome.checkFailed;
      try {
        // Fails when the store can't be read; the restore itself would only
        // report no purchases on Android.
        await storePurchases.readOpen();
        await InAppPurchase.instance.restorePurchases().timeout(
          const Duration(seconds: 30),
        );
        // The store may deliver transactions slightly after the restore future
        // resolves — keep listening briefly so late events are still handled.
        await Future<void>.delayed(const Duration(seconds: 2));
      } catch (e) {
        isStoreFailed = true;
        lg.i('[IAP] restorePurchases error: ${e.runtimeType}');
      }
      // Our server can take longer than that to answer.
      await processing;
    } finally {
      storePurchases.release(handle);
    }
    if (!isCurrent()) return RestoreOutcome.failed;

    if (verdicts.contains(IapValidation.valid) ||
        verdicts.contains(IapValidation.anotherActive)) {
      await refreshStatus();
      if (!await _refreshAccess()) return RestoreOutcome.checkFailed;
      return verdicts.contains(IapValidation.valid)
          ? RestoreOutcome.restored
          : RestoreOutcome.alreadyActive;
    }
    final isUnanswered = verdicts.contains(IapValidation.noAnswer);
    if (!isUnanswered && verdicts.contains(IapValidation.otherAccount)) {
      // Bound to a different pubkey: retrying can never succeed, so the caller
      // says why instead of "nothing found".
      return RestoreOutcome.ownedByOtherAccount;
    }

    // Entitlement lives on the account, not on this app's store queue: a
    // subscription bought in the companion app never appears in this app's
    // receipts, so an empty queue is not proof the user isn't subscribed.
    final isActive = await _readIsActive(isCurrent);
    if (isActive ?? false) {
      return await _refreshAccess()
          ? RestoreOutcome.alreadyActive
          : RestoreOutcome.checkFailed;
    }
    if (isUnanswered || isActive == null) return RestoreOutcome.checkFailed;
    if (isPending) return RestoreOutcome.pending;
    // A store failure and an empty queue are different outcomes: the first is
    // worth retrying, the second means there is nothing to find.
    return isStoreFailed ? RestoreOutcome.failed : RestoreOutcome.nothingFound;
  }

  /// Null when the server did not answer: the cached status predates the
  /// restore, so it proves nothing.
  Future<bool?> _readIsActive(bool Function() isCurrent) async {
    try {
      final data = await _fetchStatus();
      if (data == null || !isCurrent()) return null;
      final status = YakiProSubscriptionStatus.fromJson(data);
      emit(state.copyWith(subscriptionStatus: status));
      return status.active;
    } catch (e) {
      lg.i('SubscriptionCubit._readIsActive: ${e.runtimeType}');
      return null;
    }
  }

  /// The blocked screen reads the auth cubit's own copy. Reports false when the
  /// account still looks blocked, because that copy could not be refreshed.
  static Future<bool> _defaultRefreshAccess() async {
    await yakiProAuthCubit.refreshSubscriptionStatus();
    return yakiProAuthCubit.state.user?.accessBlocked != true;
  }

  // ── Redeem codes ───────────────────────────────────────────────────────────

  /// Deliberately separate from [loadViewData]: that runs at app start, and
  /// these three requests are only needed once the Subscription screen is open.
  Future<void> loadRedeemCodes() async {
    emit(state.copyWith(codesLoading: true));
    try {
      final results = await Future.wait([
        HttpFunctionsRepository.yakiProGetRedeemCodes(),
        HttpFunctionsRepository.yakiProGetPointsConfig(),
        HttpFunctionsRepository.yakiProGetYakiChestStats(),
      ]);
      final stats = results[2] as Map<String, dynamic>?;
      final config = results[1] as YakiProPointsConfig?;
      emit(
        state.copyWith(
          redeemCodes: results[0] as List<YakiProRedeemCode>,
          pointsConfig: config,
          // A null config must clear, not keep the stale one: [codeRequestBlock]
          // reads it to gate a points spend, so it has to fail closed.
          clearPointsConfig: config == null,
          consumablePoints: stats != null
              ? UserGlobalStats.fromMap(stats).currentPoints
              : null,
        ),
      );
    } catch (e) {
      lg.i('SubscriptionCubit.loadRedeemCodes: $e');
    } finally {
      emit(state.copyWith(codesLoading: false));
    }
  }

  /// Why the user currently cannot create a redeem code, or null if they can:
  /// system-logged-in, enough consumable points to cover the code cost, and
  /// within the outstanding-code limits (`limit` per period, `monthly_limit`
  /// per month) from `/points/config`.
  CodeRequestBlock? codeRequestBlock() {
    final config = state.pointsConfig;
    if (config == null) {
      return CodeRequestBlock.insufficientPoints;
    }
    if (!yakiProAuthCubit.state.isLoggedIn) {
      return CodeRequestBlock.notLoggedIn;
    }
    if (state.consumablePoints < config.redeemCodeCost) {
      return CodeRequestBlock.insufficientPoints;
    }

    final now = DateTime.now();
    final periodStart = now.subtract(
      Duration(days: config.redeemCodePeriodDays),
    );
    final monthStart = DateTime(now.year, now.month);
    var inPeriod = 0, inMonth = 0;
    for (final c in state.redeemCodes) {
      if (c.status || c.reservedAt == 0) {
        continue;
      }
      final dt = DateTime.fromMillisecondsSinceEpoch(c.reservedAt * 1000);
      if (dt.isAfter(periodStart)) {
        inPeriod++;
      }
      if (dt.isAfter(monthStart)) {
        inMonth++;
      }
    }
    if (inPeriod >= config.redeemCodeLimit) {
      return CodeRequestBlock.limitReached;
    }
    if (inMonth >= config.redeemCodeMonthlyLimit) {
      return CodeRequestBlock.limitReached;
    }
    return null;
  }

  /// [serverMessage] carries the backend's own explanation when it sent one;
  /// the caller falls back to a generic i18n string.
  Future<({bool ok, String? serverMessage})> requestRedeemCode() async {
    emit(state.copyWith(requestingCode: true));
    try {
      await HttpFunctionsRepository.yakiProRequestRedeemCode();
      await loadRedeemCodes();
      return (ok: true, serverMessage: null);
    } on DioException catch (e) {
      return (ok: false, serverMessage: _dioMessage(e));
    } catch (_) {
      return (ok: false, serverMessage: null);
    } finally {
      emit(state.copyWith(requestingCode: false));
    }
  }

  Future<({bool ok, String? serverMessage})> redeemCode({
    required String code,
    required String lightningAddress,
  }) async {
    emit(state.copyWith(redeemingCode: code));
    try {
      await HttpFunctionsRepository.yakiProRedeemPointsCode(
        code: code,
        lightningAddress: lightningAddress,
      );
      await loadRedeemCodes();
      return (ok: true, serverMessage: null);
    } on DioException catch (e) {
      return (ok: false, serverMessage: _dioMessage(e));
    } catch (_) {
      return (ok: false, serverMessage: null);
    } finally {
      emit(state.copyWith(clearRedeemingCode: true));
    }
  }

  String? _dioMessage(DioException e) =>
      (e.response?.data as Map<String, dynamic>?)?['message'] as String?;

  void reset() {
    _generation++;
    emit(const SubscriptionState());
  }
}
