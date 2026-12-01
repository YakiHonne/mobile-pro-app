import '../../widgets/adaptive_modal.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/analytics_model.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../second_reader/widgets/upsell_sheet.dart';
import '../../widgets/app_icon.dart';
import 'content_drilldown_sheet.dart';
import 'followers_list_sheet.dart';

const _kPeriods = [
  (days: 7, label: '7d'),
  (days: 30, label: '1m'),
  (days: 90, label: '3m'),
  (days: 180, label: '6m'),
  (days: 365, label: '1y'),
  (days: 730, label: '2y'),
  (days: 1095, label: '3y'),
];

const _kBasicAllowedDays = {7, 30, 90};

Future<void> _showHistoryUpsell(BuildContext context) {
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => AiUpsellSheet(
      parentContext: context,
      title: context.t.analytics_history_upsell_title,
      description: context.t.analytics_history_upsell_description,
      features: [
        context.t.analytics_history_feature_1,
        context.t.analytics_history_feature_2,
        context.t.analytics_history_feature_3,
        context.t.analytics_history_feature_4,
      ],
    ),
  );
}

/// Shown for any chart-bar tap, or the "Followers list" button, while on
/// the basic plan — the same modal
/// regardless of which chart, per the "Content Drill-Down" design.
Future<void> _showContentDrilldownUpsell(BuildContext context) {
  return showAdaptiveModal<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => AiUpsellSheet(
      parentContext: context,
      title: context.t.analytics_drilldown_upsell_title,
      description: context.t.analytics_drilldown_upsell_description,
      features: [
        context.t.analytics_drilldown_feature_1,
        context.t.analytics_drilldown_feature_2,
        context.t.analytics_drilldown_feature_3,
        context.t.analytics_drilldown_feature_4,
      ],
    ),
  );
}

/// Sliver wrapper for phone-layout use — renders the chart as one full-width
/// card inside the analytics scroll view. Tablets use [AnalyticsChartBody]
/// directly (e.g. two side-by-side in a row).
class AnalyticsChartCard extends StatelessWidget {
  const AnalyticsChartCard({
    super.key,
    required this.title,
    required this.seriesBuilder,
    required this.barColor,
    required this.valueLabel,
    required this.stats,
    required this.defaultDays,
    required this.hasFullAccess,
    this.followerRecords,
    this.drilldownBuilder,
    this.drilldownIcon,
    this.drilldownMetric,
  });

  final String title;
  final List<TimeSeriesPoint> Function(int days, ProfileStats? s) seriesBuilder;
  final Color barColor;
  final String valueLabel;
  final ProfileStats? stats;
  final int defaultDays;

  /// Full paid-Pro access — deliberately `false` during a trial, since
  /// extended history and content drilldown aren't part of the trial.
  final bool hasFullAccess;

  /// Non-null only for the followers chart — enables the "Followers list"
  /// button and per-bar drilldown into who followed that day (both
  /// premium-gated).
  final List<FollowerRecord>? followerRecords;

  /// Non-null for the content charts (sats/engagement/publishing) — resolves
  /// a bar's date range into the content that drove it (premium-gated).
  final List<DrilldownItem> Function(DateTime start, DateTime end)?
  drilldownBuilder;

  /// Header icon for the content-drilldown sheet (unused for followers).
  final IconData? drilldownIcon;

  /// Which footer count the drilldown sheet highlights — null for charts
  /// (like publishing) with no single driving metric.
  final DrilldownMetric? drilldownMetric;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: AnalyticsChartBody(
        title: title,
        seriesBuilder: seriesBuilder,
        barColor: barColor,
        valueLabel: valueLabel,
        stats: stats,
        defaultDays: defaultDays,
        hasFullAccess: hasFullAccess,
        followerRecords: followerRecords,
        drilldownBuilder: drilldownBuilder,
        drilldownIcon: drilldownIcon,
        drilldownMetric: drilldownMetric,
      ),
    );
  }
}

class AnalyticsChartBody extends StatefulWidget {
  const AnalyticsChartBody({
    super.key,
    required this.title,
    required this.seriesBuilder,
    required this.barColor,
    required this.valueLabel,
    required this.stats,
    required this.defaultDays,
    required this.hasFullAccess,
    this.followerRecords,
    this.drilldownBuilder,
    this.drilldownIcon,
    this.drilldownMetric,
  });

