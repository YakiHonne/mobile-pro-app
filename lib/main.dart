import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:sizer/sizer.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';

import 'common/responsive.dart';
import 'desktop/desktop_route_dropper.dart';
import 'globals.dart';
import 'initializers.dart';
import 'logic/logify_cubit/logify_cubit.dart';
import 'logic/settings_cubit/settings_cubit.dart';
import 'logic/settings_cubit/identity_storage_failure.dart';
import 'logic/theme_cubit/theme_cubit.dart';
import 'logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'repositories/http_functions_repository.dart';
import 'routes/navigator.dart';
import 'utils/desktop_platform.dart';
import 'utils/desktop_window_inset.dart';
import 'utils/theme/desktop_theme.dart';
import 'utils/theme/no_hover_theme.dart';
import 'views/login/login_screen.dart';
import 'views/main/home_screen.dart';
import 'views/pricing/pricing_screen.dart';
import 'views/startup/identity_storage_failure_screen.dart';
import 'views/startup/phone_storage_failure_screen.dart';

void main() async {
  SentryWidgetsFlutterBinding.ensureInitialized();
  try {
    await initializeWithRouteExclusion(
      binding: WidgetsBinding.instance,
      isDesktop: isDesktopPlatform,
      initialize: AppInitializer.initApp,
    );
  } on IdentityStorageFailure catch (failure) {
    if (!isDesktopPlatform) {
      await _applyLanguage();
      runApp(
        TranslationProvider(
          child: PhoneStorageFailureApp(
            retry: () async {
              await AppInitializer.finishInit();
              await _startApp();
            },
            removeAccount: () async {
              await localDatabaseRepository.removeAllPhoneSecrets();
              await HttpFunctionsRepository.yakiProClearCookies();
            },
          ),
        ),
      );
      return;
    }
    Future<void> Function()? restorePrevious;
    var resumePending = false;
    if (failure.reason == IdentityStorageFailureReason.unavailable ||
        failure.reason == IdentityStorageFailureReason.interruptedUpdate) {
      try {
        final recovery = await localDatabaseRepository
            .inspectSnapshotRecovery();
        if (recovery != null) {
          resumePending = recovery.fromPending;
          restorePrevious = () =>
              localDatabaseRepository.restoreSnapshotPrevious(recovery);
        }
      } catch (_) {
        // Recovery stays unavailable if inspection cannot be trusted.
      }
    }
    runApp(
      IdentityStorageFailureApp(
        reason: failure.reason,
        restorePrevious: restorePrevious,
        resumePending: resumePending,
      ),
    );
    return;
  }
  await _startApp();
}

Future<void> _applyLanguage() async {
  final savedLanguage = await localDatabaseRepository.getLanguage();
  if (savedLanguage != null) {
    LocaleSettings.setLocaleRaw(savedLanguage);
  } else {
    LocaleSettings.useDeviceLocale();
  }
}

Future<void> _startApp() async {
  await _applyLanguage();

  // Glass is permanent app-wide, so the package theme is a fixed simple theme
  // (no user quality picker yet). Wrap above the MaterialApp so every glass
  // surface shares one LiquidGlassTheme.
  final glassTheme = GlassThemeData.simple(
    blur: 10,
    thickness: 30,
    quality: GlassQuality.premium,
  );

  void run() {
    runApp(
      LiquidGlassWidgets.wrap(
        respectSystemAccessibility: false,
        theme: glassTheme,
        child: TranslationProvider(child: const YakiProApp()),
      ),
    );
  }

  final dsn = dotenv.env['GLITCH_TIP_DSN'];
  if (dsn != null && dsn.isNotEmpty) {
    await SentryFlutter.init(
      (options) => options
        ..dsn = dsn
        ..tracesSampleRate = 0.01
        ..enableAppHangTracking = false
        ..enableAutoSessionTracking = false,
      appRunner: run,
    );
  } else {
    run();
  }
}

