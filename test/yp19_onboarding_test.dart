import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/common/responsive.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/metadata_cubit/metadata_cubit.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import 'package:yaki_pro/views/pricing/widgets/identity_onboarding_view.dart';

const IdentityWallet _created = (
  lightningAddress: 'test@example.invalid',
  nwc: 'synthetic-secret',
  reason: null,
  rejected: false,
);
const IdentityWallet _uncertain = (
  lightningAddress: null,
  nwc: null,
  reason: null,
  rejected: false,
);

void main() {
  late List<String> calls;
  late IdentityWallet wallet;
  late bool failSave;
  late bool failCheck;
  late bool ownsWallet;
  late Future<void> Function() mark;
  late int skips;
  late Object owner;

  setUp(() {
    calls = [];
    wallet = _created;
    failSave = false;
    failCheck = false;
    ownsWallet = false;
    mark = () async {};
    skips = 0;
    owner = Object();
    metadataCubit = MetadataCubit();
    yakiProAuthCubit = YakiProAuthCubit();
  });

  tearDown(() async {
    await metadataCubit.close();
    await yakiProAuthCubit.close();
  });

  Finder field(int index) => find.byType(TextField).at(index);

  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
  }

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const available = (available: true, owned: false, reason: null);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => ResponsiveBreakpoints.builder(
            breakpoints: kResponsiveBreakpoints,
            child: Material(child: child!),
          ),
          home: IdentityOnboardingView(
            onDone: () {},
            onSkip: () => skips++,
            services: IdentityOnboardingServices(
              owner: () => (owner, 'synthetic-owner'),
              checkUsername: (_) async {
                calls.add('check-name');
                if (failCheck) throw StateError('offline');
                return available;
              },
              checkNip05: (_) async {
                calls.add('check-nip05');
                return available;
              },
              checkWallet: (_) async => ownsWallet
                  ? (available: false, owned: true, reason: null)
                  : available,
              claimUsername: (_) async {
                calls.add('username');
                return null;
              },
              claimNip05: (_, _) async {
                calls.add('nip05');
                return null;
              },
              createWallet: (name) async {
                calls.add('wallet:$name');
                return wallet;
              },
              saveWallet: (_, _, _) async {
                if (failSave) throw StateError('storage');
              },
              publish: (_, lud16) async => calls.add('publish:$lud16'),
              markOnboarded: () {
                calls.add('mark');
                return mark();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(field(0), 'synthetic');
    await settle(tester);
  }

  bool canClaim(WidgetTester tester) =>
      tester
          .widget<TextButton>(
            find.widgetWithText(TextButton, t.onboarding_claim),
          )
          .onPressed !=
      null;

  Future<void> claim(WidgetTester tester) async {
    await tester.tap(find.text(t.onboarding_claim));
    await settle(tester);
  }

  Iterable<String> wallets() => calls.where((c) => c.startsWith('wallet:'));

  testWidgets('an uncertain wallet can be left out, never created twice', (
    tester,
  ) async {
    wallet = _uncertain;
    await open(tester);
    await claim(tester);
    expect(find.text(t.onboarding_wallet_uncertain), findsOneWidget);
    expect(canClaim(tester), isFalse);

    await tester.enterText(field(2), 'othername');
    await settle(tester);
    expect(canClaim(tester), isFalse);

    await tester.enterText(field(2), '');
    await settle(tester);
    expect(find.text(t.onboarding_wallet_uncertain), findsNothing);
    await claim(tester);
    expect(find.text(t.onboarding_done_title), findsOneWidget);
    expect(wallets(), ['wallet:synthetic']);
    expect(calls.where((c) => c == 'username').length, 1);
    expect(calls, contains('publish:'));
  });

  testWidgets('a wallet found to be ours is used, not created again', (
    tester,
  ) async {
    wallet = _uncertain;
    await open(tester);
    await claim(tester);
    expect(find.text(t.onboarding_claim_failed), findsNothing);

    ownsWallet = true;
    await tester.enterText(field(2), 'other');
    await tester.enterText(field(2), 'synthetic2');
    await settle(tester);
    expect(find.text(t.onboarding_wallet_uncertain), findsNothing);
    await claim(tester);
    expect(find.text(t.onboarding_done_title), findsOneWidget);
    expect(wallets(), ['wallet:synthetic']);
    expect(calls, contains('publish:synthetic2@wallet.yakihonne.com'));
  });

  testWidgets('a wallet that could not be saved stays visible to the end', (
    tester,
  ) async {
    failSave = true;
    await open(tester);
    await claim(tester);
    await tester.enterText(field(2), '');
    await settle(tester);
    await claim(tester);
    expect(find.text(t.onboarding_done_title), findsOneWidget);
    expect(find.text(t.onboarding_wallet_backup), findsOneWidget);
    expect(wallets().length, 1);
  });

  testWidgets('a refused name can be changed and tried again', (tester) async {
    wallet = (
      lightningAddress: null,
      nwc: null,
      reason: 'reserved name',
      rejected: true,
    );
    await open(tester);
    await claim(tester);
    expect(find.text('reserved name'), findsOneWidget);
    expect(find.text(t.onboarding_wallet_uncertain), findsNothing);
    expect(canClaim(tester), isFalse);

    wallet = _created;
    await tester.enterText(field(2), 'othername');
    await settle(tester);
    await claim(tester);
    expect(find.text(t.onboarding_done_title), findsOneWidget);
    expect(wallets(), ['wallet:synthetic', 'wallet:othername']);
  });

  testWidgets('a failed check can be tried again without editing', (
    tester,
  ) async {
    failCheck = true;
    await open(tester);
    expect(canClaim(tester), isFalse);
    final nip05Checks = calls.where((c) => c == 'check-nip05').length;

    await tester.tap(find.text(t.checkout_retry));
    await settle(tester);
    expect(find.text(t.checkout_retry), findsOneWidget);

    failCheck = false;
    await tester.tap(find.text(t.checkout_retry));
    await settle(tester);
    expect(find.text(t.checkout_retry), findsNothing);
    expect(find.text(t.onboarding_claim_failed), findsNothing);
    expect(canClaim(tester), isTrue);
    expect(calls.where((c) => c == 'check-nip05').length, nip05Checks);
  });

  testWidgets('Maybe later leaves at once, also when offline', (tester) async {
    final pending = Completer<void>();
    mark = () => pending.future;
    await open(tester);
    await tester.tap(find.text(t.onboarding_maybe_later));
    expect(skips, 1);
    expect(calls.last, 'mark');
    pending.completeError(StateError('offline'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Maybe later does nothing for another account', (tester) async {
    await open(tester);
    owner = Object();
    await tester.tap(find.text(t.onboarding_maybe_later));
    expect(skips, 0);
    expect(calls, isNot(contains('mark')));
  });
}
