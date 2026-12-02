import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/common/functions/signer_selection.dart';

RestoredSignerKind select({
  bool isExternal = true,
  bool isAmberAccount = true,
  bool amberInstalled = true,
  bool hasRemoteSigner = false,
}) => selectRestoredSigner(
  isExternal: isExternal,
  isAmberAccount: isAmberAccount,
  amberInstalled: amberInstalled,
  hasRemoteSigner: hasRemoteSigner,
);

void main() {
  group('selectRestoredSigner', () {
    test('local key accounts never use an external signer', () {
      expect(
        select(isExternal: false, hasRemoteSigner: true),
        RestoredSignerKind.local,
      );
    });

    test('Amber accounts use Amber when it is installed', () {
      expect(select(), RestoredSignerKind.amber);
    });

    test(
      'Google/Bunker accounts keep their remote signer with Amber installed',
      () {
        expect(
          select(isAmberAccount: false, hasRemoteSigner: true),
          RestoredSignerKind.remote,
        );
      },
    );

    test('Google/Bunker accounts without a stored signer stay signed out', () {
      expect(select(isAmberAccount: false), RestoredSignerKind.none);
    });

    test('Amber account falls back to a remote signer when Amber is gone', () {
      expect(
        select(amberInstalled: false, hasRemoteSigner: true),
        RestoredSignerKind.remote,
      );
      expect(select(amberInstalled: false), RestoredSignerKind.none);
    });
  });
}
