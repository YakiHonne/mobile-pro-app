import 'package:nostr_core_enhanced/nostr/nostr.dart';

/// The core accepts events without checking them, so a relay can make them up.
/// Check what the app acts on by itself.
bool isAuthentic(Event event) {
  try {
    final id = Event.withoutSignature(
      kind: event.kind,
      pubkey: event.pubkey,
      content: event.content,
      tags: event.tags,
      createdAt: event.createdAt,
    ).id;
    return id == event.id && Keychain.verify(event.pubkey, id, event.sig);
  } catch (_) {
    return false;
  }
}
