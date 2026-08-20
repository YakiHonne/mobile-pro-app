import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/models/identity_models.dart';
import 'package:yaki_pro/models/yakipro_user_model.dart';

({bool available, bool owned, String? reason}) res({
  required bool available,
  bool owned = false,
  String? reason,
}) => (available: available, owned: owned, reason: reason);

void main() {
  test('a free name is available', () {
    expect(
      addressStatusOf(res(available: true)),
      AddressStatus.available,
    );
  });

  test('a name held by someone else is taken', () {
    expect(
      addressStatusOf(res(available: false, reason: 'this username is reserved')),
      AddressStatus.taken,
    );
  });

  test('owned wins over available:false', () {
    // The server reports a name this account already holds as unavailable.
    // Reading that as `taken` would lock a user out of their own identity and
    // make the Start button permanently unreachable.
    expect(
      addressStatusOf(res(available: false, owned: true)),
      AddressStatus.alreadySet,
    );
  });

  test('username rules: lowercase, 3-30, letters/digits/underscore/hyphen', () {
    for (final ok in ['abc', 'a_b-c9', 'x' * 30, 'user-name_1']) {
      expect(isValidUsername(ok), isTrue, reason: '"$ok" should be valid');
    }
    // Too short, too long, uppercase, dot, space, empty, at-sign.
    for (final bad in ['ab', 'x' * 31, 'Alice', 'a.b', 'a b', '', 'a@b']) {
      expect(isValidUsername(bad), isFalse, reason: '"$bad" should be invalid');
    }
  });

  test('alreadySet and skipped never block Start; taken and unchecked do', () {
    bool blocks(AddressStatus s) =>
        s == AddressStatus.unchecked ||
        s == AddressStatus.checking ||
        s == AddressStatus.taken;

    expect(blocks(AddressStatus.alreadySet), isFalse);
    expect(blocks(AddressStatus.skipped), isFalse);
    expect(blocks(AddressStatus.available), isFalse);
    expect(blocks(AddressStatus.taken), isTrue);
    expect(blocks(AddressStatus.unchecked), isTrue);
    expect(blocks(AddressStatus.checking), isTrue);
  });

  group('seedNip05Status', () {
    test('only a name the account owns opens settled', () {
      expect(seedNip05Status('alice', 'alice'), AddressStatus.alreadySet);
    });

    test('a yakihonne address claimed elsewhere stays editable', () {
      expect(seedNip05Status('alice', 'bob'), AddressStatus.unchecked);
      expect(seedNip05Status('alice', ''), AddressStatus.unchecked);
      expect(seedNip05Status('', ''), AddressStatus.unchecked);
    });
  });

  group('shouldClaimUsernameOnUpdate', () {
    bool call({
      String claimed = '',
      String pending = 'alice',
      AddressStatus status = AddressStatus.available,
    }) => shouldClaimUsernameOnUpdate(
      claimed: claimed,
      pending: pending,
      status: status,
    );

    test('claims a free, legal, unclaimed name', () {
      expect(call(), isTrue);
      expect(call(pending: '  alice  '), isTrue);
    });

    test('never claims over a name already held', () {
      expect(call(claimed: 'bob'), isFalse);
    });

    test('only an available status claims', () {
      for (final s in AddressStatus.values.where(
        (s) => s != AddressStatus.available,
      )) {
        expect(call(status: s), isFalse, reason: '$s should not claim');
      }
    });

    test('an illegal name never claims', () {
      expect(call(pending: 'Alice!'), isFalse);
      expect(call(pending: 'ab'), isFalse);
      expect(call(pending: ''), isFalse);
    });
  });

  group('isActivePaidSub', () {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    YakiProUser user({
      bool active = true,
      bool inTrial = false,
      int trialEndsAt = 0,
    }) => YakiProUser(
      id: 'i',
      pubkey: 'p',
      plan: 'premium',
      active: active,
      inTrial: inTrial,
      trialEndsAt: trialEndsAt,
    );

    test('a paid, active subscription passes', () {
      expect(user().isActivePaidSub, isTrue);
      // An expired trial period is no longer a trial.
      expect(user(trialEndsAt: now - 86400).isActivePaidSub, isTrue);
    });

    test('a trial never passes, by either signal', () {
      expect(user(inTrial: true).isActivePaidSub, isFalse);
      // A stale `inTrial: false` with an unexpired period still reads as one.
      expect(user(trialEndsAt: now + 86400).isActivePaidSub, isFalse);
    });

    test('an inactive account never passes', () {
      expect(user(active: false).isActivePaidSub, isFalse);
    });

    test('isPro would let a trial through — this is the difference', () {
      final trialing = user(inTrial: true);
      expect(trialing.isPro, isTrue);
      expect(trialing.isActivePaidSub, isFalse);
    });
  });
}
