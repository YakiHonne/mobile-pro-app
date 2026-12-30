import 'package:bip340/bip340.dart' show getPublicKey;
import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/common/functions/account_backup.dart';
import 'package:yaki_pro/logic/logify_cubit/logify_cubit.dart';
import 'package:yaki_pro/logic/metadata_cubit/metadata_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/models/wallet_model.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/desktop_platform.dart';
import 'package:yaki_pro/utils/utils.dart';
import 'package:yaki_pro/views/login/login_screen.dart';
import 'package:yaki_pro/views/login/widgets/save_key_body.dart';
import 'package:yaki_pro/views/main/widgets/offline_notice.dart';
import 'package:yaki_pro/views/pricing/pricing_screen.dart';
import 'package:yaki_pro/views/widgets/logout_sheet.dart';

import 'au35_fakes.dart' show World;
import 'au43_fakes.dart';

final privateKey = '1' * 64;
final pubkey = getPublicKey(privateKey);
final nsec = Nip19.encodePrivkey(privateKey);

class _Metadata extends Cubit<MetadataState> implements MetadataCubit {
  _Metadata() : super(const MetadataState());
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth extends YakiProAuthCubit {
  final asked = <bool>[];
  LoginFailure? answer;

  @override
  Future<LoginFailure?> reconnect({bool isUserAsked = false}) async {
    asked.add(isUserAsked);
    await Future<void>.delayed(const Duration(seconds: 1));
    if (answer == null) {
      emit(state.copyWith(status: YakiProAuthStatus.loggedIn));
    }
    return answer;
  }
}

class _Logify extends LogifyCubit {
  int created = 0;
  @override
  Future<void> setupAccount() async {
    created++;
    emit(state.copyWith(isSettingAccount: true));
  }
}

/// Null means that the wallets cannot be read.
class _Wallets extends LocalDatabaseRepository {
  _Wallets(this.wallets);
  final Map<String, List<NwcWalletModel>>? wallets;
  @override
  Future<List<NwcWalletModel>> getNwcWallets(
    String pubkey, {
    String legacyLud16 = '',
  }) async => (wallets ?? (throw StateError('unreadable')))[pubkey] ?? [];
}

NwcWalletModel wallet(String name) => NwcWalletModel(
  id: name,
  lud16: '$name@wallet.example',
  connectionString: 'nostr+walletconnect://$name?secret=$name-secret',
);

void main() {
  late FakeSettings settings;
  late _Logify logify;
  late List<(String, String)> files;
  late TextFileShareOutcome outcome;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = _Wallets({});
    themeCubit = ThemeCubit();
    metadataCubit = _Metadata();
    yakiProAuthCubit = _Auth();
    settingsCubit = settings = FakeSettings(key: privateKey);
    currentSigner = Bip340EventSigner(privateKey, pubkey);
    isExternalSignerInstalled = true;
    logify = _Logify();
    files = [];
    outcome = TextFileShareOutcome.selected;
    backupSaver = (name, content) async {
      files.add((name, content));
      return outcome;
    };
  });

  tearDown(() => currentSigner = null);

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<ThemeCubit>.value(value: themeCubit),
          BlocProvider<LogifyCubit>.value(value: logify),
          BlocProvider<YakiProAuthCubit>.value(value: yakiProAuthCubit),
        ],
        child: TranslationProvider(
          child: MaterialApp(
            theme: themeCubit.state.theme,
            navigatorKey: YNavigator.navigatorKey,
            navigatorObservers: [BotToastNavigatorObserver()],
            builder: (context, child) => Material(
              child: BotToastInit()(
                context,
                Builder(
                  builder: (inner) {
                    gc = inner;
                    return MediaQuery(
                      data: MediaQuery.of(
                        context,
                      ).copyWith(textScaler: TextScaler.linear(textScale)),
                      child: Sizer(
                        builder: (_, _, _) => ResponsiveBreakpoints.builder(
                          breakpoints: kResponsiveBreakpoints,
                          child: child!,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            home: child,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label), warnIfMissed: false);
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    BotToast.cleanAll();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  }

  var confirmed = 0;
  Future<void> openSheet(
    WidgetTester tester, {
    bool isChangingUser = false,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    confirmed = 0;
    await show(
      tester,
      size: size,
      textScale: textScale,
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showLogoutSheet(
              context,
              isChangingUser: isChangingUser,
              onConfirm: () => confirmed++,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tap(tester, 'open');
  }

  String save() => '1.  ${t.logout_save_file}';
  String end() => '2.  ${t.logout_save_confirm}';

  group('backup file', () {
    test('holds a key that opens the same account, and the wallets', () {
      final text = accountBackupText(
        privateKey: privateKey,
        wallets: [wallet('one'), wallet('two')],
      );
      final saved = text.split('\n').firstWhere((l) => l.startsWith('nsec'));
      expect(getPublicKey(Nip19.decodePrivkey(saved)), pubkey);
      expect(text, contains(Nip19.encodePubkey(pubkey)));
      expect(text, contains(t.backup_file_note));
      expect(text, contains(wallet('one').connectionString));
      expect(text, contains(wallet('two').lud16));
      expect(text, isNot(contains(privateKey)));
    });
  });

  group('logout with the key on the device', () {
    testWidgets('it opens only after the file is saved', (tester) async {
      localDatabaseRepository = _Wallets({
        pubkey: [wallet('one'), wallet('two')],
        'b' * 64: [wallet('other')],
      });
      await openSheet(tester);
      expect(find.text(t.logout_save_wallets(count: 2)), findsOneWidget);
      await tap(tester, end());
      expect(confirmed, 0);
      await tap(tester, save());
      expect(files.single.$1, 'yakipro-backup.txt');
      expect(files.single.$2, contains(nsec));
      expect(files.single.$2, contains('one-secret'));
      expect(files.single.$2, contains('two-secret'));
      expect(files.single.$2, isNot(contains('other-secret')));
      expect(find.text(t.logout_save_file_saved), findsOneWidget);
      await tap(tester, end());
      expect(confirmed, 1);
      expect(find.byType(LogoutSheet), findsNothing);
      await close(tester);
    });

    for (final result in [
      TextFileShareOutcome.cancelled,
      TextFileShareOutcome.failed,
    ]) {
      testWidgets('a ${result.name} backup keeps it closed', (tester) async {
        outcome = result;
        await openSheet(tester);
        await tap(tester, save());
        expect(
          find.text(t.backup_failed),
          result == TextFileShareOutcome.failed ? findsOneWidget : findsNothing,
        );
        expect(find.text(t.logout_save_file_saved), findsNothing);
        await tap(tester, end());
        expect(confirmed, 0);
        outcome = TextFileShareOutcome.selected;
        await tap(tester, save());
        outcome = TextFileShareOutcome.cancelled;
        await tap(tester, t.logout_save_file_saved);
        await tap(tester, end());
        expect(confirmed, 1);
        await close(tester);
      });
    }

    testWidgets('someone who has the key takes two taps, no file', (
      tester,
    ) async {
      await openSheet(tester);
      await tap(tester, t.logout_save_have_key);
      expect(confirmed, 0);
      await tap(tester, t.settings_logout);
      expect(confirmed, 1);
      expect(files, isEmpty);
      await close(tester);
    });

    testWidgets('cancel and a tap outside change nothing', (tester) async {
      await openSheet(tester);
      await tap(tester, t.logout_save_have_key);
      await tap(tester, t.cancel);
      expect(find.byType(LogoutSheet), findsNothing);
      await tap(tester, 'open');
      await tester.tapAt(const Offset(5, 5));
      await settle(tester);
      expect(find.byType(LogoutSheet), findsNothing);
      expect(confirmed, 0);
      await close(tester);
    });

    testWidgets('one wallet, and wallets that cannot be read', (tester) async {
      localDatabaseRepository = _Wallets({
        pubkey: [wallet('one')],
      });
      await openSheet(tester);
      expect(find.text(t.logout_save_wallet), findsOneWidget);
      await close(tester);

      localDatabaseRepository = _Wallets(null);
      await openSheet(tester);
      expect(find.text(t.logout_save_wallets_desc), findsNothing);
      await tap(tester, save());
      expect(files.single.$2, contains(nsec));
      await close(tester);
    });

    testWidgets('it fits with large text on a small phone', (tester) async {
      localDatabaseRepository = _Wallets({
        pubkey: [wallet('one')],
      });
      await openSheet(tester, size: const Size(320, 568), textScale: 1.6);
      expect(tester.takeException(), isNull);
      await tap(tester, t.logout_save_have_key);
      await tap(tester, t.settings_logout);
      expect(confirmed, 1);
      await close(tester);
    });
  });

  for (final (type, message) in [
    (ExternalKeyType.Amber, () => t.logout_amber_desc),
    (ExternalKeyType.Bunker, () => t.logout_signer_desc),
    (ExternalKeyType.Google, () => t.logout_google_desc),
  ]) {
    testWidgets('logout with ${type.name} has no key to save', (tester) async {
      settingsCubit = settings = FakeSettings(key: pubkey, type: type);
      await openSheet(tester);
      expect(find.text(message()), findsOneWidget);
      expect(find.text(save()), findsNothing);
      await tap(tester, t.settings_logout);
      expect(confirmed, 1);
      expect(files, isEmpty);
      await close(tester);
    });
  }

  testWidgets('"Change user" on the blocked screen asks for the key', (
    tester,
  ) async {
    final world = World(MobileStore.apple);
    currentSigner = Bip340EventSigner(privateKey, pubkey);
    await show(tester, const PricingScreen(blocking: true));
    await tap(tester, t.pricing_change_user);
    expect(find.byType(LogoutSheet), findsOneWidget);
    await tap(tester, '2.  ${t.logout_save_change}');
    expect(settings.logouts, 0);
    await tap(tester, save());
    await tap(tester, '2.  ${t.logout_save_change}');
    expect(settings.logouts, 1);
    await close(tester);
    world.dispose();
  });

  group('sign-up', () {
    Future<void> openStep(WidgetTester tester) async {
      settings.key = null;
      await show(tester, const LoginScreen());
      await tap(tester, t.signup_method);
      await tester.enterText(find.byType(TextField), 'Made Up');
      await tester.pump();
      await tap(tester, t.signup_createAccount);
      expect(find.byType(SaveKeyBody), findsOneWidget);
      expect(logify.created, 0);
    }

    testWidgets('the account waits until the key is saved', (tester) async {
      await openStep(tester);
      await tap(tester, t.save_key_create);
      expect(logify.created, 0);
      outcome = TextFileShareOutcome.cancelled;
      await tap(tester, t.save_key_file);
      await tap(tester, t.save_key_create);
      expect(logify.created, 0);
      outcome = TextFileShareOutcome.selected;
      await tap(tester, t.save_key_file);
      expect(
        files.last.$2,
        contains(Nip19.encodePrivkey(logify.state.private)),
      );
      await tap(tester, t.save_key_create);
      expect(logify.created, 1);
      await tap(tester, t.save_key_later);
      expect(logify.created, 1);
      await close(tester);
    });

    testWidgets('copying the key counts, and it is hidden at first', (
      tester,
    ) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      await openStep(tester);
      final key = Nip19.encodePrivkey(logify.state.private);
      expect(find.text(key), findsNothing);
      final icons = find.descendant(
        of: find.byType(SaveKeyBody),
        matching: find.byType(GestureDetector),
      );
      await tester.tap(icons.at(0));
      await settle(tester);
      expect(find.text(key), findsOneWidget);
      await tester.tap(icons.at(1));
      await settle(tester);
      expect(copied, key);
      await tap(tester, t.save_key_create);
      expect(logify.created, 1);
      await close(tester);
    });

    testWidgets('it can be done later', (tester) async {
      await openStep(tester);
      await tap(tester, t.save_key_later);
      expect(logify.created, 1);
      expect(files, isEmpty);
      await close(tester);
    });

    testWidgets('it fits with large text on a small phone', (tester) async {
      logify.emit(logify.state.copyWith(name: 'Made Up'));
      settings.key = null;
      await show(
        tester,
        const LoginScreen(),
        size: const Size(320, 568),
        textScale: 1.6,
      );
      await tap(tester, t.signup_method);
      await tap(tester, t.signup_createAccount);
      expect(find.byType(SaveKeyBody), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('an interrupted one keeps its key, a new one gets a new key', (
      tester,
    ) async {
      await show(tester, const SizedBox());
      settings.isInterrupted = true;
      final cubit = LogifyCubit()..setName('First');
      final key = cubit.state.private;
      await cubit.setupAccount();
      expect(settings.key, key);
      expect(cubit.state.isSettingAccount, isFalse);
      cubit.prepareSignup();
      expect(cubit.state.private, key);
      expect(cubit.state.name, 'First');

      settings.key = null;
      cubit.prepareSignup();
      expect(cubit.state.private, isNot(key));
      expect(cubit.state.name, isEmpty);
      await cubit.close();
      await close(tester);
    });
  });

  group('another login over an account on the device', () {
    testWidgets('asks to save its key first', (tester) async {
      await show(tester, const LoginScreen());
      for (final method in [
        t.login_methodPrivateKey,
        t.login_methodRemoteSigner,
        t.login_methodAmber,
        t.loginWithGoogle,
        t.signup_method,
      ]) {
        await tap(tester, method);
        expect(find.byType(LogoutSheet), findsOneWidget, reason: method);
        await tester.tapAt(const Offset(5, 5));
        await settle(tester);
        expect(find.text(method), findsOneWidget);
      }
      await tap(tester, t.login_methodPrivateKey);
      await tap(tester, t.logout_save_have_key);
      await tap(tester, t.pricing_change_user);
      expect(find.text(t.login_keyDesc), findsOneWidget);
      await close(tester);
    });

    testWidgets('an interrupted sign-up goes on without asking', (
      tester,
    ) async {
      settings.key = logify.state.private;
      await show(tester, const LoginScreen());
      await tap(tester, t.signup_method);
      expect(find.byType(LogoutSheet), findsNothing);
      expect(find.text(t.signup_desc), findsOneWidget);
      await close(tester);
    });

    testWidgets('does not ask without a key', (tester) async {
      for (final other in [
        FakeSettings(),
        FakeSettings(key: pubkey, type: ExternalKeyType.Amber),
      ]) {
        settingsCubit = other;
        await show(tester, const LoginScreen());
        await tap(tester, t.login_methodPrivateKey);
        expect(find.byType(LogoutSheet), findsNothing);
        expect(find.text(t.login_keyDesc), findsOneWidget);
        await close(tester);
      }
    });
  });

  testWidgets('the offline row tries again and says why it failed', (
    tester,
  ) async {
    final auth = yakiProAuthCubit as _Auth;
    await show(tester, const Scaffold(body: OfflineNotice()));
    expect(find.text(t.offline_notice), findsNothing);
    auth.emit(auth.state.copyWith(status: YakiProAuthStatus.offline));
    await settle(tester);
    expect(find.text(t.offline_notice), findsOneWidget);

    auth.answer = LoginFailure.refused;
    await tap(tester, t.storage_failure_retry);
    expect(auth.asked, [true]);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.text(t.login_failed_refused), findsOneWidget);
    expect(find.text(t.offline_notice), findsOneWidget);

    auth.answer = null;
    await tap(tester, t.storage_failure_retry);
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(find.text(t.offline_notice), findsNothing);
    await close(tester);
  });
}
