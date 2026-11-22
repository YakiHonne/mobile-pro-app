import 'package:url_launcher/url_launcher.dart';

import '../globals.dart';

/// Requests and opens an HTTPS Stripe handoff only while its account and UI
/// owner remain current. A successful launch does not confirm onboarding.
Future<bool> openStripeHandoff({
  required Future<String?> Function() request,
  required bool Function() isCurrent,
  String? Function()? accountKey,
  Future<bool> Function(Uri)? launch,
}) async {
  String? currentKey() => accountKey != null
      ? accountKey()
      : (currentSigner?.canSign() == true
            ? currentSigner?.getPublicKey()
            : null);
  final account = currentKey();
  if (account == null || account.isEmpty || !isCurrent()) return false;
  try {
    final url = await request();
    if (!isCurrent() || currentKey() != account || url == null) return false;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
    final opened =
        await (launch?.call(uri) ??
            launchUrl(uri, mode: LaunchMode.externalApplication));
    return opened && isCurrent() && currentKey() == account;
  } catch (_) {
    return false;
  }
}
