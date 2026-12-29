import 'dart:convert';

/// Decodes a server-sent-events byte stream into the JSON objects carried on
/// its `data:` lines. Decoding and line splitting run over the whole stream, so
/// a multi-byte character or a line cut across chunks is reassembled. A
/// malformed payload is skipped; transport errors propagate to the listener.
Stream<Map<String, dynamic>> parseSseJsonEvents(Stream<List<int>> bytes) => utf8
    .decoder
    .bind(bytes)
    .transform(const LineSplitter())
    .expand(_jsonEventsOf);

Iterable<Map<String, dynamic>> _jsonEventsOf(String line) {
  final trimmed = line.trim();
  if (!trimmed.startsWith('data:')) return const [];
  try {
    final parsed = jsonDecode(trimmed.substring(5));
    return parsed is Map<String, dynamic> ? [parsed] : const [];
  } on FormatException {
    return const [];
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
