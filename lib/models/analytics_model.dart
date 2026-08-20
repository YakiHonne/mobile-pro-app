import 'dart:convert';

class TimeSeriesPoint {
  final String date; // 'yyyy-MM-dd'
  final double value;

  const TimeSeriesPoint({required this.date, required this.value});

  Map<String, dynamic> toJson() => {'date': date, 'value': value};

  factory TimeSeriesPoint.fromJson(Map<String, dynamic> j) => TimeSeriesPoint(
    date: j['date'] as String,
    value: (j['value'] as num).toDouble(),
  );
}

class FollowerRecord {
  final String pubkey;
  final int followedAt;

  const FollowerRecord({required this.pubkey, required this.followedAt});

  Map<String, dynamic> toJson() => {'pubkey': pubkey, 'followedAt': followedAt};

  factory FollowerRecord.fromJson(Map<String, dynamic> j) => FollowerRecord(
    pubkey: j['pubkey'] as String,
    followedAt: (j['followedAt'] as num).toInt(),
  );
}

/// An engagement (reaction/zap) that landed on a specific piece of content,
/// kept so a chart bar can be drilled down into "which content did this".
class EngagementRecord {
  final String contentId;
  final String type; // 'reaction' | 'zap'
  final int createdAt;
  final int sats; // only set for type == 'zap'

  const EngagementRecord({
    required this.contentId,
    required this.type,
    required this.createdAt,
    this.sats = 0,
  });

  Map<String, dynamic> toJson() => {
    'contentId': contentId,
    'type': type,
    'createdAt': createdAt,
    'sats': sats,
  };

  factory EngagementRecord.fromJson(Map<String, dynamic> j) =>
      EngagementRecord(
        contentId: j['contentId'] as String,
        type: j['type'] as String,
        createdAt: (j['createdAt'] as num).toInt(),
        sats: (j['sats'] as num?)?.toInt() ?? 0,
      );
}

class ProfileStats {
  final String pubkey;
  int notesCount;
  int articlesCount;
  int reactionsReceived;
  int repostsReceived;
  int zapsReceivedCount;
  int zapsReceivedSats;
  int followersCount;
  int followingCount;
  List<TimeSeriesPoint> dailyZapsSats;
  List<TimeSeriesPoint> dailyReactions;
  List<TimeSeriesPoint> dailyNotes;
  List<TimeSeriesPoint> dailyFollowers;
  List<FollowerRecord> followerRecords;
  List<EngagementRecord> engagementRecords;

  ProfileStats({
    required this.pubkey,
    this.notesCount = 0,
    this.articlesCount = 0,
    this.reactionsReceived = 0,
    this.repostsReceived = 0,
    this.zapsReceivedCount = 0,
    this.zapsReceivedSats = 0,
    this.followersCount = 0,
    this.followingCount = 0,
    List<TimeSeriesPoint>? dailyZapsSats,
    List<TimeSeriesPoint>? dailyReactions,
    List<TimeSeriesPoint>? dailyNotes,
    List<TimeSeriesPoint>? dailyFollowers,
    List<FollowerRecord>? followerRecords,
    List<EngagementRecord>? engagementRecords,
  }) : dailyZapsSats = dailyZapsSats ?? [],
       dailyReactions = dailyReactions ?? [],
       dailyNotes = dailyNotes ?? [],
       dailyFollowers = dailyFollowers ?? [],
       followerRecords = followerRecords ?? [],
       engagementRecords = engagementRecords ?? [];

  Map<String, dynamic> toJson() => {
    'pubkey': pubkey,
    'notesCount': notesCount,
    'articlesCount': articlesCount,
    'reactionsReceived': reactionsReceived,
    'repostsReceived': repostsReceived,
    'zapsReceivedCount': zapsReceivedCount,
    'zapsReceivedSats': zapsReceivedSats,
    'followersCount': followersCount,
    'followingCount': followingCount,
    'dailyZapsSats': dailyZapsSats.map((e) => e.toJson()).toList(),
    'dailyReactions': dailyReactions.map((e) => e.toJson()).toList(),
    'dailyNotes': dailyNotes.map((e) => e.toJson()).toList(),
    'dailyFollowers': dailyFollowers.map((e) => e.toJson()).toList(),
    'followerRecords': followerRecords.map((e) => e.toJson()).toList(),
    'engagementRecords': engagementRecords.map((e) => e.toJson()).toList(),
  };

