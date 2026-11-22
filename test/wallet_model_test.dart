import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/models/wallet_model.dart';

const _nwc =
    'nostr+walletconnect://abc?relay=wss%3A%2F%2Frelay.io&secret=def&lud16=me%40wallet.yakihonne.com';

void main() {
  group('lud16FromNwc', () {
    test('reads the query parameter', () {
      expect(lud16FromNwc(_nwc), 'me@wallet.yakihonne.com');
    });

    test('empty when absent or unparsable', () {
      expect(lud16FromNwc('nostr+walletconnect://abc?secret=def'), '');
      expect(lud16FromNwc('::::'), '');
      expect(lud16FromNwc(''), '');
    });
  });

  group('wallet store', () {
    const wallet = NwcWalletModel(
      id: '1',
      lud16: 'a@wallet.yakihonne.com',
      connectionString: _nwc,
    );

    test('round-trips one pubkey', () {
      final raw = upsertNwcWallet('', 'pk1', wallet);
      expect(parseNwcWallets(raw, 'pk1'), [wallet]);
    });

    test('keeps other pubkeys separate', () {
      var raw = upsertNwcWallet('', 'pk1', wallet);
      const other = NwcWalletModel(
        id: '2',
        lud16: 'b@wallet.yakihonne.com',
        connectionString: 'nostr+walletconnect://other',
      );
      raw = upsertNwcWallet(raw, 'pk2', other);

      expect(parseNwcWallets(raw, 'pk1'), [wallet]);
      expect(parseNwcWallets(raw, 'pk2'), [other]);
      expect(parseNwcWallets(raw, 'pk3'), isEmpty);
    });

    test('appends, and replaces on a repeated connection string', () {
      const second = NwcWalletModel(
        id: '2',
        lud16: 'b@wallet.yakihonne.com',
        connectionString: 'nostr+walletconnect://second',
      );

      var raw = upsertNwcWallet('', 'pk1', wallet);
      raw = upsertNwcWallet(raw, 'pk1', second);
      expect(parseNwcWallets(raw, 'pk1'), [wallet, second]);

      raw = upsertNwcWallet(raw, 'pk1', wallet);
      expect(parseNwcWallets(raw, 'pk1'), [second, wallet]);
    });

    test('unreadable storage is never overwritten', () {
      expect(parseNwcWallets('not json', 'pk1'), isEmpty);
      expect(
        () => upsertNwcWallet('not json', 'pk1', wallet),
        throwsFormatException,
      );
      expect(
        () => upsertNwcWallet('{"pk1":{}}', 'pk1', wallet),
        throwsFormatException,
      );
      expect(() => upsertNwcWallet('', '', wallet), throwsArgumentError);
    });

    test('removes by connection string, leaving other pubkeys alone', () {
      const other = NwcWalletModel(
        id: '2',
        lud16: 'b@wallet.yakihonne.com',
        connectionString: 'nostr+walletconnect://other',
      );

      var raw = upsertNwcWallet('', 'pk1', wallet);
      raw = upsertNwcWallet(raw, 'pk2', other);
      raw = removeNwcWallet(raw, 'pk1', wallet.connectionString);

      expect(parseNwcWallets(raw, 'pk1'), isEmpty);
      expect(parseNwcWallets(raw, 'pk2'), [other]);
    });

    test('removing an absent connection string changes nothing', () {
      final raw = upsertNwcWallet('', 'pk1', wallet);
      expect(
        parseNwcWallets(
          removeNwcWallet(raw, 'pk1', 'nostr+walletconnect://x'),
          'pk1',
        ),
        [wallet],
      );
    });

    test('ignores entries of another wallet kind', () {
      const alby = '{"pk1":[{"id":"9","kind":2,"lud16":"c@getalby.com"}]}';
      expect(parseNwcWallets(alby, 'pk1'), isEmpty);
    });
  });
}
