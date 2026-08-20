import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';

void main() {
  // _RootPage sits on the splash screen while the status is `unknown`, and
  // only checkSession() clears it — which startup skips when there is no
  // signer to restore. Without this fallback the app hangs on the spinner.
  test('resolveUnknownStatus falls through to loggedOut', () {
    final cubit = YakiProAuthCubit();
    expect(cubit.state.status, YakiProAuthStatus.unknown);

    cubit.resolveUnknownStatus();

    expect(cubit.state.status, YakiProAuthStatus.loggedOut);
    cubit.close();
  });

  test('resolveUnknownStatus never overrides a resolved status', () {
    final cubit = YakiProAuthCubit()..reset();
    expect(cubit.state.status, YakiProAuthStatus.loggedOut);

    // A real login must not be clobbered by a late-firing splash timeout.
    cubit.emit(
      cubit.state.copyWith(status: YakiProAuthStatus.loggedIn),
    );
    cubit.resolveUnknownStatus();

    expect(cubit.state.status, YakiProAuthStatus.loggedIn);
    cubit.close();
  });
}
