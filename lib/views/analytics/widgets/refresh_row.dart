import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../logic/analytics_cubit/analytics_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

/// Shown once a sync has finished: a small pill saying when data was last
/// synced, tappable to wipe the cache and re-fetch everything from scratch.
class AnalyticsRefreshRow extends StatelessWidget {
  const AnalyticsRefreshRow({super.key, required this.state});
  final AnalyticsState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          kDefaultPadding,
          kDefaultPadding / 2,
          kDefaultPadding,
          0,
        ),
        child: Align(
          alignment: Alignment.centerRight,
          child: InkWell(
            highlightColor: Colors.transparent,
            splashColor: Colors.transparent,
            onTap: () => context.read<AnalyticsCubit>().refresh(),
            borderRadius: BorderRadius.circular(kDefaultPadding),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding / 2,
                vertical: kDefaultPadding / 4,
              ),

              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(kDefaultPadding),
                border: Border.all(color: theme.dividerColor, width: 0.5),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppIcon(
                    FeatureIcons.refresh,
                    size: 13,
                    color: theme.primaryColorDark,
                  ),
                  const SizedBox(width: kDefaultPadding / 4),
                  Text(
                    context.t.analytics_reload_all,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.primaryColorDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (state.lastSyncedAt > 0) ...[
                    Text(
                      ' · ',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.highlightColor,
                      ),
                    ),
                    Text(
                      _synced(
                        state.lastSyncedAt,
                        context.t.analytics_time_just_now,
                      ),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.highlightColor,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _synced(int ts, String justNow) {
    final diff = DateTime.now().difference(
      DateTime.fromMillisecondsSinceEpoch(ts * 1000),
    );
    if (diff.inMinutes < 1) return justNow;
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}
