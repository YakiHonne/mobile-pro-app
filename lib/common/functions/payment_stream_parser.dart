import 'dart:convert';

/// Decodes a server-sent-events byte stream into the JSON objects carried on
/// its `data:` lines. Decoding and line splitting run over the whole stream, so
/// a multi-byte character or a line cut across chunks is reassembled. A
/// malformed payload is skipped; transport errors propagate to the listener.
Stream<Map<String, dynamic>> parseSseJsonEvents(
  Stream<List<int>> bytes,
) async* {
  final lines = bytes.transform(utf8.decoder).transform(const LineSplitter());
  await for (final line in lines) {
    final trimmed = line.trim();
    if (!trimmed.startsWith('data:')) continue;
    final payload = trimmed.substring(5).trim();
    if (payload.isEmpty) continue;
    try {
      final parsed = jsonDecode(payload);
      if (parsed is Map<String, dynamic>) yield parsed;
    } on FormatException {
      continue;
    }
  }
}

/// Reads the `next_subscription` unix-seconds field, tolerating the number
/// arriving as a string or not at all.
DateTime? parseNextSubscription(Object? value) {
  final seconds = switch (value) {
    num() => value.toInt(),
    String() => int.tryParse(value),
    _ => null,
  };
  if (seconds == null) return null;
  return DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
}
