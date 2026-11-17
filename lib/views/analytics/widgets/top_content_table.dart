import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../models/analytics_model.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

enum AnalyticsSortKey { reactions, reposts, zaps, sats, date }

class AnalyticsTopContent extends StatefulWidget {
  const AnalyticsTopContent({super.key, required this.items});
  final List<ContentStat> items;

  @override
  State<AnalyticsTopContent> createState() => _AnalyticsTopContentState();
}

class _AnalyticsTopContentState extends State<AnalyticsTopContent> {
  AnalyticsSortKey _sort = AnalyticsSortKey.reactions;
  bool _asc = false;
  bool _restoredSort = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_restoredSort && isDesktopPlatform && widget.key is PageStorageKey) {
      final saved = PageStorage.maybeOf(context)?.readState(context);
      if (saved is (AnalyticsSortKey, bool)) {
        _sort = saved.$1;
        _asc = saved.$2;
      }
    }
    _restoredSort = true;
  }

  void _toggleSort(AnalyticsSortKey key) {
    setState(() {
      if (_sort == key) {
        _asc = !_asc;
      } else {
        _sort = key;
        _asc = false;
      }
      if (isDesktopPlatform && widget.key is PageStorageKey) {
        PageStorage.maybeOf(context)?.writeState(context, (_sort, _asc));
      }
    });
  }

  List<ContentStat> get _sorted {
    final list = [...widget.items];
    list.sort((a, b) {
      int diff;
      switch (_sort) {
        case AnalyticsSortKey.reactions:
          diff = a.reactionsCount.compareTo(b.reactionsCount);
        case AnalyticsSortKey.reposts:
          diff = a.repostsCount.compareTo(b.repostsCount);
        case AnalyticsSortKey.zaps:
          diff = a.zapsCount.compareTo(b.zapsCount);
        case AnalyticsSortKey.sats:
          diff = a.zapsSats.compareTo(b.zapsSats);
        case AnalyticsSortKey.date:
          diff = a.publishedAt.compareTo(b.publishedAt);
      }
      return _asc ? diff : -diff;
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = _sorted;

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
        child: Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            border: Border.all(color: theme.dividerColor, width: 0.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  kDefaultPadding,
                  kDefaultPadding,
                  kDefaultPadding,
                  kDefaultPadding / 2,
                ),
                child: Text(
                  context.t.analytics_top_content,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Divider(color: theme.dividerColor, height: 1, thickness: 0.5),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(kDefaultPadding * 2),
                  child: Center(
                    child: Text(
                      context.t.analytics_no_content,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.highlightColor,
                      ),
                    ),
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: constraints.maxWidth,
                      ),
                      child: _buildTable(context, theme, rows),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTable(
    BuildContext context,
    ThemeData theme,
    List<ContentStat> rows,
  ) {
    final rowHeight = isDesktopPlatform
        ? 44.0 *
              (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.0)
        : 44.0;
    return DataTable(
      headingRowHeight: 36,
      dataRowMinHeight: 44,
      dataRowMaxHeight: rowHeight,
      columnSpacing: 16,
      dividerThickness: 0.5,
      headingRowColor: WidgetStateProperty.all(Colors.transparent),
      dataRowColor: WidgetStateProperty.all(Colors.transparent),
      columns: [
        DataColumn(
          label: Text(context.t.analytics_col_rank, style: _headStyle(theme)),
        ),
        DataColumn(
          label: Text(
            context.t.analytics_col_content,
            style: _headStyle(theme),
          ),
        ),
        DataColumn(
          label: Text(context.t.analytics_col_kind, style: _headStyle(theme)),
        ),
        DataColumn(
          label: _SortHeader(
            icon: LucideIcons.calendar,
            label: context.t.analytics_col_date,
            active: _sort == AnalyticsSortKey.date,
            asc: _asc,
          ),
          onSort: (_, _) => _toggleSort(AnalyticsSortKey.date),
          numeric: true,
        ),
        DataColumn(
          label: _SortHeader(
            icon: LucideIcons.heart,
            label: context.t.analytics_col_reactions,
            active: _sort == AnalyticsSortKey.reactions,
            asc: _asc,
          ),
          onSort: (_, _) => _toggleSort(AnalyticsSortKey.reactions),
          numeric: true,
        ),
        DataColumn(
          label: _SortHeader(
            icon: LucideIcons.refreshCw,
            label: context.t.analytics_col_reposts,
            active: _sort == AnalyticsSortKey.reposts,
            asc: _asc,
          ),
          onSort: (_, _) => _toggleSort(AnalyticsSortKey.reposts),
          numeric: true,
        ),
        DataColumn(
          label: _SortHeader(
            icon: LucideIcons.zap,
            label: context.t.analytics_col_zaps,
            active: _sort == AnalyticsSortKey.zaps,
            asc: _asc,
          ),
          onSort: (_, _) => _toggleSort(AnalyticsSortKey.zaps),
          numeric: true,
        ),
        DataColumn(
          label: _SortHeader(
            icon: LucideIcons.bitcoin,
            label: context.t.analytics_col_sats,
            active: _sort == AnalyticsSortKey.sats,
            asc: _asc,
          ),
          onSort: (_, _) => _toggleSort(AnalyticsSortKey.sats),
          numeric: true,
        ),
      ],
      rows: List.generate(rows.length, (i) {
        final item = rows[i];
        final kindInfo = _kindInfo(
          item.kind,
          context.t.analytics_kind_note,
          context.t.analytics_kind_article,
          context.t.analytics_kind_draft,
        );
        final date = item.publishedAt > 0
            ? _fmtDate(
                DateTime.fromMillisecondsSinceEpoch(item.publishedAt * 1000),
              )
            : '—';
        return DataRow(
          cells: [
            DataCell(
              Text(
                '${i + 1}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ),
            DataCell(
              SizedBox(
                width: context.isTablet ? 280 : 180,
                child: Text(
                  item.title.isNotEmpty
                      ? item.title
                      : item.summary.isNotEmpty
                      ? item.summary
                      : context.t.analytics_no_content_text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    decoration: item.kind == 1
                        ? TextDecoration.underline
                        : null,
                    decorationColor: theme.highlightColor,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              onTap: item.kind == 1
                  ? () => openNoteOnYakiHonne(item.eventId, item.kind)
                  : null,
            ),
            DataCell(
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding / 2 - 2,
                  vertical: kDefaultPadding / 4 - 3,
                ),
                decoration: BoxDecoration(
                  color: kindInfo.$2.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(kDefaultPadding / 4),
                ),
                child: Text(
                  kindInfo.$1,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: kindInfo.$2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            DataCell(
              Text(
                date,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ),
            DataCell(
              Text('${item.reactionsCount}', style: theme.textTheme.bodySmall),
            ),
            DataCell(
              Text('${item.repostsCount}', style: theme.textTheme.bodySmall),
            ),
            DataCell(
              Text('${item.zapsCount}', style: theme.textTheme.bodySmall),
            ),
            DataCell(
              Text(
                _fmtSats(item.zapsSats),
                style: theme.textTheme.bodySmall?.copyWith(color: Colors.amber),
              ),
            ),
          ],
        );
      }),
    );
  }

  static TextStyle _headStyle(ThemeData t) => t.textTheme.labelSmall!.copyWith(
    color: t.highlightColor,
    letterSpacing: 0.3,
  );

  static (String, Color) _kindInfo(
    int kind,
    String note,
    String article,
    String draft,
  ) {
    switch (kind) {
      case 1:
        return (note, const Color(0xFF3b82f6));
      case 30023:
        return (article, const Color(0xFF8b5cf6));
      case 30024:
        return (draft, const Color(0xFF6b7280));
      default:
        return ('Kind $kind', const Color(0xFF6b7280));
    }
  }

  static String _fmtDate(DateTime d) {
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
    return '${months[d.month - 1]} ${d.day}';
  }

  static String _fmtSats(int n) {
    if (n == 0) return '0';
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }
}

/// Icon-only sortable column header. The label survives as the tooltip —
/// without it these are mystery meat, and screen readers get nothing.
class _SortHeader extends StatelessWidget {
  const _SortHeader({
    required this.icon,
    required this.label,
    required this.active,
    required this.asc,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool asc;

  @override
  Widget build(BuildContext context) {
    final color = active ? Colors.amber : Theme.of(context).highlightColor;
    return Tooltip(
      message: label,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(icon, size: 15, color: color),
          if (active) ...[
            const SizedBox(width: kDefaultPadding / 4 - 3),
            AppIcon(
              asc ? LucideIcons.arrowUp : LucideIcons.arrowDown,
              size: 12,
              color: color,
            ),
          ],
        ],
      ),
    );
  }
}
