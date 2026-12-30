import 'dart:async';
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/repositories/http_functions_repository.dart';
import 'package:yaki_pro/utils/utils.dart';

import 'au43_fakes.dart';

class _CountingAuth extends YakiProAuthCubit {
  int tries = 0;
  @override
  Future<LoginFailure?> reconnect({bool isUserAsked = false}) async {
    tries++;
    return null;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeApi api;
  late YakiProAuthCubit auth;
  YakiProAuthState state() => auth.state;

  setUp(() async {
    api = FakeApi();
    await api.install();
    currentSigner = newLocalSigner();
    yakiProAuthCubit = auth = YakiProAuthCubit();
    subscriptionCubit = SubscriptionCubit(
      fetchStatus: () async => null,
      fetchUsage: () async => null,
    );
  });

  tearDown(() async {
    await auth.close();
    currentSigner = null;
  });

  group('start', () {
    test('a valid session opens the account', () async {
      await auth.checkSession();
      expect(state().isLoggedIn, isTrue);
      expect(state().subscriptionChecked, isTrue);
      expect(state().user, isNotNull);
      expect(api.count('login'), 0);
    });

    for (final code in [null, 500, 503, 404, 429]) {
      test('no answer ($code) keeps the account open', () async {
        api.online = code;
        await auth.checkSession();
        expect(state().status, YakiProAuthStatus.offline);
        expect(state().pubkey, currentSigner!.getPublicKey());
        expect(state().user, isNull);
        expect(api.count('login'), 0);
      });
    }

    test('the sign-in page of a public Wi-Fi is not an answer', () async {
      api.isHtml = true;
      await auth.checkSession();
      expect(state().status, YakiProAuthStatus.offline);
    });

    test('an ended session is renewed with the key on the device', () async {
      api.online = 401;
      final seen = <YakiProAuthStatus>[];
      final sub = auth.stream.listen((s) => seen.add(s.status));
      await auth.checkSession();
      await pumpEventQueue();
      await sub.cancel();
      expect(state().isLoggedIn, isTrue);
      expect(api.count('login'), 1);
      expect(seen, isNot(contains(YakiProAuthStatus.loggedOut)));
      expect(seen, isNot(contains(YakiProAuthStatus.error)));
    });

    test('an ended session with the login down keeps the account', () async {
      api
        ..online = 401
        ..login = 503;
      await auth.checkSession();
      expect(state().status, YakiProAuthStatus.offline);
    });

    test('a refused login ends on the login screen with a reason', () async {
      api
        ..online = 401
        ..login = 401;
      await auth.checkSession();
      expect(state().failure, LoginFailure.refused);
    });

    test(
      'a signer that fails ends on the login screen with a reason',
      () async {
        currentSigner = FakeRemoteSigner((_) async => null);
        api.online = 401;
        await auth.checkSession();
        expect(state().failure, LoginFailure.signer);
      },
    );

    test('Amber is not opened, the user is asked to sign in again', () async {
      currentSigner = AmberEventSigner('a' * 64);
      api.online = 401;
      await auth.checkSession();
      expect(state().failure, LoginFailure.sessionEnded);
      expect(api.count('login'), 0);
    });

    test('Amber with a valid session or no answer opens as usual', () async {
      currentSigner = AmberEventSigner('a' * 64);
      api.online = null;
      await auth.checkSession();
      expect(state().isOffline, isTrue);
      api.online = 200;
      await auth.reconnect();
      expect(state().isLoggedIn, isTrue);
    });

    test('no account goes to the login screen', () async {
      currentSigner = null;
      await auth.checkSession();
      expect(state().status, YakiProAuthStatus.loggedOut);
      expect(api.calls, isEmpty);
    });

    test('a blocked account is blocked before the home screen shows', () async {
      api.isBlocked = true;
      final opened = <bool?>[];
      final sub = auth.stream
          .where((s) => s.isLoggedIn || s.isOffline)
          .listen((s) => opened.add(s.user?.accessBlocked));
      await auth.checkSession();
      await pumpEventQueue();
      await sub.cancel();
      expect(opened, isNotEmpty);
      expect(opened, everyElement(isTrue));
    });

    test('a session with an unknown plan is not called blocked', () async {
      api.status = 503;
      await auth.checkSession();
      expect(state().isLoggedIn, isTrue);
      expect(state().subscriptionChecked, isTrue);
      expect(state().user, isNull);
    });
  });

  group('slow server', () {
    test('the splash ends with the account open, then it connects', () async {
      api
        ..heldPath = 'online'
        ..hold = Completer<void>();
      final check = auth.checkSession();
      await pumpEventQueue();
      expect(state().status, YakiProAuthStatus.unknown);
      auth.resolveUnknownStatus();
      expect(state().status, YakiProAuthStatus.offline);
      api.hold!.complete();
      await check;
      expect(state().isLoggedIn, isTrue);
    });

    test('a late refusal does not close the open app', () async {
      api
        ..online = 401
        ..login = 401
        ..heldPath = 'login'
        ..hold = Completer<void>();
      final check = auth.checkSession();
      await api.reached('login');
      auth.resolveUnknownStatus();
      api.hold!.complete();
      await check;
      expect(state().status, YakiProAuthStatus.offline);
    });

    test('a slow plan does not hold the splash', () {
      auth.emit(state().copyWith(status: YakiProAuthStatus.loggedIn));
      expect(state().subscriptionChecked, isFalse);
      auth.resolveUnknownStatus();
      expect(state().isLoggedIn, isTrue);
      expect(state().subscriptionChecked, isTrue);
    });
  });

  group('server back', () {
    Future<void> startOffline() async {
      api.online = null;
      await auth.checkSession();
      expect(state().isOffline, isTrue);
    }

    test('the plan is known before the status changes', () async {
      await startOffline();
      api
        ..online = 200
        ..isPaid = true;
      final seen = <YakiProAuthState>[];
      final sub = auth.stream.listen(seen.add);
      await auth.reconnect();
      await pumpEventQueue();
      await sub.cancel();
      final loggedIn = seen.firstWhere((s) => s.isLoggedIn);
      expect(loggedIn.subscriptionChecked, isTrue);
      expect(loggedIn.user?.isActivePaidSub, isTrue);
    });

    test('a blocked account is blocked then', () async {
      await startOffline();
      api
        ..online = 200
        ..isBlocked = true;
      await auth.reconnect();
      expect(state().user?.accessBlocked, isTrue);
    });

    test('an ended session is renewed', () async {
      await startOffline();
      api.online = 401;
      await auth.reconnect();
      expect(state().isLoggedIn, isTrue);
    });

    test('a refusal or a dead signer never closes the open app', () async {
      await startOffline();
      api
        ..online = 401
        ..login = 401;
      await auth.reconnect();
      expect(state().isOffline, isTrue);
      expect(state().failure, isNull);
    });

    test('Amber is opened only when the user asks', () async {
      currentSigner = FakeAmber();
      await startOffline();
      api.online = 401;
      await auth.reconnect();
      expect((currentSigner! as FakeAmber).asked, 0);
      expect(state().isOffline, isTrue);
      await auth.reconnect(isUserAsked: true);
      expect((currentSigner! as FakeAmber).asked, 1);
      expect(state().isLoggedIn, isTrue);
    });

    test('it is tried again by itself, and stops after a logout', () {
      fakeAsync((async) {
        final counting = _CountingAuth()..resolveUnknownStatus();
        expect(counting.state.isOffline, isTrue);
        async.elapse(YakiProAuthCubit.reconnectDelay * 3);
        expect(counting.tries, 3);
        counting.syncPaused = true;
        async.elapse(YakiProAuthCubit.reconnectDelay * 3);
        expect(counting.tries, 3, reason: 'a payment is open');
        counting.syncPaused = false;
        async.elapse(YakiProAuthCubit.reconnectDelay);
        expect(counting.tries, 4);
        counting.reset();
        async.elapse(YakiProAuthCubit.reconnectDelay * 3);
        expect(counting.tries, 4);
        unawaited(counting.close());
      });
    });

    test('a signer that failed is asked again only by the user', () async {
      var asked = 0;
      currentSigner = FakeRemoteSigner((_) async {
        asked++;
        return asked < 3 ? null : 'encrypted';
      });
      await startOffline();
      api.online = 401;
      expect(await auth.reconnect(), LoginFailure.signer);
      expect(await auth.reconnect(), LoginFailure.sessionEnded);
      expect(asked, 1);
      expect(await auth.reconnect(isUserAsked: true), LoginFailure.signer);
      expect(asked, 2);
      expect(state().isOffline, isTrue);
      expect(await auth.reconnect(isUserAsked: true), isNull);
      expect(state().isLoggedIn, isTrue);
    });

    test('a refused login is not repeated by itself', () async {
      await startOffline();
      api
        ..online = 401
        ..login = 401;
      expect(await auth.reconnect(), LoginFailure.refused);
      await auth.reconnect();
      expect(api.count('login'), 1);
      api.login = 200;
      expect(await auth.reconnect(isUserAsked: true), isNull);
      expect(state().isLoggedIn, isTrue);
    });

    test('a key on the device keeps trying while the login is down', () async {
      await startOffline();
      api
        ..online = 401
        ..login = 503;
      expect(await auth.reconnect(), LoginFailure.noAnswer);
      api.login = 200;
      expect(await auth.reconnect(), isNull);
      expect(state().isLoggedIn, isTrue);
    });

    test('two tries at once ask the server once', () async {
      await startOffline();
      api.calls.clear();
      await Future.wait([auth.reconnect(), auth.reconnect()]);
      expect(api.count('online'), 1);
    });
  });

  group('account changes while waiting', () {
    for (final path in ['online', 'subscription-status', 'login']) {
      test('logout during $path stays logged out', () async {
        if (path == 'login') api.online = 401;
        api
          ..heldPath = path
          ..hold = Completer<void>();
        final check = auth.checkSession();
        await api.reached(path);
        currentSigner = null;
        auth.reset();
        api.hold!.complete();
        await check;
        expect(state().status, YakiProAuthStatus.loggedOut);
        expect(state().user, isNull);
      });
    }

    test('a login that ends after a switch says nothing', () async {
      api
        ..login = 401
        ..heldPath = 'login'
        ..hold = Completer<void>();
      final login = auth.loginToBackend();
      await api.reached('login');
      currentSigner = newLocalSigner();
      auth.reset();
      api.hold!.complete();
      await login;
      expect(state().status, YakiProAuthStatus.loggedOut);
      expect(state().failure, isNull);
    });
  });

  group('login', () {
    test('works', () async {
      await auth.loginToBackend();
      expect(state().isLoggedIn, isTrue);
      expect(state().failure, isNull);
    });

    for (final (code, failure) in [
      (null, LoginFailure.noAnswer),
      (500, LoginFailure.noAnswer),
      (503, LoginFailure.noAnswer),
      (429, LoginFailure.noAnswer),
      (400, LoginFailure.refused),
      (401, LoginFailure.refused),
      (403, LoginFailure.refused),
    ]) {
      test('$code is ${failure.name}, and can be tried again', () async {
        api.login = code;
        await auth.loginToBackend();
        expect(state().status, YakiProAuthStatus.error);
        expect(state().failure, failure);
        api.login = 200;
        await auth.loginToBackend();
        expect(state().isLoggedIn, isTrue);
        expect(state().failure, isNull);
      });
    }

    test('a signer that throws or says nothing useful', () async {
      for (final answer in <Future<String?> Function(String)>[
        (_) async => throw StateError('secret detail'),
        (_) async => null,
        (_) async => '',
      ]) {
        currentSigner = FakeRemoteSigner(answer);
        await auth.loginToBackend();
        expect(state().failure, LoginFailure.signer);
      }
      expect(api.count('login'), 0);
    });

    test('a signer that never answers is given up', () {
      fakeAsync((async) {
        currentSigner = FakeRemoteSigner((_) => Completer<String?>().future);
        unawaited(auth.loginToBackend());
        async.elapse(YakiProAuthCubit.signerTimeout);
        expect(state().failure, LoginFailure.signer);
      });
    });
  });

  test('renewing tells whether the account is signed in', () async {
    expect(await auth.renewSession(), isFalse);
    api.online = null;
    await auth.checkSession();
    expect(await auth.renewSession(), isTrue);
    api.login = 401;
    expect(await auth.renewSession(), isFalse);
    expect(state().isOffline, isTrue);
  });

  test('renewing while offline never opens Amber', () async {
    final amber = FakeAmber();
    currentSigner = amber;
    api.online = null;
    await auth.checkSession();
    expect(await auth.renewSession(), isFalse);
    expect(amber.asked, 0);
  });

  test('a login on its way cannot save its session after a switch', () async {
    HttpOverrides.global = null;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final arrived = Completer<HttpRequest>();
    server.listen(arrived.complete);
    dotenv.testLoad(
      fileInput: 'YAKIPRO_API_URL=http://127.0.0.1:${server.port}',
    );
    HttpFunctionsRepository.dispose();
    Future<String> saved() async {
      final jar = PersistCookieJar(
        storage: FileStorage(
          '${await HttpFunctionsRepository.documentsPath()}/yakipro_cookies',
        ),
      );
      final uri = Uri.parse('http://127.0.0.1:${server.port}');
      return '${await jar.loadForRequest(uri)}';
    }

    final login = HttpFunctionsRepository.yakiProLogin(
      pubkey: 'a',
      password: 'b',
    );
    final request = await arrived.future;
    await HttpFunctionsRepository.yakiProResetDio();
    try {
      request.response
        ..headers.set('content-type', 'application/json')
        ..cookies.add(Cookie('session', 'old-account'))
        ..write('{}');
      await request.response.close();
    } catch (_) {}
    expect((await login).user, isNull);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(await saved(), isNot(contains('old-account')));
  });

  test('the session check has three answers', () async {
    for (final (code, answer) in [(200, true), (401, false), (403, false)]) {
      api.online = code;
      expect(await HttpFunctionsRepository.yakiProCheckOnline(), answer);
    }
    for (final code in [null, 500, 502, 404]) {
      api.online = code;
      expect(await HttpFunctionsRepository.yakiProCheckOnline(), isNull);
    }
  });
}
