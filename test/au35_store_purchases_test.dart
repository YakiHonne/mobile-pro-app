import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/billing_client_wrappers.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/logic/checkout_cubit/checkout_cubit.dart';
import 'package:yaki_pro/logic/checkout_cubit/store_purchases.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/repositories/store_purchase_api.dart';
import 'package:yaki_pro/utils/desktop_platform.dart';
import 'package:yaki_pro/utils/utils.dart';

import 'au35_fakes.dart';

const _refused = (status: 402, body: {'appleStatus': 'jws_expired'});
const _down = (status: 503, body: 'down');

void main() {
  late World world;
  FakeStore store() => world.store;
  FakeServer server() => world.server;

  void check(
    String name,
    Future<void> Function(WidgetTester tester) body, {
    List<MobileStore> on = MobileStore.values,
  }) {
    for (final platform in on) {
      testWidgets('${platform.name}: $name', (tester) async {
        world = World(platform);
        addTearDown(world.dispose);
        await body(tester);
        storePurchases.stop();
      });
    }
  }

  Future<CheckoutCubit> tapBuy(WidgetTester tester) async {
    final checkout = world.checkout();
    unawaited(checkout.start());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    return checkout;
  }

  group('checkout', () {
    check('a normal purchase gives the plan and is closed', (tester) async {
      final checkout = await tapBuy(tester);
      expect(checkout.state, isPhase(CheckoutPhase.paying));
      expect(store().sold.single.applicationUserName, aliceToken);
      store().deliver(purchase('1'));
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      expect(server().receipts, [(alice, 'receipt-1')]);
      expect(store().closed, ['1']);
      expect(world.includedServices, 1);
      await checkout.close();
      await tester.pump();
      expect(server().receipts, hasLength(1));
    });

    check('no answer keeps the purchase open and says so', (tester) async {
      server().onValidate = (_, _) => _down;
      final checkout = await tapBuy(tester);
      store().deliver(purchase('1'));
      await tester.pump();
      expect(checkout.state, isWaitingFor(CheckoutWait.server));
      expect(store().closed, isEmpty);

      await checkout.checkAgain();
      expect(checkout.state, isWaitingFor(CheckoutWait.server));
      expect(store().sold, hasLength(1));

      server().onValidate = null;
      await tester.pump(CheckoutCubit.recheckDelay);
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      expect(store().closed, ['1']);
      expect(store().sold, hasLength(1));
      await checkout.close();
    });

    check('"Check again" confirms the plan', (tester) async {
      final checkout = await tapBuy(tester);
      server().isDown = true;
      store().deliver(purchase('1'));
      await tester.pump();
      expect(checkout.state, isWaitingFor(CheckoutWait.server));
      server().isDown = false;
      await checkout.checkAgain();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      expect(store().closed, ['1']);
      await checkout.close();
    });

    check('"Check again" never buys, also when the store list is empty', (
      tester,
    ) async {
      final checkout = await tapBuy(tester);
      server().isDown = true;
      store().updates.add([purchase('1')]);
      await tester.pump();
      expect(checkout.state, isWaitingFor(CheckoutWait.server));
      server().isDown = false;
      await checkout.checkAgain();
      expect(checkout.state, isWaitingFor(CheckoutWait.server));
      server().plans[alice] = 'premium';
      await checkout.checkAgain();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      expect(store().sold, hasLength(1));
      await checkout.close();
    });

    check('a refusal ends the checkout', (tester) async {
      server().onValidate = (_, _) => _refused;
      final checkout = await tapBuy(tester);
      store().deliver(purchase('1'));
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.failed));
      expect(checkout.state.error, t.pricing_error_validation);
      // Google refunds a purchase that is never acknowledged.
      final isApple = debugMobileStore == MobileStore.apple;
      expect(store().closed, isApple ? ['1'] : isEmpty);
      await checkout.close();
    });

    check('a store that stays silent is not called "not charged"', (
      tester,
    ) async {
      final checkout = await tapBuy(tester);
      await tester.pump(CheckoutCubit.storeTimeout);
      expect(checkout.state, isWaitingFor(CheckoutWait.store));
      expect(checkout.state.error, isEmpty);

      store().deliver(purchase('1'));
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      await checkout.close();
    });

    check('cancelling late still closes the screen', (tester) async {
      final checkout = await tapBuy(tester);
      await tester.pump(CheckoutCubit.storeTimeout);
      store().updates.add([purchase('1', status: PurchaseStatus.canceled)]);
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.cancelled));
      expect(store().closed, isEmpty);
      await checkout.close();
    });

    check('a late store error ends the wait', (tester) async {
      final sheet = Completer<bool>();
      store().onBuy = (_) => sheet.future;
      final checkout = world.checkout();
      unawaited(checkout.start());
      await tester.pump(CheckoutCubit.storeTimeout);
      expect(checkout.state, isWaitingFor(CheckoutWait.store));
      sheet.complete(false);
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.failed));
      await checkout.close();
    });

    check('a pending payment shows as pending, then gives the plan', (
      tester,
    ) async {
      final checkout = await tapBuy(tester);
      store().deliver(purchase('1', isUnpaid: true));
      await tester.pump();
      expect(checkout.state, isWaitingFor(CheckoutWait.pending));
      expect(server().receipts, isEmpty);
      await tester.pump(CheckoutCubit.storeTimeout);
      expect(checkout.state, isWaitingFor(CheckoutWait.pending));

      store().open.clear();
      store().deliver(purchase('1'));
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      await checkout.close();
    });

    check('a payment that finishes without an event is found', (tester) async {
      final checkout = await tapBuy(tester);
      store().updates.add([purchase('1', isUnpaid: true)]);
      await tester.pump();
      store().hold(purchase('1'));
      await tester.pump(CheckoutCubit.recheckDelay);
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      await checkout.close();
    });

    check('a pending purchase is not bought again', (tester) async {
      store().hold(purchase('1', isUnpaid: true));
      final checkout = await tapBuy(tester);
      expect(checkout.state, isWaitingFor(CheckoutWait.pending));
      expect(store().sold, isEmpty);
      await checkout.close();
    }, on: [MobileStore.google]);

    check('an earlier paid purchase gives the plan without a new charge', (
      tester,
    ) async {
      store().hold(purchase('1'));
      final checkout = await tapBuy(tester);
      expect(checkout.state, isPhase(CheckoutPhase.success));
      expect(store().sold, isEmpty);
      expect(store().closed, ['1']);
      await checkout.close();
    });

    check('nothing is sold while an earlier payment is unconfirmed', (
      tester,
    ) async {
      server().isDown = true;
      store().hold(purchase('1', product: creator));
      final checkout = await tapBuy(tester);
      expect(checkout.state, isWaitingFor(CheckoutWait.server));
      expect(store().sold, isEmpty);
      await checkout.close();
    });

    check('an ended purchase does not block for ever', (tester) async {
      server().onValidate = (receipt, _) =>
          receipt == 'receipt-old' ? _down : _ok(server());
      store().hold(
        purchase('old'),
        expiresAt: DateTime.now().subtract(const Duration(days: 4)),
      );
      final checkout = await tapBuy(tester);
      expect(store().closed, ['old']);
      expect(store().sold, hasLength(1));
      await checkout.close();
    }, on: [MobileStore.apple]);

    check('a refused old purchase makes way for a new one', (tester) async {
      server().onValidate = (_, _) => _refused;
      store().hold(purchase('old'));
      final checkout = await tapBuy(tester);
      expect(store().closed, ['old']);
      expect(store().sold, hasLength(1));
      // iOS sends unfinished purchases again.
      store().updates.add([purchase('old')]);
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.paying));
      await checkout.close();
    }, on: [MobileStore.apple]);

    check("another account's open purchase is left alone", (tester) async {
      store().hold(purchase('1', tag: bobToken));
      final checkout = await tapBuy(tester);
      expect(checkout.state, isPhase(CheckoutPhase.failed));
      expect(checkout.state.error, t.pricing_restore_other_account);
      expect(server().receipts, isEmpty);
      expect(store().closed, isEmpty);
      expect(store().sold, isEmpty);
      await checkout.close();
    });

    check("another account's purchase never gives this account the plan", (
      tester,
    ) async {
      final checkout = await tapBuy(tester);
      store().deliver(purchase('1', tag: bobToken));
      await tester.pump();
      expect(checkout.state.error, t.pricing_restore_other_account);
      expect(server().receipts, isEmpty);
      expect(store().closed, isEmpty);
      await checkout.close();
    });

    check('other purchases are not closed unchecked', (tester) async {
      final checkout = world.checkout();
      store().deliver(purchase('early', product: creator, tag: null));
      await tester.pump();
      await checkout.start();
      store().deliver(purchase('other', product: creator, tag: null));
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.paying));
      expect(store().closed, isEmpty);
      expect(server().receipts, isEmpty);
      await checkout.close();
      await tester.pump();
      expect(store().closed, isEmpty);
    });

    check('the store finds an unfinished purchase at the tap', (tester) async {
      store().onBuy = (_) async {
        if (store().open.isEmpty && server().receipts.isEmpty) {
          store().hold(purchase('1'));
          throw PlatformException(code: 'storekit_duplicate_product_object');
        }
        return true;
      };
      final checkout = await tapBuy(tester);
      expect(checkout.state, isPhase(CheckoutPhase.success));
      expect(server().receipts, [(alice, 'receipt-1')]);
      expect(store().sold, hasLength(1));
      await checkout.close();
    }, on: [MobileStore.apple]);

    check('nothing is sold while our server is down', (tester) async {
      server().isDown = true;
      final checkout = await tapBuy(tester);
      expect(checkout.state, isPhase(CheckoutPhase.failed));
      expect(checkout.state.error, t.pricing_error_server_down);
      expect(store().sold, isEmpty);

      server().isDown = false;
      unawaited(checkout.start());
      await tester.pump();
      expect(store().sold, hasLength(1));
      store().deliver(purchase('1'));
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      await checkout.close();
    });

    check('a purchase stays possible without a token', (tester) async {
      server().hasToken = false;
      final checkout = await tapBuy(tester);
      expect(store().sold.single.applicationUserName, isNull);
      store().deliver(purchase('1', tag: null));
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      await checkout.close();
    });

    check('an expired login is renewed before the receipt is sent', (
      tester,
    ) async {
      final checkout = await tapBuy(tester);
      server().isExpired = true;
      store().deliver(purchase('1'));
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      expect(server().renewals, 1);
      await checkout.close();
    });
  });

  group('after the screen is closed', () {
    check('a purchase that arrives late is checked', (tester) async {
      storePurchases.start();
      final checkout = await tapBuy(tester);
      await tester.pump(CheckoutCubit.storeTimeout);
      await checkout.close();
      store().deliver(purchase('1'));
      await tester.pump();
      expect(server().receipts, [(alice, 'receipt-1')]);
      expect(store().closed, ['1']);
      expect(world.activations, 1);
      expect(yakiProAuthCubit.state.user?.plan, 'premium');
    });

    check('an unanswered purchase is tried again by itself', (tester) async {
      storePurchases.start();
      server().onValidate = (_, _) => _down;
      final checkout = await tapBuy(tester);
      store().deliver(purchase('1'));
      await tester.pump();
      await checkout.close();
      await tester.pump();
      expect(store().closed, isEmpty);
      server().onValidate = null;
      await tester.pump(StorePurchases.retryDelays.first);
      await tester.pump();
      expect(store().closed, ['1']);
      expect(world.activations, 1);
    });

    check('closing while the server is being asked keeps the result', (
      tester,
    ) async {
      storePurchases.start();
      final answer = Completer<void>();
      server().validateDelay = answer.future;
      final checkout = await tapBuy(tester);
      store().deliver(purchase('1'));
      await tester.pump();
      final closing = checkout.close();
      await tester.pump();
      answer.complete();
      await tester.pump();
      await closing;
      expect(store().closed, ['1']);
      expect(server().receipts, hasLength(1));
      expect(yakiProAuthCubit.state.user?.plan, 'premium');
    });

    check('the next start of the app gives the plan', (tester) async {
      final checkout = await tapBuy(tester);
      server().isDown = true;
      store().deliver(purchase('1'));
      await tester.pump();
      await checkout.close();
      expect(store().closed, isEmpty);

      server().isDown = false;
      world.openApp();
      storePurchases.start();
      await tester.pump();
      expect(server().receipts, [(alice, 'receipt-1')]);
      expect(store().closed, ['1']);
    });

    check('a pending purchase waits for its payment', (tester) async {
      store().hold(purchase('1', isUnpaid: true));
      storePurchases.start();
      await tester.pump();
      expect(server().receipts, isEmpty);
      store().open.clear();
      store().hold(purchase('1'));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(store().closed, ['1']);
    });

    check('a purchase that failed to close is closed later', (tester) async {
      store().isCloseBroken = true;
      store().hold(purchase('1'));
      storePurchases.start();
      await tester.pump();
      expect(store().closed, isEmpty);
      store().isCloseBroken = false;
      await tester.pump(StorePurchases.retryDelays.first);
      await tester.pump();
      expect(store().closed, ['1']);
      expect(server().receipts, hasLength(2));
    });

    check('plans are sent in the order they were bought', (tester) async {
      server().onValidate = (receipt, _) =>
          receipt == 'receipt-first' ? _down : _ok(server());
      store()
        ..hold(purchase('second', at: 2000000000000))
        ..hold(purchase('first', product: creator, at: 1999999999999));
      storePurchases.start();
      await tester.pump();
      expect(server().receipts, [(alice, 'receipt-first')]);
      server().onValidate = null;
      await tester.pump(StorePurchases.retryDelays.first);
      await tester.pump();
      expect(server().receipts.map((r) => r.$2), [
        'receipt-first',
        'receipt-first',
        'receipt-second',
      ]);
      expect(server().plans[alice], 'premium');
    });

    check('a renewal is quiet', (tester) async {
      server().plans[alice] = 'premium';
      await world.auth.refreshSubscriptionStatus();
      final quiet = StorePurchases(
        api: StorePurchaseApi(request: server().request),
        readOpen: store().readOpen,
        onActivated: () => world.activations++,
      );
      store().hold(purchase('1'));
      await quiet.checkOpen();
      expect(store().closed, ['1']);
      expect(world.activations, 0);
    });
  });

  group('accounts', () {
    check('a late purchase waits for the account that paid', (tester) async {
      storePurchases.start();
      final checkout = await tapBuy(tester);
      server().isDown = true;
      store().deliver(purchase('1'));
      await tester.pump();
      await checkout.close();

      world.auth.signOut();
      await tester.pump();
      server().isDown = false;
      world.auth.signIn(bob);
      await tester.pump();
      expect(server().receipts, isEmpty);
      expect(store().closed, isEmpty);
      expect(server().plans, isEmpty);

      world.auth.signOut();
      await tester.pump();
      world.auth.signIn(alice);
      await tester.pump();
      expect(server().receipts, [(alice, 'receipt-1')]);
      expect(server().plans, {alice: 'premium'});
    });

    check('the same without a token from the server', (tester) async {
      server().hasToken = false;
      storePurchases.start();
      final checkout = await tapBuy(tester);
      server().isDown = true;
      store().deliver(purchase('1', tag: null));
      await tester.pump();
      await checkout.close();

      world.auth.signOut();
      server().isDown = false;
      world.openApp();
      storePurchases.start();
      world.auth.signIn(bob);
      await tester.pump();
      expect(server().receipts, isEmpty);

      final bobs = await tapBuy(tester);
      expect(bobs.state.error, t.pricing_restore_other_account);
      await bobs.close();

      world.auth.signOut();
      await tester.pump();
      world.auth.signIn(alice);
      await tester.pump();
      expect(server().receipts, [(alice, 'receipt-1')]);
    });

    check('a purchase of unknown origin is left for Restore', (tester) async {
      store().hold(purchase('1', tag: null));
      storePurchases.start();
      await tester.pump();
      expect(server().receipts, isEmpty);
      expect(store().closed, isEmpty);
    });

    check("a receipt is never sent with another account's login", (
      tester,
    ) async {
      server().session = bob;
      store().hold(purchase('1'));
      storePurchases.start();
      await tester.pump();
      expect(server().renewals, 1);
      expect(server().receipts, [(alice, 'receipt-1')]);
    });

    check('switching account while the server is asked closes nothing', (
      tester,
    ) async {
      final answer = Completer<void>();
      server().validateDelay = answer.future;
      store().hold(purchase('1'));
      storePurchases.start();
      await tester.pump();
      world.auth.signIn(bob);
      answer.complete();
      await tester.pump();
      expect(store().closed, isEmpty);
      expect(world.activations, 0);
    });

    check('nobody signed in means nothing is sent', (tester) async {
      world.auth.signOut();
      store().hold(purchase('1'));
      storePurchases.start();
      await tester.pump();
      expect(server().receipts, isEmpty);
      expect(server().statusReads, 0);
    });
  });

  group('found by the audit', () {
    check('a refusal after a wait is shown', (tester) async {
      server().onValidate = (_, _) => _down;
      final checkout = await tapBuy(tester);
      store().deliver(purchase('1'));
      await tester.pump();
      expect(checkout.state, isWaitingFor(CheckoutWait.server));
      server().onValidate = (_, _) => _refused;
      await tester.pump(CheckoutCubit.recheckDelay);
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.failed));
      expect(checkout.state.error, t.pricing_error_validation);
      await checkout.close();
    });

    check('nothing is sold when the store cannot be read', (tester) async {
      store().isOpenListBroken = true;
      final checkout = await tapBuy(tester);
      expect(store().sold, isEmpty);
      expect(checkout.state, isPhase(CheckoutPhase.failed));
      await checkout.close();
    });

    check('an unreadable store is not "nothing to restore"', (tester) async {
      store().isOpenListBroken = true;
      RestoreOutcome? outcome;
      unawaited(subscriptionCubit.restorePurchases().then((o) => outcome = o));
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
      expect(outcome, RestoreOutcome.failed);
    });

    check('an unreadable store is read again later', (tester) async {
      store()
        ..isOpenListBroken = true
        ..hold(purchase('1'));
      storePurchases.start();
      await tester.pump();
      store().isOpenListBroken = false;
      await tester.pump(StorePurchases.retryDelays.first);
      await tester.pump();
      expect(store().closed, ['1']);
    });

    test('a failed Google query is an error, not an empty list', () {
      PurchasesResultWrapper result(BillingResponse code) =>
          PurchasesResultWrapper(
            // What the plugin always says here.
            responseCode: BillingResponse.ok,
            billingResult: BillingResultWrapper(responseCode: code),
            purchasesList: const [],
          );
      expect(
        StorePurchases.openAndroidPurchases(result(BillingResponse.ok)),
        isEmpty,
      );
      expect(
        () => StorePurchases.openAndroidPurchases(
          result(BillingResponse.serviceDisconnected),
        ),
        throwsA(isA<InAppPurchaseException>()),
      );
    });

    check("someone else's cancelled tap does not take a pending payment", (
      tester,
    ) async {
      server().hasToken = false;
      storePurchases.start();
      final checkout = await tapBuy(tester);
      store().updates.add([purchase('1', tag: null, isUnpaid: true)]);
      await tester.pump();
      expect(checkout.state, isWaitingFor(CheckoutWait.pending));
      await checkout.close();
      world.auth.signOut();
      await tester.pump();
      world.auth.signIn(bob);
      final bobs = await tapBuy(tester);
      store().updates.add([
        purchase('2', tag: null, status: PurchaseStatus.canceled),
      ]);
      await tester.pump();
      await bobs.close();
      store().deliver(purchase('1', tag: null));
      await tester.pump();
      expect(server().receipts, isEmpty);
      world.auth.signOut();
      await tester.pump();
      world.auth.signIn(alice);
      await tester.pump();
      expect(server().receipts, [(alice, 'receipt-1')]);
    });

    check("another account's pending payment stops the sale", (tester) async {
      store().hold(purchase('1', tag: bobToken, isUnpaid: true));
      final checkout = await tapBuy(tester);
      expect(store().sold, isEmpty);
      expect(checkout.state.error, t.pricing_restore_other_account);
      await checkout.close();
    }, on: [MobileStore.google]);

    check(
      'a store error after the payment still gives the plan',
      (tester) async {
        final checkout = await tapBuy(tester);
        store().hold(purchase('1'));
        store().updates.add([
          PurchaseDetails(
            purchaseID: '',
            productID: '',
            status: PurchaseStatus.error,
            transactionDate: null,
            verificationData: PurchaseVerificationData(
              localVerificationData: '',
              serverVerificationData: '',
              source: '',
            ),
          ),
        ]);
        await tester.pump();
        expect(checkout.state, isPhase(CheckoutPhase.success));
        await checkout.close();
      },
      on: [MobileStore.google],
    );

    check('a signer that never answers does not trap the user', (tester) async {
      storePurchases = StorePurchases(
        api: StorePurchaseApi(
          request: server().request,
          renewSession: () => Completer<bool>().future,
        ),
        readOpen: store().readOpen,
        readApple: () async => (current: null, originalIds: <String>{}),
      );
      final checkout = await tapBuy(tester);
      server().isExpired = true;
      store().deliver(purchase('1'));
      await tester.pump(StorePurchaseApi.renewTimeout);
      await tester.pump();
      expect(checkout.state, isWaitingFor(CheckoutWait.server));
      server().isExpired = false;
      await checkout.close();
    });

    testWidgets('a login renewal without an answer can be tried again', (
      tester,
    ) async {
      dotenv.testLoad(fileInput: 'YAKIPRO_CHECKER_PUBKEY=fixture');
      final signer = _SilentSigner(alice);
      final auth = FakeAuth(FakeServer())..signIn(alice);
      currentSigner = signer;
      for (var i = 1; i <= 2; i++) {
        bool? isRenewed;
        unawaited(auth.renewSession().then((r) => isRenewed = r));
        await tester.pump(const Duration(seconds: 40));
        expect(isRenewed, isFalse);
        expect(signer.asked, i);
      }
      currentSigner = null;
    });

    test('a background check never opens Amber', () async {
      currentSigner = _Amber(alice);
      var renewals = 0;
      final api = StorePurchaseApi(
        request: (_, _, _) async => (status: 401, body: null),
        renewSession: () async {
          renewals++;
          return false;
        },
      );
      expect(await api.account(alice, isBackground: true), isNull);
      expect(renewals, 0);
      expect(await api.account(alice), isNull);
      expect(renewals, 1);
      currentSigner = null;
    });

    for (final (name, current, history, appleId, method, error) in [
      ('nothing yet', null, '', '', '', ''),
      ('a trial', null, '', '', 'trial', ''),
      ('its own plan', '', 'apple-1', 'apple-1', 'iap', ''),
      ('its own plan in its last days', null, 'apple-1', 'apple-1', 'iap', ''),
      ('its own token', aliceToken, 'apple-1', '', '', ''),
      ('a plan from the other app', null, '', 'apple-9', 'iap', 'elsewhere'),
      (
        'Lightning after another Apple plan',
        null,
        '',
        'apple-9',
        'lightning',
        'active',
      ),
      ("another account's plan", bobToken, 'apple-1', '', '', 'other'),
      ('a plan of unknown origin', '', 'apple-1', '', '', 'unknown'),
    ]) {
      check('before a sale: $name', (tester) async {
        if (method != '') {
          server().plans[alice] = 'basic';
          server().method = method;
        }
        server().appleIds[alice] = appleId;
        if (history != '') store().appleIds.add(history);
        if (current != null) {
          store().currentApple = (
            originalId: history,
            tag: current == '' ? null : current.toUpperCase(),
            expiresAt: DateTime.now().add(const Duration(days: 9)),
          );
        }
        final checkout = await tapBuy(tester);
        expect(checkout.state.error, switch (error) {
          'elsewhere' => t.pricing_error_iap_manage_in_other_app,
          'active' => t.pricing_error_other_active,
          'other' => t.pricing_restore_other_account,
          'unknown' => t.pricing_error_validation,
          _ => '',
        });
        expect(store().sold, hasLength(error == '' ? 1 : 0));
        await checkout.close();
      }, on: [MobileStore.apple]);
    }

    check('a cancelled second tap keeps the first pending payment', (
      tester,
    ) async {
      server().hasToken = false;
      storePurchases.start();
      for (var i = 0; i < 2; i++) {
        final checkout = await tapBuy(tester);
        store().updates.add([
          i == 0
              ? purchase('1', tag: null, isUnpaid: true)
              : purchase('2', tag: null, status: PurchaseStatus.canceled),
        ]);
        await tester.pump();
        await checkout.close();
      }
      store().deliver(purchase('1', tag: null));
      await tester.pump();
      expect(server().receipts, [(alice, 'receipt-1')]);
    });

    check('a failing purchase call is not shown as raw text', (tester) async {
      store().onBuy = (_) => throw PlatformException(code: 'x');
      final checkout = await tapBuy(tester);
      await tester.pump();
      expect(checkout.state.error, t.pricing_error_store);
      await checkout.close();
    });
  });

  group('Android plan switch', () {
    Future<CheckoutCubit> switchFrom(
      WidgetTester tester,
      PurchaseDetails old,
    ) async {
      server().plans[alice] = 'basic';
      store().owned = [old];
      return tapBuy(tester);
    }

    PurchaseDetails old({String? tag = aliceToken, bool isUnpaid = false}) =>
        purchase(
          'old',
          product: creator,
          tag: tag,
          isAcknowledged: true,
          isUnpaid: isUnpaid,
          status: PurchaseStatus.restored,
        );

    check('replaces the old plan', (tester) async {
      final checkout = await switchFrom(tester, old());
      final param = store().sold.single as GooglePlayPurchaseParam;
      expect(
        param.changeSubscriptionParam?.oldPurchaseDetails.productID,
        creator,
      );
      expect(param.applicationUserName, aliceToken);
      expect(store().loaded, contains(creator));

      store().updates.add([purchase('old', product: creator)]);
      await tester.pump();
      expect(checkout.state.notice, t.pricing_iap_switching_plan);
      expect(store().closed, isEmpty);
      store().deliver(purchase('new'));
      await tester.pump();
      expect(checkout.state, isPhase(CheckoutPhase.success));
      expect(store().closed, ['new']);
      expect(server().plans[alice], 'premium');
      await checkout.close();
    }, on: [MobileStore.google]);

    check(
      'a plan bought without a token is switched without one',
      (tester) async {
        server().androidTokens[alice] = 'receipt-old';
        final checkout = await switchFrom(tester, old(tag: null));
        expect(store().sold.single.applicationUserName, isNull);
        await checkout.close();
      },
      on: [MobileStore.google],
    );

    for (final (name, tag, known) in [
      ('by its token', bobToken, ''),
      ('by our server', null, 'receipt-of-alice'),
    ]) {
      check("stops at another account's plan, $name", (tester) async {
        server().androidTokens[alice] = known;
        final checkout = await switchFrom(tester, old(tag: tag));
        expect(store().sold, isEmpty);
        expect(checkout.state.error, t.pricing_restore_other_account);
        await checkout.close();
      }, on: [MobileStore.google]);
    }

    check('an unpaid purchase is not the plan to replace', (tester) async {
      final checkout = world.checkout();
      server().plans[alice] = 'basic';
      store().owned = [old(isUnpaid: true)];
      unawaited(checkout.start());
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 2));
      expect(store().sold, isEmpty);
      expect(checkout.state.error, t.pricing_error_iap_manage_in_other_app);
      await checkout.close();
    }, on: [MobileStore.google]);
  });

  group('restore', () {
    Future<RestoreOutcome> restore(WidgetTester tester) async {
      RestoreOutcome? outcome;
      unawaited(subscriptionCubit.restorePurchases().then((o) => outcome = o));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(outcome, isNotNull);
      expect(subscriptionCubit.state.restoringPurchases, isFalse);
      return outcome!;
    }

    check('gives the plan back and lifts the block', (tester) async {
      server().blocked.add(alice);
      await world.auth.refreshSubscriptionStatus();
      expect(yakiProAuthCubit.state.user?.accessBlocked, isTrue);
      store().owned = [purchase('1', status: PurchaseStatus.restored)];
      expect(await restore(tester), RestoreOutcome.restored);
      expect(yakiProAuthCubit.state.user?.accessBlocked, isFalse);
      expect(store().closed, ['1']);
    });

    check('no answer for a purchase is not "nothing"', (tester) async {
      server().onValidate = (_, _) => _down;
      store().owned = [purchase('1', status: PurchaseStatus.restored)];
      expect(await restore(tester), RestoreOutcome.checkFailed);
      expect(store().closed, isEmpty);
      server().onValidate = null;
      expect(await restore(tester), RestoreOutcome.restored);
    });

    check('a server that is down is not "nothing"', (tester) async {
      server().isDown = true;
      expect(await restore(tester), RestoreOutcome.checkFailed);
    });

    check('a slow server is waited for', (tester) async {
      final answer = Completer<void>();
      server().validateDelay = answer.future;
      store().owned = [purchase('1', status: PurchaseStatus.restored)];
      RestoreOutcome? outcome;
      unawaited(subscriptionCubit.restorePurchases().then((o) => outcome = o));
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));
      expect(outcome, isNull);
      answer.complete();
      await tester.pump();
      expect(outcome, RestoreOutcome.restored);
    });

    check('an unpaid purchase is pending, not restored', (tester) async {
      store().owned = [
        purchase('1', isUnpaid: true, status: PurchaseStatus.restored),
      ];
      expect(await restore(tester), RestoreOutcome.pending);
      expect(server().receipts, isEmpty);
      expect(store().closed, isEmpty);
    });

    check("another account's purchase is not claimed", (tester) async {
      store().owned = [purchase('1', tag: bobToken)];
      expect(await restore(tester), RestoreOutcome.ownedByOtherAccount);
      expect(server().receipts, isEmpty);
    });

    check('a purchase our server gave to another account', (tester) async {
      server().onValidate = (_, _) => (status: 409, body: {'message': 'x'});
      store().owned = [purchase('1', tag: null)];
      expect(await restore(tester), RestoreOutcome.ownedByOtherAccount);
    });

    check('really nothing', (tester) async {
      expect(await restore(tester), RestoreOutcome.nothingFound);
    });

    check('a refused purchase gives nothing', (tester) async {
      server().onValidate = (_, _) => _refused;
      store().owned = [purchase('1')];
      expect(await restore(tester), RestoreOutcome.nothingFound);
    });

    check('a plan from the other app is already active', (tester) async {
      server().plans[alice] = 'premium';
      expect(await restore(tester), RestoreOutcome.alreadyActive);
    });

    check('a broken store', (tester) async {
      store().isRestoreBroken = true;
      expect(await restore(tester), RestoreOutcome.failed);
    });

    check('switching account during a restore', (tester) async {
      final answer = Completer<void>();
      server().validateDelay = answer.future;
      store().owned = [purchase('1')];
      RestoreOutcome? outcome;
      unawaited(subscriptionCubit.restorePurchases().then((o) => outcome = o));
      await tester.pump();
      subscriptionCubit.reset();
      world.auth.signIn(bob);
      answer.complete();
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(outcome, RestoreOutcome.failed);
      expect(store().closed, isEmpty);
    });
  });

  group('what an answer of our server means', () {
    for (final (name, isApple, answer, expected) in [
      ('200', true, (status: 200, body: {'plan': 'x'}), IapValidation.valid),
      (
        '200 without data',
        true,
        (status: 200, body: ''),
        IapValidation.noAnswer,
      ),
      (
        '200 for another account',
        true,
        (status: 200, body: {'pubkey': 'c' * 64}),
        IapValidation.noAnswer,
      ),
      ('expired', true, _refused, IapValidation.refused),
      (
        'Apple could not be asked',
        true,
        (status: 402, body: {'appleStatus': -1}),
        IapValidation.noAnswer,
      ),
      (
        'receipt not checked',
        true,
        (status: 402, body: {'appleStatus': 'jws_unverified'}),
        IapValidation.noAnswer,
      ),
      (
        'not paid',
        false,
        (status: 402, body: {'message': 'x'}),
        IapValidation.refused,
      ),
      (
        'Google could not be asked',
        false,
        (status: 402, body: {'androidStatus': '"timeout"'}),
        IapValidation.noAnswer,
      ),
      (
        'linked to another account',
        true,
        (status: 409, body: {'message': 'x'}),
        IapValidation.otherAccount,
      ),
      (
        'another subscription',
        true,
        (status: 409, body: {'reason': 'another_iap_subscription_active'}),
        IapValidation.anotherActive,
      ),
      (
        '409 from a proxy',
        true,
        (status: 409, body: '<html>'),
        IapValidation.noAnswer,
      ),
      for (final status in [400, 403, 404, 408, 429, 500, 502, 503])
        (
          '$status',
          true,
          (status: status, body: {'message': 'x'}),
          IapValidation.noAnswer,
        ),
    ]) {
      test(name, () async {
        currentSigner = FakeSigner(alice);
        final api = StorePurchaseApi(request: (_, _, _) async => answer);
        expect(
          await api.validate(
            account: StoreAccount(pubkey: alice),
            isApple: isApple,
            receipt: 'r',
            productId: pro,
          ),
          expected,
        );
        currentSigner = null;
      });
    }
  });
}

class _SilentSigner extends FakeSigner {
  _SilentSigner(super.pubkey);
  int asked = 0;
  @override
  Future<String?> encrypt44(String msg, String destPubKey, {String? id}) {
    asked++;
    return Completer<String?>().future;
  }
}

class _Amber extends FakeSigner implements AmberEventSigner {
  _Amber(super.pubkey);
}

StoreApiAnswer _ok(FakeServer server) {
  server.plans[server.session] = 'premium';
  return (status: 200, body: server.status());
}