  factory ProfileStats.fromJson(Map<String, dynamic> j) => ProfileStats(
    pubkey: j['pubkey'] as String,
    notesCount: (j['notesCount'] as num?)?.toInt() ?? 0,
    articlesCount: (j['articlesCount'] as num?)?.toInt() ?? 0,
    reactionsReceived: (j['reactionsReceived'] as num?)?.toInt() ?? 0,
    repostsReceived: (j['repostsReceived'] as num?)?.toInt() ?? 0,
    zapsReceivedCount: (j['zapsReceivedCount'] as num?)?.toInt() ?? 0,
    zapsReceivedSats: (j['zapsReceivedSats'] as num?)?.toInt() ?? 0,
    followersCount: (j['followersCount'] as num?)?.toInt() ?? 0,
    followingCount: (j['followingCount'] as num?)?.toInt() ?? 0,
    dailyZapsSats: _parseList(j['dailyZapsSats']),
    dailyReactions: _parseList(j['dailyReactions']),
    dailyNotes: _parseList(j['dailyNotes']),
    dailyFollowers: _parseList(j['dailyFollowers']),
    followerRecords: (j['followerRecords'] as List?)
            ?.map((e) => FollowerRecord.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [],
    engagementRecords: (j['engagementRecords'] as List?)
            ?.map((e) => EngagementRecord.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [],
  );

  static List<TimeSeriesPoint> _parseList(dynamic raw) {
    if (raw == null) return [];
    return (raw as List)
        .map((e) => TimeSeriesPoint.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  String toJsonString() => jsonEncode(toJson());
  factory ProfileStats.fromJsonString(String s) =>
      ProfileStats.fromJson(jsonDecode(s) as Map<String, dynamic>);
}

class ContentStat {
  final String eventId;
  final int kind;
  final int publishedAt;
  final String title;
  final String summary;
  int reactionsCount;
  int repostsCount;
  int zapsCount;
  int zapsSats;

  ContentStat({
    required this.eventId,
    required this.kind,
    required this.publishedAt,
    this.title = '',
    this.summary = '',
    this.reactionsCount = 0,
    this.repostsCount = 0,
    this.zapsCount = 0,
    this.zapsSats = 0,
  });

  Map<String, dynamic> toJson() => {
    'eventId': eventId,
    'kind': kind,
    'publishedAt': publishedAt,
    'title': title,
    'summary': summary,
    'reactionsCount': reactionsCount,
    'repostsCount': repostsCount,
    'zapsCount': zapsCount,
    'zapsSats': zapsSats,
  };

  factory ContentStat.fromJson(Map<String, dynamic> j) => ContentStat(
    eventId: j['eventId'] as String,
    kind: (j['kind'] as num).toInt(),
    publishedAt: (j['publishedAt'] as num).toInt(),
    title: j['title'] as String? ?? '',
    summary: j['summary'] as String? ?? '',
    reactionsCount: (j['reactionsCount'] as num?)?.toInt() ?? 0,
    repostsCount: (j['repostsCount'] as num?)?.toInt() ?? 0,
    zapsCount: (j['zapsCount'] as num?)?.toInt() ?? 0,
    zapsSats: (j['zapsSats'] as num?)?.toInt() ?? 0,
  );
}

/// Append or increment a value in a sorted time-series list.
void appendToTimeSeries(
  List<TimeSeriesPoint> series,
  String dateKey,
  double increment, {
  int maxEntries = 1200,
}) {
  final idx = series.indexWhere((e) => e.date == dateKey);
  if (idx != -1) {
    series[idx] = TimeSeriesPoint(
      date: dateKey,
      value: series[idx].value + increment,
    );
  } else {
    final insertAt = series.indexWhere((e) => e.date.compareTo(dateKey) > 0);
    final point = TimeSeriesPoint(date: dateKey, value: increment);
    if (insertAt == -1) {
      series.add(point);
    } else {
      series.insert(insertAt, point);
    }
  }
  if (series.length > maxEntries) series.removeAt(0);
}

/// Aggregate a time-series into weekly or monthly buckets.
List<TimeSeriesPoint> aggregateSeries(List<TimeSeriesPoint> sorted, int days) {
  if (days <= 90) return sorted; // daily

  final map = <String, double>{};
  for (final p in sorted) {
    final d = DateTime.tryParse(p.date);
    if (d == null) continue;
    final String key;
    if (days <= 365) {
      // Weekly: Monday of that week
      final monday = d.subtract(Duration(days: (d.weekday - 1) % 7));
      key =
          '${monday.year.toString().padLeft(4, '0')}-'
          '${monday.month.toString().padLeft(2, '0')}-'
          '${monday.day.toString().padLeft(2, '0')}';
    } else {
      // Monthly
      key =
          '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}';
    }
    map[key] = (map[key] ?? 0) + p.value;
  }
  final result =
      map.entries
          .map((e) => TimeSeriesPoint(date: e.key, value: e.value))
          .toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  return result;
}

/// Filter a series to [days] from today and aggregate.
List<TimeSeriesPoint> filterAndAggregate(
  List<TimeSeriesPoint> series,
  int days,
) {
  final cutoff = DateTime.now().subtract(Duration(days: days));
  final cutoffKey =
      '${cutoff.year.toString().padLeft(4, '0')}-${cutoff.month.toString().padLeft(2, '0')}-${cutoff.day.toString().padLeft(2, '0')}';
  final filtered =
      series.where((p) => p.date.compareTo(cutoffKey) >= 0).toList()
        ..sort((a, b) => a.date.compareTo(b.date));
  return aggregateSeries(filtered, days);
}

/// Inverse of the bucketing in [aggregateSeries]: the [start, end) range a
/// chart bar for [dateKey] covers, given the selected [days] period.
({DateTime start, DateTime end}) bucketRangeForKey(String dateKey, int days) {
  if (days <= 365) {
    final d = DateTime.parse(dateKey);
    final start = DateTime.utc(d.year, d.month, d.day);
    final span = days <= 90 ? 1 : 7;
    return (start: start, end: start.add(Duration(days: span)));
  }
  final parts = dateKey.split('-');
  final y = int.parse(parts[0]);
  final m = int.parse(parts[1]);
  final start = DateTime.utc(y, m, 1);
  final end = DateTime.utc(m == 12 ? y + 1 : y, m == 12 ? 1 : m + 1, 1);
  return (start: start, end: end);
}

/// Content that has an [EngagementRecord] of [type] in `[start, end)`,
/// paired with the summed value for that window (sats for zaps, a plain
/// count otherwise) — the data behind a chart bar's drilldown.
List<(ContentStat, num)> engagementInRange({
  required List<EngagementRecord> records,
  required Map<String, ContentStat> contentById,
  required String type,
  required DateTime start,
  required DateTime end,
  bool sumSats = false,
}) {
  final totals = <String, num>{};
  for (final r in records) {
    if (r.type != type || !contentById.containsKey(r.contentId)) continue;
    final at = DateTime.fromMillisecondsSinceEpoch(
      r.createdAt * 1000,
      isUtc: true,
    );
    if (at.isBefore(start) || !at.isBefore(end)) continue;
    totals[r.contentId] = (totals[r.contentId] ?? 0) + (sumSats ? r.sats : 1);
  }
  final result = totals.entries
      .map((e) => (contentById[e.key]!, e.value))
      .toList()
    ..sort((a, b) => b.$2.compareTo(a.$2));
  return result;
}

/// Content published in `[start, end)`, newest first.
List<ContentStat> contentPublishedInRange(
  List<ContentStat> all,
  DateTime start,
  DateTime end,
) {
  final list =
      all.where((c) {
          final at = DateTime.fromMillisecondsSinceEpoch(
            c.publishedAt * 1000,
            isUtc: true,
          );
          return !at.isBefore(start) && at.isBefore(end);
        }).toList()
        ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
  return list;
}

String todayKey() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
}
