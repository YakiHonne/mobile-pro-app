import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/logify_cubit/logify_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/main.dart';
import 'package:yaki_pro/models/yakipro_user_model.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/login/login_screen.dart';

import 'au43_fakes.dart';

class _Auth extends YakiProAuthCubit {
  int logins = 0;
  LoginFailure? next;

  @override
  Future<void> loginToBackend() async {
    logins++;
    emit(state.copyWith(status: YakiProAuthStatus.loggingIn));
    await Future<void>.delayed(const Duration(seconds: 2));
    emit(
      next == null
          ? state.copyWith(status: YakiProAuthStatus.loggedIn)
          : state.copyWith(status: YakiProAuthStatus.error, failure: next),
    );
  }

  void fail(LoginFailure failure) =>
      emit(state.copyWith(status: YakiProAuthStatus.error, failure: failure));
}

void main() {
  late _Auth auth;

  Future<void> show(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    themeCubit = ThemeCubit();
    isExternalSignerInstalled = false;
    settingsCubit = FakeSettings();
    yakiProAuthCubit = auth = _Auth();
    addTearDown(auth.close);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<ThemeCubit>.value(value: themeCubit),
          BlocProvider(create: (_) => LogifyCubit()),
        ],
        child: TranslationProvider(
          child: MaterialApp(
            theme: themeCubit.state.theme,
            builder: (context, child) => BotToastInit()(
              context,
              MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: Sizer(
                  builder: (_, _, _) => ResponsiveBreakpoints.builder(
                    breakpoints: kResponsiveBreakpoints,
                    child: child!,
                  ),
                ),
              ),
            ),
            home: const LoginScreen(),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  for (final (name, size) in [
    ('phone', const Size(390, 844)),
    ('desktop', const Size(1200, 800)),
  ]) {
    testWidgets('$name: every failure has its own words and a button', (
      tester,
    ) async {
      await show(tester, size: size);
      expect(find.text(t.storage_failure_retry), findsNothing);
      for (final (failure, message, button) in [
        (
          LoginFailure.noAnswer,
          t.login_failed_no_answer,
          t.storage_failure_retry,
        ),
        (LoginFailure.refused, t.login_failed_refused, t.storage_failure_retry),
        (LoginFailure.signer, t.login_failed_signer, t.storage_failure_retry),
        (
          LoginFailure.sessionEnded,
          t.login_session_ended,
          t.login_sign_in_again,
        ),
      ]) {
        auth.fail(failure);
        await tester.pump();
        await tester.pump();
        expect(find.text(message), findsOneWidget);
        expect(find.text(button), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      auth.reset();
      await tester.pump();
      await tester.pump();
      expect(find.text(t.login_sign_in_again), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('trying again keeps the message and cannot be tapped twice', (
    tester,
  ) async {
    await show(tester);
    auth.fail(LoginFailure.noAnswer);
    await tester.pump();
    await tester.pump();
    auth.next = LoginFailure.refused;
    await tester.tap(find.text(t.storage_failure_retry));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(t.login_failed_no_answer), findsOneWidget);
    expect(find.byType(SpinKitCircle), findsOneWidget);
    await tester.tap(find.byType(SpinKitCircle), warnIfMissed: false);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(auth.logins, 1);
    expect(find.text(t.login_failed_refused), findsOneWidget);

    auth.next = null;
    await tester.tap(find.text(t.storage_failure_retry));
    await tester.pump(const Duration(seconds: 2));
    await tester.pump();
    expect(find.text(t.storage_failure_retry), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the message fits with large text on a small phone', (
    tester,
  ) async {
    await show(tester, size: const Size(320, 568), textScale: 1.6);
    auth.fail(LoginFailure.refused);
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  test('which screen each state opens', () {
    const base = YakiProAuthState();
    final blocked = YakiProUser(id: '', pubkey: '', accessBlocked: true);
    final free = YakiProUser(id: '', pubkey: '');
    RootView view(YakiProAuthState state) => rootViewFor(state, hasKey: true);

    expect(view(base), RootView.splash);
    for (final status in [
      YakiProAuthStatus.loggedOut,
      YakiProAuthStatus.loggingIn,
      YakiProAuthStatus.error,
    ]) {
      expect(view(base.copyWith(status: status)), RootView.login);
    }

    final offline = base.copyWith(status: YakiProAuthStatus.offline);
    expect(view(offline), RootView.home);
    expect(view(offline.copyWith(user: free)), RootView.home);
    expect(view(offline.copyWith(user: blocked)), RootView.paywall);

    final loggedIn = base.copyWith(status: YakiProAuthStatus.loggedIn);
    expect(view(loggedIn), RootView.splash);
    final checked = loggedIn.copyWith(subscriptionChecked: true);
    expect(view(checked), RootView.home);
    expect(view(checked.copyWith(user: blocked)), RootView.paywall);

    for (final status in YakiProAuthStatus.values) {
      expect(
        rootViewFor(base.copyWith(status: status), hasKey: false),
        RootView.login,
      );
    }
  });
}
