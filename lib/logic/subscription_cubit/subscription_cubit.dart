import 'dart:async';

import 'package:dio/dio.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../models/points_system_models.dart';
import '../../models/yakipro_subscription_model.dart';
import '../../repositories/http_functions_repository.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import '../checkout_cubit/checkout_cubit.dart';

part 'subscription_state.dart';

/// Outcome of a restore, which has more than two endings: the caller picks the
/// message. [alreadyActive] means the account is entitled even though this
/// app's store queue turned up nothing (bought in the companion app).
enum RestoreOutcome {
  restored,
  alreadyActive,
  ownedByOtherAccount,
  nothingFound,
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
  }) : _accountKey =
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

  // The store replays every past transaction on restore, and they may arrive in
  // several batches. Results are accumulated here so the user gets one outcome
  // per restore instead of one per transaction.
  bool _restoreValidatedAny = false;
  bool _restoreOwnedByOtherAccount = false;
  bool _restoreAnotherActive = false;

  Future<void> _handleRestoreUpdate(
    List<PurchaseDetails> purchases,
    String? account,
    int generation,
  ) async {
    for (final purchase in purchases) {
      if (!_current(account, generation)) return;
      switch (purchase.status) {
        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          // Validation and the store acknowledgement are shared with the
          // checkout flow; only the accumulation is restore-specific.
          final validation = await validateIapPurchase(purchase);
          if (!_current(account, generation)) return;
          switch (validation) {
            case IapValidation.valid:
              _restoreValidatedAny = true;
            case IapValidation.otherAccount:
              _restoreOwnedByOtherAccount = true;
            // Already subscribed via the companion app — the account is
            // entitled, so the shared "already active" branch below covers it.
            case IapValidation.anotherActive:
              _restoreAnotherActive = true;
            case IapValidation.invalid:
              break;
          }

        case PurchaseStatus.pending:
        case PurchaseStatus.error:
        case PurchaseStatus.canceled:
          break;
      }
    }
  }

  /// Re-reads status from the backend (not the cached state, which predates
  /// the restore) and reports whether the account is already entitled.
  Future<bool> _hasActiveSubscription() async {
    await refreshStatus();
    final status = state.subscriptionStatus;
    return status != null && status.active;
  }

  /// Subscribes to `purchaseStream` only for the duration of an explicit
  /// restore — never persistently — so it can't double-process transactions
  /// alongside CheckoutCubit's listener while both are alive.
  Future<RestoreOutcome> restorePurchases() async {
    if (!isMobileStorePlatform || !kIapEnabled) return RestoreOutcome.failed;
    final account = _accountKey();
    final generation = _generation;
    if (!_current(account, generation)) return RestoreOutcome.failed;
    // Re-entrancy would leak the first listener and double-validate receipts.
    // The button is disabled while in flight, but this is a payment path and
    // the cubit is callable without it.
    if (state.restoringPurchases) return RestoreOutcome.busy;

    emit(state.copyWith(restoringPurchases: true));
    _restoreValidatedAny = false;
    _restoreOwnedByOtherAccount = false;
    _restoreAnotherActive = false;
    final sub = InAppPurchase.instance.purchaseStream.listen(
      (purchases) => _handleRestoreUpdate(purchases, account, generation),
      onError: (_) {},
    );
    var restoreThrew = false;
    try {
      await InAppPurchase.instance.restorePurchases();
      // The store may deliver transactions slightly after the restore future
      // resolves — keep listening briefly so late events are still handled.
      await Future<void>.delayed(const Duration(seconds: 2));
    } catch (e) {
      restoreThrew = true;
      lg.i('[IAP] restorePurchases error: $e');
    } finally {
      await sub.cancel();
    }

    if (!_current(account, generation)) return RestoreOutcome.failed;

    // Entitlement lives on the account, not on this app's store queue: a
    // subscription bought in the companion app never appears in this app's
    // receipts, so an empty queue is not proof the user isn't subscribed.
    // Re-check the backend before reporting failure. A "another subscription
    // is active" rejection is itself proof of entitlement, so it needs no
    // extra status round-trip.
    final alreadyEntitled =
        !_restoreValidatedAny &&
        !_restoreOwnedByOtherAccount &&
        (_restoreAnotherActive || await _hasActiveSubscription());

    if (!_current(account, generation)) return RestoreOutcome.failed;
    emit(state.copyWith(restoringPurchases: false));

    if (_restoreValidatedAny) {
      await refreshStatus();
      return RestoreOutcome.restored;
    }
    if (alreadyEntitled) return RestoreOutcome.alreadyActive;
    // The store had a valid purchase but the backend has it bound to a
    // different pubkey. Retrying can never succeed, so the caller says why
    // rather than showing the "nothing found" message.
    if (_restoreOwnedByOtherAccount) return RestoreOutcome.ownedByOtherAccount;
    // A store failure and an empty queue are different outcomes: the first is
    // worth retrying, the second means there is nothing to find.
    return restoreThrew ? RestoreOutcome.failed : RestoreOutcome.nothingFound;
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
