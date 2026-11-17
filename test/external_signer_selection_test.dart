import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/settings_cubit/external_signer_selection.dart';

void main() {
  test('remote identity is not restored as Amber when both are available', () {
    expect(
      selectExternalSigner(
        isAmber: false,
        amberAvailable: true,
        remoteAvailable: true,
      ),
      ExternalSignerSelection.remote,
    );
  });

  test('missing remote signer does not fall back to Amber', () {
    expect(
      selectExternalSigner(
        isAmber: false,
        amberAvailable: true,
        remoteAvailable: false,
      ),
      ExternalSignerSelection.unavailable,
    );
  });

  test('missing Amber does not fall back to a remote signer', () {
    expect(
      selectExternalSigner(
        isAmber: true,
        amberAvailable: false,
        remoteAvailable: true,
      ),
      ExternalSignerSelection.unavailable,
    );
  });

  test('available Amber is selected for an Amber identity', () {
    expect(
      selectExternalSigner(
        isAmber: true,
        amberAvailable: true,
        remoteAvailable: true,
      ),
      ExternalSignerSelection.amber,
    );
  });
}
