import 'dart:async';
import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../models/yakipro_subscription_model.dart';
import '../../models/yakipro_user_model.dart';
import '../../repositories/http_functions_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';

part 'yakipro_auth_state.dart';

class YakiProAuthCubit extends Cubit<YakiProAuthState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  YakiProAuthCubit() : super(const YakiProAuthState());

  /// Set while a checkout owns the user's subscription state — a resync
  /// landing mid-payment would emit a pre-purchase user over it.
  bool syncPaused = false;

  DateTime? _lastSync;
  Timer? _syncTimer;
  AppLifecycleListener? _lifecycle;

  /// Pulls a fresh copy of the user (profile, subscription, usage) so external
  /// changes — a web checkout, a backend grant — land in the app. Throttled;
  /// pass [force] for a user-initiated refresh.
  Future<void> syncUser({bool force = false}) async {
    if (state.status != YakiProAuthStatus.loggedIn || syncPaused) return;
    final account = currentSigner?.getPublicKey();
    if (!force &&
        _lastSync != null &&
        DateTime.now().difference(_lastSync!) < const Duration(minutes: 1)) {
      return;
    }
    await refreshSubscriptionStatus();
    if (account == null ||
        currentSigner?.getPublicKey() != account ||
        state.pubkey != account ||
        state.status != YakiProAuthStatus.loggedIn) {
      return;
    }
    unawaited(subscriptionCubit.loadViewData());
  }

  void _startSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(minutes: 10), (_) => syncUser());
    _lifecycle ??= AppLifecycleListener(onResume: syncUser);
  }

  void _stopSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
    _lifecycle?.dispose();
    _lifecycle = null;
    _lastSync = null;
  }

  /// Called after Nostr login is complete (signer set in globals).
  /// Builds the NIP-44 encrypted payload and authenticates with the backend.
  Future<void> loginToBackend() async {
    if (currentSigner == null) {
      emit(
        state.copyWith(
          status: YakiProAuthStatus.error,
          errorMessage: 'No signer available',
        ),
      );
      return;
    }

    final pubkey = currentSigner!.getPublicKey();
    emit(state.copyWith(status: YakiProAuthStatus.loggingIn, pubkey: pubkey));

    try {
      final password = await _loginPassword(currentSigner!);

      if (StringUtil.isBlank(password)) {
        emit(
          state.copyWith(
            status: YakiProAuthStatus.error,
            errorMessage: 'Failed to encrypt login payload',
          ),
        );
        return;
      }

      final result = await HttpFunctionsRepository.yakiProLogin(
        pubkey: pubkey,
        password: password!,
      );

      if (result != null) {
        YakiProUser? user;
        try {
          user = YakiProUser.fromJson(result);
        } catch (_) {}
        emit(
          state.copyWith(
            status: YakiProAuthStatus.loggedIn,
            pubkey: pubkey,
            user: user,
          ),
        );
        // Fetch fresh subscription status (includes in_trial, access_blocked)
        await refreshSubscriptionStatus();
        // Usage feeds the AI gates app-wide; startup loads it for a restored
        // session, this covers logging in or switching account at runtime.
        unawaited(subscriptionCubit.loadViewData());
        _startSync();
      } else {
        emit(
          state.copyWith(
            status: YakiProAuthStatus.error,
            errorMessage: 'Backend login failed',
          ),
        );
      }
    } catch (e) {
      lg.e('YakiProAuthCubit.loginToBackend: $e');
      emit(
        state.copyWith(
          status: YakiProAuthStatus.error,
          errorMessage: e.toString(),
        ),
      );
    }
  }

  static Future<String?> _loginPassword(EventSigner signer) => signer.encrypt44(
    jsonEncode({'pubkey': signer.getPublicKey(), 'sent_at': Helpers.now}),
    yakiProCheckerPubkey,
  );

  (EventSigner, Future<bool>)? _renewal;

  /// Logs in again after the API ended the session. Unlike [loginToBackend] it
  /// emits nothing: a status change would send the user to the login screen.
  Future<bool> renewSession() async {
    final signer = currentSigner;
    if (signer == null || !state.isLoggedIn) return false;
    final running = _renewal;
    if (running != null && identical(running.$1, signer)) return running.$2;
    // Without a limit, a signer that never answers would block every later one.
    final renewal = _renewSession(
      signer,
    ).timeout(const Duration(seconds: 40), onTimeout: () => false);
    _renewal = (signer, renewal);
    final isRenewed = await renewal;
    if (identical(_renewal?.$2, renewal)) _renewal = null;
    return isRenewed;
  }

  Future<bool> _renewSession(EventSigner signer) async {
    try {
      final password = await _loginPassword(signer);
      if (StringUtil.isBlank(password) || !identical(signer, currentSigner)) {
        return false;
      }
      final user = await HttpFunctionsRepository.yakiProLogin(
        pubkey: signer.getPublicKey(),
        password: password!,
      );
      if (identical(signer, currentSigner)) return user != null;
      // Logged out meanwhile: this answer may have saved a session again.
      if (currentSigner == null) {
        await HttpFunctionsRepository.yakiProClearCookies();
      }
      return false;
    } catch (e) {
      lg.i('YakiProAuthCubit.renewSession: ${e.runtimeType}');
      return false;
    }
  }

  /// Fetches fresh subscription status and merges it into the current user.
  /// If no user exists yet (e.g. after checkSession), builds one from the data.
  Future<void> refreshSubscriptionStatus() async {
    final account = currentSigner?.getPublicKey();
    final sessionKey = state.pubkey;
    bool sameSession() =>
        currentSigner?.getPublicKey() == account &&
        state.pubkey == sessionKey &&
        state.status != YakiProAuthStatus.loggedOut;
    _lastSync = DateTime.now();
    try {
      final data = await HttpFunctionsRepository.yakiProGetSubscriptionStatus();
      if (data == null) return;
      // A logout can land while this call is in flight; don't resurrect the
      // user it just cleared.
      if (!sameSession()) return;

      final sub = YakiProSubscriptionStatus.fromJson(data);
      final pubkey = state.pubkey ?? currentSigner?.getPublicKey() ?? '';
      final existing = state.user;

      final parsed = YakiProUser.fromJson(data);

      final updated = (existing ?? YakiProUser(id: '', pubkey: pubkey))
          .copyWith(
            id: parsed.id.isEmpty ? null : parsed.id,
            pubkey: parsed.pubkey.isEmpty ? null : parsed.pubkey,
            xp: data.containsKey('xp') ? parsed.xp : null,
            trialUsed: data.containsKey('trial_used') ? parsed.trialUsed : null,
            nip05: data.containsKey('nip05') ? parsed.nip05 : null,
            username: data.containsKey('username') ? parsed.username : null,
            wallets: data.containsKey('wallets') ? parsed.wallets : null,
            onboarded: data.containsKey('onboarded') ? parsed.onboarded : null,
            actions: data.containsKey('actions') ? parsed.actions : null,
            currentPoints: data.containsKey('current_points')
                ? parsed.currentPoints
                : null,
            plan: sub.plan,
            active: sub.active,
            inTrial: sub.inTrial,
            trialEndsAt: sub.trialEndsAt,
            accessBlocked: sub.accessBlocked,
            cancelAtPeriodEnd: sub.cancelAtPeriodEnd,
            lastSubscription: sub.lastSubscription,
            nextSubscription: sub.nextSubscription,
            lastPaymentMethod: sub.lastPaymentMethod,
          );

      emit(state.copyWith(user: updated));
    } catch (e) {
      lg.e('YakiProAuthCubit.refreshSubscriptionStatus: $e');
    } finally {
      if (sameSession()) {
        emit(state.copyWith(subscriptionChecked: true));
      }
    }
  }

  /// TEMP: escape hatch for the splash screen.
  ///
  /// `_RootPage` holds on `_SplashScreen` while the status is `unknown`, and
  /// only [checkSession] clears it — which `Initializers` skips entirely when
  /// `currentSigner` is null (a remote signer that failed to restore). Nothing
  /// times it out, so the app can sit on the spinner forever.
  ///
  /// Resolves the status to `loggedOut` so routing falls through to the login
  /// screen. Remove once signer restoration is guaranteed to resolve.
  void resolveUnknownStatus() {
    if (state.status == YakiProAuthStatus.unknown) {
      lg.i('Auth status still unknown — falling back to loggedOut');
      emit(state.copyWith(status: YakiProAuthStatus.loggedOut));
    }
  }

  /// Checks if an existing backend session is still valid.
  Future<void> checkSession() async {
    final isOnline = await HttpFunctionsRepository.yakiProCheckOnline();
    if (isOnline && currentSigner != null) {
      emit(
        state.copyWith(
          status: YakiProAuthStatus.loggedIn,
          pubkey: currentSigner!.getPublicKey(),
        ),
      );
      await refreshSubscriptionStatus();
      _startSync();
    } else {
      emit(state.copyWith(status: YakiProAuthStatus.loggedOut));
    }
  }

  @override
  Future<void> close() {
    _stopSync();
    return super.close();
  }

  void updateUser(YakiProUser user) => emit(state.copyWith(user: user));

  /// Clears the in-memory session state (user, pubkey, status) without any
  /// network call or toast. Used when the user logs out or deletes their
  /// account so no stale profile/session survives into the login screen.
  void reset() {
    _stopSync();
    emit(const YakiProAuthState(status: YakiProAuthStatus.loggedOut));
  }

  /// Logs out from the backend and clears session cookies.
  Future<void> logout() async {
    _stopSync();
    final closeLoading = BotToastUtils.showLoading();
    try {
      await HttpFunctionsRepository.yakiProLogout();
      await HttpFunctionsRepository.yakiProResetDio();
    } catch (_) {
    } finally {
      closeLoading.call();
    }
    emit(const YakiProAuthState(status: YakiProAuthStatus.loggedOut));
  }
}
