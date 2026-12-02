const _maxDateTimeMillis = 8640000000000000;

/// Parses a `published_at` style tag value (seconds, or milliseconds when
/// longer than 10 digits). Returns null for anything that cannot form a valid
/// [DateTime], since a relay can publish arbitrary tag values.
DateTime? parseTagTimestamp(String? raw) {
  if (raw == null || raw.isEmpty) return null;

  final parsed = num.tryParse(raw);
  if (parsed == null || !parsed.isFinite) return null;

  final value = parsed.toInt();
  final isSeconds = raw.length <= 10;
  final limit = isSeconds ? _maxDateTimeMillis ~/ 1000 : _maxDateTimeMillis;
  // Range-check before multiplying: int overflow wraps and int.abs() of
  // the minimum int is still negative.
  if (value < -limit || value > limit) return null;

  return DateTime.fromMillisecondsSinceEpoch(isSeconds ? value * 1000 : value);
}
