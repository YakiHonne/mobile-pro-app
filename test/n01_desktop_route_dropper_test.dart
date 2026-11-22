import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/desktop/desktop_route_dropper.dart';
import 'package:yaki_pro/logic/settings_cubit/identity_storage_failure.dart';
import 'package:yaki_pro/views/startup/identity_storage_failure_screen.dart';

class _RecordingBinding implements WidgetsBinding {
  final observers = <WidgetsBindingObserver>[];

  @override
  void addObserver(WidgetsBindingObserver observer) => observers.add(observer);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'startup installs exclusion before initialization and retains it on failure',
    () async {
      final binding = _RecordingBinding();
      final pending = Completer<void>();
      final startup = initializeWithRouteExclusion(
        binding: binding,
        isDesktop: true,
        initialize: () {
          expect(binding.observers, hasLength(1));
          return pending.future;
        },
      );
      expect(binding.observers, hasLength(1));
      expect(
        await binding.observers.single.didPushRouteInformation(
          RouteInformation(uri: Uri.parse('/early')),
        ),
        isTrue,
      );
      pending.completeError(StateError('synthetic failure'));
      await expectLater(startup, throwsStateError);
      expect(
        await binding.observers.single.didPushRouteInformation(
          RouteInformation(uri: Uri.parse('/after-failure')),
        ),
        isTrue,
      );

      final mobile = _RecordingBinding();
      await initializeWithRouteExclusion(
        binding: mobile,
        isDesktop: false,
        initialize: () async {},
      );
      expect(mobile.observers, isEmpty);
    },
  );

  test(
    'independent exclusions consume concurrent deliveries and retries',
    () async {
      final bindings = [_RecordingBinding(), _RecordingBinding()];
      for (final binding in bindings) {
        await initializeWithRouteExclusion(
          binding: binding,
          isDesktop: true,
          initialize: () async {},
        );
      }
      final routes = [
        Uri(),
        Uri.parse('/repeated'),
        Uri.parse('/repeated'),
        Uri.parse('https://example.invalid/%25?token=synthetic'),
        Uri(path: '/${'x' * 4096}'),
      ];
      final results = await Future.wait([
        for (final binding in bindings)
          for (final uri in routes)
            binding.observers.single.didPushRouteInformation(
              RouteInformation(uri: uri),
            ),
      ]);
      expect(results, everyElement(isTrue));
      // An explicit redelivery is consumed too; no forwarding owner is involved.
      expect(
        await bindings.first.observers.single.didPushRouteInformation(
          RouteInformation(uri: routes[1]),
        ),
        isTrue,
      );
    },
  );

  testWidgets('storage failure app ignores a cold desktop route', (
    tester,
  ) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue = '/incoming';
    addTearDown(
      tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
    );
    await tester.pumpWidget(
      const IdentityStorageFailureApp(
        reason: IdentityStorageFailureReason.unavailable,
      ),
    );
    await tester.pumpAndSettle();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(navigator.canPop(), isFalse);
    expect(
      ModalRoute.of(tester.element(find.byType(Scaffold)))!.settings.name,
      '/',
    );
  });

  testWidgets('cold route selection excludes desktop and preserves mobile', (
    tester,
  ) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue = '/incoming';
    addTearDown(
      tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
    );
    final generated = <String?>[];
    Widget app(bool desktop) => MaterialApp(
      key: UniqueKey(),
      onGenerateInitialRoutes: initialRoutesForPlatform(
        isDesktop: desktop,
        rootBuilder: (_) => const Text('desktop root'),
      ),
      onGenerateRoute: (settings) {
        generated.add(settings.name);
        return MaterialPageRoute<void>(
          builder: (_) => Text(settings.name ?? 'null'),
        );
      },
    );
    await tester.pumpWidget(app(true));
    expect(generated, isEmpty);
    expect(find.text('desktop root'), findsOneWidget);
    generated.clear();
    await tester.pumpWidget(app(false));
    expect(generated, ['/', '/incoming']);
  });

  testWidgets(
    'desktop platform routes are discarded before navigator handling',
    (tester) async {
      final dropper = DesktopRouteDropper();
      tester.binding.addObserver(dropper);
      addTearDown(() => tester.binding.removeObserver(dropper));
      Future<void> routeInformation(String location) async {
        final response = await tester.binding.defaultBinaryMessenger
            .handlePlatformMessage(
              'flutter/navigation',
              const JSONMethodCodec().encodeMethodCall(
                MethodCall('pushRouteInformation', {'location': location}),
              ),
              null,
            );
        expect(const JSONMethodCodec().decodeEnvelope(response!), isTrue);
      }

      // A route arriving while initialization is still pending is consumed.
      await routeInformation('/early');
      final navigator = GlobalKey<NavigatorState>();
      var generated = 0;
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          initialRoute: '/',
          onGenerateRoute: (settings) {
            generated++;
            return MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('signed out fixture')),
            );
          },
        ),
      );
      expect(generated, 1);
      for (final route in [
        '/synthetic',
        'nostr:synthetic',
        '/synthetic?token=fake',
      ]) {
        expect(await tester.binding.handlePushRoute(route), isTrue);
      }
      await routeInformation('/synthetic?token=fake');
      await tester.pumpAndSettle();
      expect(generated, 1);
      expect(navigator.currentState!.canPop(), isFalse);
      expect(find.text('signed out fixture'), findsOneWidget);
      // Internal navigation and platform Back continue to work.
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('internal fixture')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('internal fixture'), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.text('signed out fixture'), findsOneWidget);
    },
  );
}
