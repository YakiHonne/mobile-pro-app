import 'dart:async';

import 'package:nostr_core_enhanced/nostr/nostr.dart';

/// Gives up on a signature that a signer outside the app never answers. The
/// shared relay code signs one after the other, so without this everything
/// behind it would wait, and be sent long after the user gave up.
class TimedSigner implements EventSigner {
  TimedSigner._(this._signer, this._timeout);

  /// Relays refuse what was signed later than this.
  static const signTimeout = Duration(seconds: 60);

  static final _known = Expando<TimedSigner>();

  /// Always the same one, because another signer means another account.
  static EventSigner? of(
    EventSigner? signer, {
    Duration timeout = signTimeout,
  }) =>
      signer == null ? null : _known[signer] ??= TimedSigner._(signer, timeout);

  /// Whether the last signature was given up, and not refused.
  static bool gaveUp(EventSigner? signer) =>
      signer != null && (_known[signer]?._gaveUp ?? false);

  final EventSigner _signer;
  final Duration _timeout;
  bool _gaveUp = false;

  @override
  Future<void> sign(Event event) {
    _gaveUp = false;
    return _signer
        .sign(event)
        .timeout(
          _timeout,
          onTimeout: () {
            _gaveUp = true;
            throw TimeoutException('sign', _timeout);
          },
        );
  }

  @override
  String getPublicKey() => _signer.getPublicKey();

  @override
  bool canSign() => _signer.canSign();

  @override
  bool isGuest() => _signer.isGuest();

  @override
  Future<String?> decrypt04(String msg, String destPubKey, {String? id}) =>
      _signer.decrypt04(msg, destPubKey, id: id);

  @override
  Future<String?> encrypt04(String msg, String destPubKey, {String? id}) =>
      _signer.encrypt04(msg, destPubKey, id: id);

  @override
  Future<Event?> encrypt04Event(
    String msg,
    String destPubKey, {
    String? id,
    String? replyId,
  }) => _signer.encrypt04Event(msg, destPubKey, id: id, replyId: replyId);

  @override
  Future<String?> decrypt44(String msg, String destPubKey, {String? id}) =>
      _signer.decrypt44(msg, destPubKey, id: id);

  @override
  Future<String?> encrypt44(String msg, String destPubKey, {String? id}) =>
      _signer.encrypt44(msg, destPubKey, id: id);

  @override
  Future<Event?> decrypt44Event(Event event, {String? id}) =>
      _signer.decrypt44Event(event, id: id);

  @override
  Future<Event?> encrypt44Event(
    Event event,
    String destPubKey, {
    String? id,
    int? kind,
  }) => _signer.encrypt44Event(event, destPubKey, id: id, kind: kind);
}
