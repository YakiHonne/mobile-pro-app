import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/common/responsive.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/metadata_cubit/metadata_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/views/pricing/widgets/identity_onboarding_view.dart';

void main() {
  late Object owner;
  late String key;
  late List<String> calls;
  Completer<IdentityWallet>? walletPending;
  bool failSave = false;
  bool failCheck = false;
  bool failPublish = false;
  bool failMark = false;
  bool failNip = false;
  late IdentityOnboardingServices services;

  setUp(() {
    owner = Object();
    key = 'synthetic-owner';
    calls = [];
    walletPending = null;
    failSave = false;
    failCheck = false;
    failPublish = false;
    failMark = false;
    failNip = false;
    metadataCubit = MetadataCubit();
    yakiProAuthCubit = YakiProAuthCubit();
    services = IdentityOnboardingServices(
      owner: () => (owner, key),
      checkUsername: (_) async {
        if (failCheck) throw StateError('synthetic availability failure');
        return (available: true, owned: false, reason: null);
      },
      checkNip05: (_) async => (available: true, owned: false, reason: null),
      checkWallet: (_) async => (available: true, owned: false, reason: null),
      claimUsername: (_) async {
        calls.add('username');
        return null;
      },
      claimNip05: (_, pubkey) async {
        calls.add('nip05:$pubkey');
        return failNip ? 'synthetic refusal' : null;
      },
      createWallet: (_) async {
        calls.add('wallet');
        return walletPending == null
            ? (
                lightningAddress: 'test@example.invalid',
                nwc: 'synthetic-secret',
                reason: null,
                rejected: false,
              )
            : await walletPending!.future;
      },
      saveWallet: (_, _, pubkey) async {
        calls.add('save:$pubkey');
        if (failSave) throw StateError('synthetic storage failure');
      },
      publish: (_, _) async {
        calls.add('publish');
        if (failPublish) throw StateError('synthetic publication failure');
      },
      markOnboarded: () async {
        calls.add('mark');
        if (failMark) throw StateError('synthetic mark failure');
      },
    );
  });
  tearDown(() async {
    await metadataCubit.close();
    await yakiProAuthCubit.close();
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(800, 600),
    double scale = 1,
    double inset = 0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: Material(child: child!),
          ),
          home: MediaQuery(
            data: MediaQueryData(
              size: size,
              viewInsets: EdgeInsets.only(bottom: inset),
              textScaler: TextScaler.linear(scale),
            ),
            child: IdentityOnboardingView(
              onDone: () {},
              onSkip: () {},
              services: services,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('onboarding-name')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('onboarding-name')),
        matching: find.byType(TextField),
      ),
      'synthetic',
    );
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
  }

  Future<void> claim(WidgetTester tester) async {
    await tester.scrollUntilVisible(
      find.text(t.onboarding_claim),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text(t.onboarding_claim));
    await tester.pump();
  }

  testWidgets('synthetic success follows owner and completes in order', (
    tester,
  ) async {
    await open(tester);
    await claim(tester);
    await tester.pump();
    expect(calls, [
      'username',
      'wallet',
      'save:synthetic-owner',
      'nip05:synthetic-owner',
      'publish',
      'mark',
    ]);
    expect(find.text(t.onboarding_done_title), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('storage failure retains backup and blocks duplicate creation', (
    tester,
  ) async {
    failSave = true;
    await open(tester);
    await claim(tester);
    await tester.pump();
    expect(calls, ['username', 'wallet', 'save:synthetic-owner']);
    expect(find.text(t.onboarding_wallet_backup), findsOneWidget);
    expect(find.text(t.onboarding_claim_failed), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(t.onboarding_claim),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, t.onboarding_claim),
          )
          .onPressed,
      isNull,
    );
    expect(calls.where((c) => c == 'wallet').length, 1);
  });

  testWidgets(
    'account change during wallet creation stores under captured owner and stops',
    (tester) async {
      walletPending = Completer<IdentityWallet>();
      await open(tester);
      await claim(tester);
      owner = Object();
      key = 'different-owner';
      walletPending!.complete((
        lightningAddress: 'test@example.invalid',
        nwc: 'synthetic-secret',
        reason: null,
        rejected: false,
      ));
      await tester.pump();
      expect(calls, ['username', 'wallet', 'save:synthetic-owner']);
      expect(find.text(t.onboarding_done_title), findsNothing);
    },
  );

  testWidgets('partial NIP-05 refusal keeps wallet backup and stops', (
    tester,
  ) async {
    failNip = true;
    await open(tester);
    await claim(tester);
    await tester.pump();
    expect(calls, [
      'username',
      'wallet',
      'save:synthetic-owner',
      'nip05:synthetic-owner',
    ]);
    expect(find.text(t.onboarding_wallet_backup), findsOneWidget);
    expect(find.text(t.onboarding_done_title), findsNothing);
  });

  testWidgets(
    'late wallet result after disposal is stored for captured owner',
    (tester) async {
      walletPending = Completer<IdentityWallet>();
      await open(tester);
      await claim(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      walletPending!.complete((
        lightningAddress: 'test@example.invalid',
        nwc: 'synthetic-secret',
        reason: null,
        rejected: false,
      ));
      await tester.pump();
      expect(calls, ['username', 'wallet', 'save:synthetic-owner']);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('availability failure blocks claims', (tester) async {
    failCheck = true;
    await open(tester);
    expect(find.text(t.onboarding_claim_failed), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(t.onboarding_claim),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, t.onboarding_claim),
          )
          .onPressed,
      isNull,
    );
    expect(calls, isEmpty);
  });

  testWidgets('publication failure retains backup and does not mark complete', (
    tester,
  ) async {
    failPublish = true;
    await open(tester);
    await claim(tester);
    await tester.pump();
    expect(calls, [
      'username',
      'wallet',
      'save:synthetic-owner',
      'nip05:synthetic-owner',
      'publish',
    ]);
    expect(find.text(t.onboarding_wallet_backup), findsOneWidget);
    expect(find.text(t.onboarding_done_title), findsNothing);
  });

  testWidgets('mark failure does not report completion', (tester) async {
    failMark = true;
    await open(tester);
    await claim(tester);
    await tester.pump();
    expect(calls.last, 'mark');
    expect(find.text(t.onboarding_done_title), findsNothing);
    expect(find.text(t.onboarding_claim_failed), findsOneWidget);
  });

  testWidgets('inset form retains invalid input and blocks claim', (
    tester,
  ) async {
    await open(tester, size: const Size(360, 300), inset: 100, scale: 1.5);
    final field = find.descendant(
      of: find.byKey(const ValueKey('onboarding-name')),
      matching: find.byType(TextField),
    );
    await tester.enterText(field, 'bad name!');
    await tester.pump(const Duration(milliseconds: 600));
    await tester.scrollUntilVisible(
      find.text(t.onboarding_username_invalid),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(t.onboarding_username_invalid), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(t.onboarding_claim),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, t.onboarding_claim),
          )
          .onPressed,
      isNull,
    );
    await tester.scrollUntilVisible(
      field,
      -150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<TextField>(field).controller!.text, 'bad name!');
    expect(calls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('short narrow form scrolls with large text', (tester) async {
    await open(tester, size: const Size(360, 240), scale: 2);
    await tester.scrollUntilVisible(
      find.text(t.onboarding_claim),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  for (final (label, size, scale) in <(String, Size, double)>[
    ('phone', Size(390, 844), 1.5),
    ('tablet', Size(834, 1112), 2),
    ('desktop pane', Size(600, 700), 2),
  ]) {
    testWidgets('$label onboarding stays operable with enlarged text', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await open(tester, size: size, scale: scale);
      await claim(tester);
      await tester.pump();
      expect(calls.last, 'mark');
      expect(find.text(t.onboarding_done_title), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }
}
