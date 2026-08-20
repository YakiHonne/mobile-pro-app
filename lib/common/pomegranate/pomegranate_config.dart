import 'package:dio/dio.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';

import '../../repositories/http_functions_repository.dart';
import '../../repositories/nostr_functions_repository.dart';
import '../../utils/utils.dart';

/// Re-exported so callers get the protocol and this app's policy from one
/// import, rather than having to know which half a given symbol lives in.
export 'package:nostr_core_enhanced/pomegranate/pomegranate.dart';

// No constants here: kPomCentralUrl, kPomBackupCentralUrl, kPomOperatorUrls,
// kPomDefaultOperatorUrls, kPomDefaultThreshold and kPomLookupRelays all come
// from the package now, with the values yaki_pro already used. The re-export
// above means existing references keep resolving unchanged.

/// The app's configured HTTP client. Its cookie jar is what the central's
/// OAuth handshake depends on, so the protocol code must not build its own.
Future<Dio> pomGetDio() => HttpFunctionsRepository.getDio();

/// Publishes the kind 16440 setup event through this app's relay stack.
Future<void> pomPublishEvent(Event event, List<String> relays) async {
  await NostrFunctionsRepository.sendEvent(
    event: event,
    relays: relays,
    setProgress: false,
  );
}

/// Discovery is best-effort, so protocol-side failures are logged, not shown.
void pomLogError(Object error) => lg.i(error);