  final String title;
  final List<TimeSeriesPoint> Function(int days, ProfileStats? s) seriesBuilder;
  final Color barColor;
  final String valueLabel;
  final ProfileStats? stats;
  final int defaultDays;

  /// Full paid-Pro access — deliberately `false` during a trial, since
  /// extended history and content drilldown aren't part of the trial.
  final bool hasFullAccess;

  /// Non-null only for the followers chart — enables the "Followers list"
  /// button and per-bar drilldown into who followed that day (both
  /// premium-gated).
  final List<FollowerRecord>? followerRecords;

  /// Non-null for the content charts (sats/engagement/publishing) — resolves
  /// a bar's date range into the content that drove it (premium-gated).
  final List<DrilldownItem> Function(DateTime start, DateTime end)?
  drilldownBuilder;

  /// Header icon for the content-drilldown sheet (unused for followers).
  final IconData? drilldownIcon;

  /// Which footer count the drilldown sheet highlights — null for charts
  /// (like publishing) with no single driving metric.
  final DrilldownMetric? drilldownMetric;

  @override
  State<AnalyticsChartBody> createState() => _AnalyticsChartBodyState();
}

class _AnalyticsChartBodyState extends State<AnalyticsChartBody> {
  late int _days;
  int? _touchedIndex;
  bool _restoredPeriod = false;

