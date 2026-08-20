import 'dart:math';

import 'package:intl/intl.dart';

String formatMediaBytes(int bytes) {
  if (bytes <= 0) return '0 B';
  const suffixes = ['B', 'KB', 'MB', 'GB'];
  final i = (log(bytes) / log(1024)).floor().clamp(0, suffixes.length - 1);
  return '${(bytes / pow(1024, i)).toStringAsFixed(1)} ${suffixes[i]}';
}

String formatMediaDate(int timestamp) => DateFormat(
  'MMM d, yyyy',
).format(DateTime.fromMillisecondsSinceEpoch(timestamp * 1000));
