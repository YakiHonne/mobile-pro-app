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

enum _SignIn { done, refused, noAnswer, noSigner }

class YakiProAuthCubit extends Cubit<YakiProAuthState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  YakiProAuthCubit() : super(const YakiProAuthState());

  @visibleForTesting
  static const reconnectDelay = Duration(seconds: 30);

  /// Long enough to approve a request in a signer app.
  @visibleForTesting
  static const signerTimeout = Duration(minutes: 1);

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

  /// Runs while the account is open. Until our server has told the plan, it is
  /// asked much more often.
  void _startSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(reconnectDelay, (_) => _sync(isTimer: true));
    _lifecycle ??= AppLifecycleListener(onResume: _sync);
  }

  void _sync({bool isTimer = false}) {
    if (syncPaused) return;
    if (state.isOffline) {
      unawaited(reconnect());
      return;
    }
    final last = _lastSync;
    final isFresh =
        last != null &&
        DateTime.now().difference(last) < const Duration(minutes: 10);
    if (isTimer && isFresh && state.user != null) return;
    unawaited(syncUser());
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
    final signer = currentSigner;
    if (signer == null) {
      _fail(LoginFailure.signer);
      return;
    }

    final pubkey = signer.getPublicKey();
    emit(state.copyWith(status: YakiProAuthStatus.loggingIn, pubkey: pubkey));

    final (answer, result) = await _signIn(signer, signerLimit: signerTimeout);
    if (!identical(signer, currentSigner)) return;
    switch (answer) {
      case _SignIn.noSigner:
        _fail(LoginFailure.signer);
      case _SignIn.noAnswer:
        _fail(LoginFailure.noAnswer);
      case _SignIn.refused:
        _fail(LoginFailure.refused);
      case _SignIn.done:
        YakiProUser? user;
        try {
          user = YakiProUser.fromJson(result!);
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
        if (!identical(signer, currentSigner)) return;
        // Usage feeds the AI gates app-wide; startup loads it for a restored
        // session, this covers logging in or switching account at runtime.
        unawaited(subscriptionCubit.loadViewData());
        _startSync();
    }
  }

  void _fail(LoginFailure failure) =>
      emit(state.copyWith(status: YakiProAuthStatus.error, failure: failure));

  static Future<String?> _loginPassword(EventSigner signer) => signer.encrypt44(
    jsonEncode({'pubkey': signer.getPublicKey(), 'sent_at': Helpers.now}),
    yakiProCheckerPubkey,
  );

  /// A signer outside the app may never answer, so every caller needs a limit.
  Future<(_SignIn, Map<String, dynamic>?)> _signIn(
    EventSigner signer, {
    Duration? signerLimit,
  }) async {
    final String? password;
    try {
      final asked = _loginPassword(signer);
      password = await (signerLimit == null
          ? asked
          : asked.timeout(signerLimit));
    } catch (e) {
      lg.i('YakiProAuthCubit._signIn: ${e.runtimeType}');
      return (_SignIn.noSigner, null);
    }
    if (StringUtil.isBlank(password)) return (_SignIn.noSigner, null);
    if (!identical(signer, currentSigner)) return (_SignIn.noAnswer, null);
    try {
      final answer = await HttpFunctionsRepository.yakiProLogin(
        pubkey: signer.getPublicKey(),
        password: password!,
      );
      // Logged out meanwhile: this answer may have saved a session again.
      if (answer.user != null && currentSigner == null) {
        await HttpFunctionsRepository.yakiProClearCookies();
      }
      if (answer.user != null) return (_SignIn.done, answer.user);
      return (answer.isRefused ? _SignIn.refused : _SignIn.noAnswer, null);
    } catch (e) {
      lg.i('YakiProAuthCubit._signIn: ${e.runtimeType}');
      return (_SignIn.noAnswer, null);
    }
  }

  (EventSigner, Future<_SignIn>)? _renewal;

  /// Logs in again after the API ended the session. Unlike [loginToBackend] it
  /// emits nothing: a status change would send the user to the login screen.
  Future<bool> renewSession() async {
    final signer = currentSigner;
    if (signer == null || !(state.isLoggedIn || state.isOffline)) return false;
    if (state.isOffline && !_canAskByItself(signer)) return false;
    return await _renew(signer) == _SignIn.done &&
        identical(signer, currentSigner);
  }

  Future<_SignIn> _renew(EventSigner signer) async {
    final running = _renewal;
    if (running != null && identical(running.$1, signer)) return running.$2;
    // Without a limit, a signer that never answers would block every later one.
    final renewal = _signIn(signer)
        .then((result) => result.$1)
        .timeout(
          const Duration(seconds: 40),
          onTimeout: () => _SignIn.noAnswer,
        );
    _renewal = (signer, renewal);
    final answer = await renewal;
    if (identical(_renewal?.$2, renewal)) _renewal = null;
    final isServerDown =
        answer == _SignIn.noAnswer && signer is Bip340EventSigner;
    _failedSigner = answer == _SignIn.done || isServerDown ? null : signer;
    return answer;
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

  /// Ends the splash screen when nothing else has.
  ///
  /// Without a signer (a remote signer that failed to restore) only the login
  /// screen is left. With one, the account is on this device and our server is
  /// slow, so the app opens without waiting for it.
  void resolveUnknownStatus() {
    if (state.status == YakiProAuthStatus.unknown) {
      final signer = currentSigner;
      if (signer == null) {
        emit(state.copyWith(status: YakiProAuthStatus.loggedOut));
      } else {
        _goOffline(signer);
      }
    } else if (state.isLoggedIn && !state.subscriptionChecked) {
      emit(state.copyWith(subscriptionChecked: true));
    }
  }

  (EventSigner, Future<LoginFailure?>)? _connecting;

  /// The signer whose last login by itself failed. It is not asked again until
  /// the user wants it: each try can open an approval page.
  EventSigner? _failedSigner;

  bool _canAskByItself(EventSigner signer) =>
      signer is! AmberEventSigner && !identical(signer, _failedSigner);

  /// Restores the session of the account on this device at startup.
  Future<void> checkSession() => reconnect();

  /// Asks our server about the session again, and tells why it did not work. An
  /// app that is already open stays open whatever the answer is: only a start
  /// can end on the login screen.
  ///
  /// [isUserAsked] allows opening the Amber app, which would otherwise come up
  /// on its own while the user is doing something else.
  Future<LoginFailure?> reconnect({bool isUserAsked = false}) async {
    final signer = currentSigner;
    if (signer == null) {
      emit(state.copyWith(status: YakiProAuthStatus.loggedOut));
      return null;
    }
    if (state.isLoggedIn) return null;
    final running = _connecting;
    if (running != null && identical(running.$1, signer)) {
      final failure = await running.$2;
      if (!isUserAsked || !state.isOffline) return failure;
    }
    final connecting = _connect(signer, isUserAsked: isUserAsked);
    _connecting = (signer, connecting);
    final failure = await connecting;
    if (identical(_connecting?.$2, connecting)) _connecting = null;
    return failure;
  }

  Future<LoginFailure?> _connect(
    EventSigner signer, {
    required bool isUserAsked,
  }) async {
    final isOnline = await HttpFunctionsRepository.yakiProCheckOnline();
    if (!identical(signer, currentSigner)) return null;
    if (isOnline == null) {
      _goOffline(signer);
      return LoginFailure.noAnswer;
    }
    if (!isOnline) {
      final answer = isUserAsked || _canAskByItself(signer)
          ? await _renew(signer)
          : null;
      if (!identical(signer, currentSigner)) return null;
      final failure = switch (answer) {
        _SignIn.done => null,
        _SignIn.refused => LoginFailure.refused,
        _SignIn.noSigner => LoginFailure.signer,
        _SignIn.noAnswer => LoginFailure.noAnswer,
        null => LoginFailure.sessionEnded,
      };
      if (failure == LoginFailure.noAnswer) {
        _goOffline(signer);
      } else if (failure != null && !state.isOffline) {
        _fail(failure);
      }
      if (failure != null) return failure;
    }
    emit(state.copyWith(pubkey: signer.getPublicKey()));
    // Before the status: the home screen would give way to the splash until
    // the plan is known.
    await refreshSubscriptionStatus();
    if (!identical(signer, currentSigner)) return null;
    emit(
      state.copyWith(
        status: YakiProAuthStatus.loggedIn,
        subscriptionChecked: true,
      ),
    );
    // Usage feeds the AI feature gates app-wide, not just the subscription
    // screen.
    unawaited(subscriptionCubit.loadViewData());
    _startSync();
    return null;
  }

  void _goOffline(EventSigner signer) {
    if (state.isOffline) return;
    emit(
      state.copyWith(
        status: YakiProAuthStatus.offline,
        pubkey: signer.getPublicKey(),
      ),
    );
    _startSync();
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