  @override
  void initState() {
    super.initState();
    _days = widget.defaultDays;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_restoredPeriod && isDesktopPlatform && widget.key is PageStorageKey) {
      final saved = PageStorage.maybeOf(context)?.readState(context);
      if (saved is int && _kPeriods.any((period) => period.days == saved)) {
        _days = saved;
      }
    }
    _restoredPeriod = true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final series = widget.seriesBuilder(_days, widget.stats);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.isTablet ? kDefaultPadding / 2 : kDefaultPadding,
      ),
      child: Container(
        padding: const EdgeInsets.all(kDefaultPadding / 2),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          border: Border.all(color: theme.dividerColor, width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: kDefaultPadding / 2),
            _PeriodPicker(
              days: _days,
              barColor: widget.barColor,
              hasFullAccess: widget.hasFullAccess,
              onChanged: (d) => setState(() {
                _days = d;
                _touchedIndex = null;
                if (isDesktopPlatform && widget.key is PageStorageKey) {
                  PageStorage.maybeOf(context)?.writeState(context, d);
                }
              }),
              onLocked: () => _showHistoryUpsell(context),
            ),
            const SizedBox(height: kDefaultPadding),
            SizedBox(
              height: context.isTablet ? 220 : 160,
              child: series.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AppIcon(
                            LucideIcons.chartNoAxesColumn,
                            size: 28,
                            color: theme.highlightColor,
                          ),
                          const SizedBox(height: kDefaultPadding / 2),
                          Text(
                            context.t.analytics_no_data_period,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.highlightColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _BarChart(
                      series: series,
                      color: widget.barColor,
                      valueLabel: widget.valueLabel,
                      days: _days,
                      touchedIndex: _touchedIndex,
                      onTouch: (i) => setState(() => _touchedIndex = i),
                      onBarSelected:
                          widget.followerRecords == null &&
                              widget.drilldownBuilder == null
                          ? null
                          : (i) => _onBarTap(context, series[i]),
                    ),
            ),
            if (widget.followerRecords != null) ...[
              const SizedBox(height: kDefaultPadding),
              Center(
                child: OutlinedButton(
                  onPressed: () => _onShowAllFollowers(context),
                  style: OutlinedButton.styleFrom(
                    shape: const StadiumBorder(),
                    side: BorderSide(color: theme.dividerColor),
                    padding: const EdgeInsets.symmetric(
                      horizontal: kDefaultPadding,
                      vertical: kDefaultPadding / 2,
                    ),
                  ),
                  child: Text(
                    '${context.t.analytics_followers_list_btn} '
                    '(${widget.followerRecords!.length})',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _onShowAllFollowers(BuildContext context) {
    if (!widget.hasFullAccess) {
      _showContentDrilldownUpsell(context);
      return;
    }
    final records = widget.followerRecords!;
    var subtitle = '';
    if (records.isNotEmpty) {
      final sortedAt = records.map((r) => r.followedAt).toList()..sort();
      final start = DateTime.fromMillisecondsSinceEpoch(
        sortedAt.first * 1000,
        isUtc: true,
      );
      final endExclusive = DateTime.fromMillisecondsSinceEpoch(
        sortedAt.last * 1000,
        isUtc: true,
      ).add(const Duration(days: 1));
      subtitle = _fmtRange(start, endExclusive);
    }
    showFollowersListSheet(
      context,
      title: widget.title,
      subtitle: subtitle,
      accentColor: widget.barColor,
      records: records,
    );
  }

  void _onBarTap(BuildContext context, TimeSeriesPoint point) {
    if (!widget.hasFullAccess) {
      _showContentDrilldownUpsell(context);
      return;
    }
    final range = bucketRangeForKey(point.date, _days);
    final subtitle = _fmtRange(range.start, range.end);
    if (widget.followerRecords != null) {
      final inRange = widget.followerRecords!.where((r) {
        final at = DateTime.fromMillisecondsSinceEpoch(
          r.followedAt * 1000,
          isUtc: true,
        );
        return !at.isBefore(range.start) && at.isBefore(range.end);
      }).toList();
      showFollowersListSheet(
        context,
        title: widget.title,
        subtitle: subtitle,
        accentColor: widget.barColor,
        records: inRange,
      );
      return;
    }
    final items = widget.drilldownBuilder!(range.start, range.end);
    // The bar's own value is authoritative for the header total: some sats
    // (e.g. zaps sent straight to the profile) aren't tied to any known
    // content, so summing `items` alone would undercount what was earned.
    final total = widget.drilldownMetric == null ? items.length : point.value;
    showContentDrilldownSheet(
      context,
      title: widget.title,
      subtitle: subtitle,
      icon: widget.drilldownIcon ?? LucideIcons.fileText,
      accentColor: widget.barColor,
      headerValue: _fmtCount(total),
      headerValueLabel: widget.valueLabel,
      metric: widget.drilldownMetric,
      items: items,
    );
  }
}

const _kShortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

const _kFullMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// [end] is exclusive. Renders a single day as a full date, or a span as a
/// short "Mon d – Mon d, yyyy" range — matching the drilldown header design.
String _fmtRange(DateTime start, DateTime end) {
  final last = end.subtract(const Duration(days: 1));
  if (last.year == start.year &&
      last.month == start.month &&
      last.day == start.day) {
    return '${_kFullMonths[start.month - 1]} ${start.day}, ${start.year}';
  }
  final startLabel = '${_kShortMonths[start.month - 1]} ${start.day}';
  final endLabel = '${_kShortMonths[last.month - 1]} ${last.day}';
  return '$startLabel – $endLabel, ${last.year}';
}

String _fmtCount(num n) {
  final s = n.toInt().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

class _PeriodPicker extends StatelessWidget {
  const _PeriodPicker({
    required this.days,
    required this.barColor,
    required this.hasFullAccess,
    required this.onChanged,
    required this.onLocked,
  });

  final int days;
  final Color barColor;
  final bool hasFullAccess;
  final ValueChanged<int> onChanged;
  final VoidCallback onLocked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      spacing: kDefaultPadding / 4,
      children: _kPeriods.map((p) {
        final active = days == p.days;
        final locked = !hasFullAccess && !_kBasicAllowedDays.contains(p.days);
        return InkWell(
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          onTap: locked ? onLocked : () => onChanged(p.days),
          borderRadius: BorderRadius.circular(kDefaultPadding / 4),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(
              horizontal: kDefaultPadding / 2 - 2,
              vertical: kDefaultPadding / 4 - 2,
            ),
            decoration: BoxDecoration(
              color: active
                  ? Theme.of(context).primaryColor
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(kDefaultPadding / 4),
              border: Border.all(
                color: active
                    ? Theme.of(context).primaryColor
                    : theme.dividerColor,
                width: 0.5,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  p.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: active ? Colors.white : theme.highlightColor,
                    fontWeight: active ? FontWeight.w700 : FontWeight.normal,
                  ),
                ),
                if (locked)
                  Text(
                    ' +',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.highlightColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 9,
                    ),
                  ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _BarChart extends StatelessWidget {
  const _BarChart({
    required this.series,
    required this.color,
    required this.valueLabel,
    required this.days,
    required this.touchedIndex,
    required this.onTouch,
    this.onBarSelected,
  });

  final List<TimeSeriesPoint> series;
  final Color color;
  final String valueLabel;
  final int days;
  final int? touchedIndex;
  final ValueChanged<int?> onTouch;
  final ValueChanged<int>? onBarSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxY = series.map((p) => p.value).fold(0.0, (a, b) => a > b ? a : b);
    final labelEvery = _labelInterval(series.length);
    final step = maxY == 0 ? 1.0 : maxY / 4;

    return BarChart(
      BarChartData(
        maxY: maxY == 0 ? 1 : maxY * 1.2,
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => theme.scaffoldBackgroundColor,
            tooltipBorder: BorderSide(color: theme.dividerColor, width: 0.5),
            tooltipBorderRadius: BorderRadius.circular(kDefaultPadding / 4),
            getTooltipItem: (group, gi, rod, ri) {
              final pt = series[group.x];
              final val = rod.toY;
              final display = val >= 1000
                  ? '${(val / 1000).toStringAsFixed(1)}K'
                  : val.toInt().toString();
              return BarTooltipItem(
                '${_fmtDateLabel(pt.date, days)}\n',
                theme.textTheme.labelSmall!.copyWith(
                  color: theme.highlightColor,
                ),
                children: [
                  TextSpan(
                    text: '$display $valueLabel',
                    style: theme.textTheme.labelMedium!.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              );
            },
          ),
          touchCallback: (event, response) {
            if (event is FlTapUpEvent) {
              final i = response?.spot?.touchedBarGroupIndex;
              if (i != null) onBarSelected?.call(i);
              onTouch(null);
            } else if (event is FlPointerExitEvent) {
              onTouch(null);
            } else {
              onTouch(response?.spot?.touchedBarGroupIndex);
            }
          },
        ),
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: step,
          getDrawingHorizontalLine: (_) => FlLine(
            color: theme.dividerColor.withValues(alpha: 0.5),
            strokeWidth: 0.5,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: step,
              getTitlesWidget: (value, meta) {
                if (value == 0) return const SizedBox.shrink();
                final label = value >= 1000
                    ? '${(value / 1000).toStringAsFixed(0)}K'
                    : value.toInt().toString();
                return Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                  textAlign: TextAlign.right,
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: labelEvery.toDouble(),
              getTitlesWidget: (value, meta) {
                final i = value.toInt();
                if (i % labelEvery != 0 || i >= series.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: kDefaultPadding / 4),
                  child: Text(
                    _fmtDateLabel(series[i].date, days),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.highlightColor,
                      fontSize: 10,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(series.length, (i) {
          final isTouched = touchedIndex == i;
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: series[i].value,
                color: isTouched ? color : color.withValues(alpha: 0.75),
                width: _barWidth(series.length),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(3),
                ),
              ),
            ],
          );
        }),
      ),
      duration: const Duration(milliseconds: 200),
    );
  }

  static int _labelInterval(int count) {
    if (count <= 7) return 1;
    if (count <= 14) return 2;
    if (count <= 31) return 5;
    if (count <= 90) return 10;
    if (count <= 180) return 20;
    return 30;
  }

  static double _barWidth(int count) {
    if (count <= 7) return 16;
    if (count <= 14) return 10;
    if (count <= 31) return 6;
    if (count <= 90) return 4;
    return 3;
  }

  static String _fmtDateLabel(String date, int days) {
    final d = DateTime.tryParse(date);
    if (d == null) return date;
    if (days <= 31) return '${d.day}/${d.month}';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    if (days <= 365) return '${months[d.month - 1]} ${d.day}';
    return '${months[d.month - 1]} ${d.year.toString().substring(2)}';
  }
}
