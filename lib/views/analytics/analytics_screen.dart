import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../logic/analytics_cubit/analytics_cubit.dart';
import '../../logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import '../../models/analytics_model.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import '../main/home_screen.dart';
import '../main/widgets/trial_banner.dart';
import 'widgets/chart_card.dart';
import 'widgets/content_drilldown_sheet.dart';
import 'widgets/refresh_row.dart';
import 'widgets/stat_cards.dart';
import 'widgets/sync_banner.dart';
import 'widgets/top_content_table.dart';

class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final insets = HomeNav.maybeOf(context);

    return BlocBuilder<YakiProAuthCubit, YakiProAuthState>(
      buildWhen: (prev, curr) =>
          prev.user?.isPro != curr.user?.isPro ||
          prev.user?.isTrialing != curr.user?.isTrialing,
      builder: (context, authState) {
        // Extended history and content drilldown are paid-Pro-only — the
        // trial unlocks other Pro features but not these, so a trialing
        // account must still hit the upsells like a basic user would.
        final hasFullAccess =
            (authState.user?.isPro ?? false) &&
            !(authState.user?.isTrialing ?? false);

        return BlocBuilder<AnalyticsCubit, AnalyticsState>(
          builder: (context, state) {
            // The four chart cards are rendered once here and laid out
            // single-column on phones, 2x2 on tablets.
            final charts = <AnalyticsChartBody>[
              AnalyticsChartBody(
                key: const PageStorageKey('analytics-sats'),
                title: context.t.analytics_chart_sats,
                seriesBuilder: (days, s) =>
                    filterAndAggregate(s?.dailyZapsSats ?? [], days),
                barColor: Colors.amber,
                valueLabel: context.t.analytics_chart_sats_label,
                stats: state.stats,
                defaultDays: 30,
                hasFullAccess: hasFullAccess,
                drilldownBuilder: (start, end) =>
                    engagementInRange(
                          records: state.stats?.engagementRecords ?? const [],
                          contentById: _contentById(state),
                          type: 'zap',
                          start: start,
                          end: end,
                          sumSats: true,
                        )
                        .map(
                          (e) => DrilldownItem(
                            content: e.$1,
                            metric: '${_fmt(e.$2.toInt())} sats',
                          ),
                        )
                        .toList(),
              ),
              AnalyticsChartBody(
                key: const PageStorageKey('analytics-engagement'),
                title: context.t.analytics_chart_engagement,
                seriesBuilder: (days, s) =>
                    filterAndAggregate(s?.dailyReactions ?? [], days),
                barColor: const Color(0xFFf59e0b),
                valueLabel: context.t.analytics_chart_engagement_label,
                stats: state.stats,
                defaultDays: 30,
                hasFullAccess: hasFullAccess,
                drilldownBuilder: (start, end) =>
                    engagementInRange(
                          records: state.stats?.engagementRecords ?? const [],
                          contentById: _contentById(state),
                          type: 'reaction',
                          start: start,
                          end: end,
                        )
                        .map(
                          (e) => DrilldownItem(
                            content: e.$1,
                            metric: '${e.$2.toInt()} reactions',
                          ),
                        )
                        .toList(),
              ),
              AnalyticsChartBody(
                key: const PageStorageKey('analytics-followers'),
                title: context.t.analytics_chart_followers,
                seriesBuilder: (days, s) =>
                    filterAndAggregate(s?.dailyFollowers ?? [], days),
                barColor: const Color(0xFF6366f1),
                valueLabel: context.t.analytics_chart_followers_label,
                stats: state.stats,
                defaultDays: 365,
                hasFullAccess: hasFullAccess,
                followerRecords: state.stats?.followerRecords ?? const [],
              ),
              AnalyticsChartBody(
                key: const PageStorageKey('analytics-publishing'),
                title: context.t.analytics_chart_publishing,
                seriesBuilder: (days, s) =>
                    filterAndAggregate(s?.dailyNotes ?? [], days),
                barColor: const Color(0xFF6366f1),
                valueLabel: context.t.analytics_chart_publishing_label,
                stats: state.stats,
                defaultDays: 30,
                hasFullAccess: hasFullAccess,
                drilldownBuilder: (start, end) =>
                    contentPublishedInRange(state.allContent, start, end).map((
                      c,
                    ) {
                      final kindLabel = c.kind == 30023
                          ? context.t.analytics_kind_article
                          : context.t.analytics_kind_note;
                      return DrilldownItem(content: c, metric: kindLabel);
                    }).toList(),
              ),
            ];

            return ReadableColumn(
              maxWidth: 960,
              child: CustomScrollView(
                controller: scrollController,
                slivers: [
                  SliverToBoxAdapter(
                    child: SizedBox(height: insets?.topInset ?? 0),
                  ),
                  if (isDesktopPlatform)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          kDefaultPadding,
                          kDefaultPadding,
                          kDefaultPadding,
                          0,
                        ),
                        child: Text(
                          context.t.nav_analytics,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  BlocBuilder<YakiProAuthCubit, YakiProAuthState>(
                    buildWhen: (prev, curr) =>
                        prev.user?.isTrialing != curr.user?.isTrialing ||
                        prev.user?.trialDaysRemaining !=
                            curr.user?.trialDaysRemaining,
                    builder: (context, authState) {
                      final user = authState.user;
                      if (user == null || !user.isTrialing) {
                        return const SliverToBoxAdapter(
                          child: SizedBox.shrink(),
                        );
                      }
                      return SliverToBoxAdapter(
                        child: TrialBanner(
                          daysRemaining: user.trialDaysRemaining,
                        ),
                      );
                    },
                  ),
                  if (state.isSyncing)
                    AnalyticsSyncBanner(state: state)
                  else if (state.phase == SyncPhase.error)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(kDefaultPadding),
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: kDefaultPadding,
                          children: [
                            Text(context.t.errorUpdatingData),
                            TextButton(
                              onPressed: () =>
                                  context.read<AnalyticsCubit>().initialize(),
                              child: Text(context.t.sub_retry),
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (state.hasData || state.phase == SyncPhase.live)
                    AnalyticsRefreshRow(state: state),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: kDefaultPadding),
                  ),
                  AnalyticsStatCards(stats: state.stats),
                  const SliverToBoxAdapter(
                    child: SizedBox(height: kDefaultPadding),
                  ),
                  if (!isDesktopPlatform && context.isTablet)
                    SliverPadding(
                      padding: const EdgeInsetsGeometry.symmetric(
                        horizontal: kDefaultPadding / 2,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: charts[0]),
                                Expanded(child: charts[1]),
                              ],
                            ),
                            const SizedBox(height: kDefaultPadding),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: charts[2]),
                                Expanded(child: charts[3]),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  else if (isDesktopPlatform)
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: kDefaultPadding / 2,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final scale = MediaQuery.textScalerOf(context)
                                .scale(1)
                                .clamp(1.0, 2.0);
                            final columns = constraints.maxWidth / scale >= 840
                                ? 2
                                : 1;
                            final width = constraints.maxWidth / columns;
                            return Wrap(
                              runSpacing: kDefaultPadding,
                              children: [
                                for (final chart in charts)
                                  SizedBox(width: width, child: chart),
                              ],
                            );
                          },
                        ),
                      ),
                    )
                  else ...[
                    for (final chart in charts) ...[
                      SliverToBoxAdapter(child: chart),
                      const SliverToBoxAdapter(
                        child: SizedBox(height: kDefaultPadding),
                      ),
                    ],
                  ],
                  if (state.topContent.isNotEmpty) ...[
                    if (context.isTablet)
                      const SliverToBoxAdapter(
                        child: SizedBox(height: kDefaultPadding),
                      ),
                    AnalyticsTopContent(
                      key: const PageStorageKey('analytics-top-content'),
                      items: state.topContent,
                    ),
                  ],
                  SliverToBoxAdapter(
                    child: SizedBox(height: insets?.bottomInset ?? 100),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  static String _fmt(int n) {
    if (n >= 1000000) return '${(n / 1000000).toStringAsFixed(1)}M';
    if (n >= 1000) return '${(n / 1000).toStringAsFixed(1)}K';
    return n.toString();
  }

  static Map<String, ContentStat> _contentById(AnalyticsState state) => {
    for (final c in state.allContent) c.eventId: c,
  };
}