class YakiProApp extends StatelessWidget {
  const YakiProApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Sizer(
      builder: (context, orientation, screenType) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: settingsCubit),
          BlocProvider.value(value: themeCubit),
          BlocProvider.value(value: metadataCubit),
          BlocProvider.value(value: routingCubit),
          BlocProvider.value(value: relayInfoCubit),
          BlocProvider.value(value: singleEventCubit),
          BlocProvider.value(value: yakiProAuthCubit),
          BlocProvider.value(value: analyticsCubit),
          BlocProvider(create: (_) => LogifyCubit()),
        ],
        child: BlocBuilder<ThemeCubit, ThemeState>(
          builder: (context, themeState) {
            return MaterialApp(
              title: 'YakiPro',
              debugShowCheckedModeBanner: false,
              locale: TranslationProvider.of(context).flutterLocale,
              supportedLocales: AppLocaleUtils.supportedLocales,
              localizationsDelegates: [
                ...GlobalMaterialLocalizations.delegates,
                FlutterQuillLocalizations.delegate,
              ],
              theme: isDesktopPlatform
                  ? withoutHoverHighlights(desktopTheme(themeState.theme))
                  : themeState.theme,
              navigatorKey: YNavigator.navigatorKey,
              onGenerateInitialRoutes: initialRoutesForPlatform(
                isDesktop: isDesktopPlatform,
                rootBuilder: (_) => _RootPage(),
              ),
              routes: isDesktopPlatform ? {'/': (_) => _RootPage()} : {},
              navigatorObservers: [routeObserver, BotToastNavigatorObserver()],
              builder: (context, child) {
                child = botToastBuilder(context, child);
                child = FlutterEasyLoading(child: child);
                final wrappedChild = child;
                child = Builder(
                  builder: (ctx) {
                    gc = ctx;
                    return wrappedChild;
                  },
                );

                return MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(themeState.textScaleFactor),
                  ),
                  child: DesktopWindowInset(
                    child: ResponsiveBreakpoints.builder(
                      breakpoints: kResponsiveBreakpoints,
                      child: child,
                    ),
                  ),
                );
              },
              home: isDesktopPlatform ? null : _RootPage(),
            );
          },
        ),
      ),
    );
  }
}

enum RootView { login, splash, paywall, home }

/// A plan that is not known, because our server did not answer, opens the home
/// screen: only a clear "blocked" shows the paywall.
@visibleForTesting
RootView rootViewFor(YakiProAuthState auth, {required bool hasKey}) {
  if (!hasKey) return RootView.login;
  // Hold on splash until the access-blocked check has resolved, so we never
  // flash HomeScreen before redirecting to the paywall.
  final isOpen =
      auth.isOffline || (auth.isLoggedIn && auth.subscriptionChecked);
  if (isOpen) {
    return auth.user?.accessBlocked == true ? RootView.paywall : RootView.home;
  }
  return auth.status == YakiProAuthStatus.unknown || auth.isLoggedIn
      ? RootView.splash
      : RootView.login;
}

class _RootPage extends StatefulWidget {
  @override
  State<_RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<_RootPage> {
  YakiProAuthStatus? _analyticsStatus;
  Timer? _splashTimeout;

  // A slow server or a signer that never answers must not keep the splash up.
  static const _kSplashTimeout = Duration(seconds: 12);

  @override
  void initState() {
    super.initState();
    _splashTimeout = Timer(
      _kSplashTimeout,
      yakiProAuthCubit.resolveUnknownStatus,
    );
  }

  @override
  void dispose() {
    _splashTimeout?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SettingsCubit, SettingsState>(
      buildWhen: (prev, curr) => prev.key != curr.key,
      builder: (context, settingsState) {
        final hasKey = settingsState.key?.isNotEmpty ?? false;

        // LoginScreen is returned from this one position in every branch, so
        // signup keeps its State (and its spinner) when the key lands mid-flow
        // instead of being torn down back to the login options.
        return BlocBuilder<YakiProAuthCubit, YakiProAuthState>(
          buildWhen: (prev, curr) =>
              prev.status != curr.status ||
              prev.subscriptionChecked != curr.subscriptionChecked ||
              prev.user?.accessBlocked != curr.user?.accessBlocked,
          builder: (context, authState) {
            final view = rootViewFor(authState, hasKey: hasKey);
            if (view == RootView.login) {
              _analyticsStatus = null;
            } else if (view != RootView.splash &&
                _analyticsStatus != authState.status) {
              // Again once back online: the first load found nothing.
              _analyticsStatus = authState.status;
              analyticsCubit.initialize();
            }
            return switch (view) {
              RootView.login => const LoginScreen(),
              RootView.splash => const _SplashScreen(),
              RootView.paywall => const PricingScreen(blocking: true),
              RootView.home => const HomeScreen(),
            };
          },
        );
      },
    );
  }
}

class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      enableBackgroundSampling: false,
      body: Center(
        child: SpinKitCircle(color: Theme.of(context).primaryColor, size: 32),
      ),
    );
  }
}
