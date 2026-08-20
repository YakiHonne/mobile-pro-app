import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../logic/yaki_points_cubit/yaki_points_cubit.dart';
import '../../models/points_system_models.dart';
import '../../models/yakipro_user_model.dart';
import '../../utils/utils.dart';
import '../widgets/app_icon.dart';
import '../widgets/glass/yaki_glass_icon_button.dart';
import '../widgets/glass/yaki_glass_nav_app_bar.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import '../widgets/profile_picture.dart';
import 'widgets/income_chart.dart';
import 'widgets/one_time_reward_container.dart';
import 'widgets/point_container.dart';
import 'widgets/repeated_reward_container.dart';
import 'widgets/xp_container.dart';

class YakiPointsScreen extends StatelessWidget {
  const YakiPointsScreen({super.key, required this.user});
  final YakiProUser user;

  static Route<void> route(YakiProUser user) {
    return MaterialPageRoute(
      builder: (_) => BlocProvider(
        create: (_) => YakiPointsCubit()..load(),
        child: YakiPointsScreen(user: user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return YakiGlassScaffold(
      appBar: YakiGlassNavAppBar(
        title: context.t.points_title,
        actions: [
          YakiGlassIconButton(
            icon: LucideIcons.info,
            onTap: () => openWebPage(url: pointsSystemUrl),
          ),
        ],
      ),
      body: BlocBuilder<YakiPointsCubit, YakiPointsState>(
        builder: (context, state) {
          if (state.status == YakiPointsStatus.loading ||
              state.status == YakiPointsStatus.initial) {
            return Center(
              child: SpinKitCircle(color: theme.primaryColor, size: 32),
            );
          }

          if (state.status == YakiPointsStatus.error ||
              state.userGlobalStats == null) {
            return _ErrorState(
              onRetry: () => context.read<YakiPointsCubit>().load(),
            );
          }

          return RefreshIndicator(
            onRefresh: () => context.read<YakiPointsCubit>().load(),
            child: _PointsBody(state: state),
          );
        },
      ),
    );
  }
}

class _PointsBody extends StatelessWidget {
  const _PointsBody({required this.state});
  final YakiPointsState state;

  @override
  Widget build(BuildContext context) {
    final isTablet = context.isTablet;

    return ReadableColumn(
      maxWidth: 900,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: isTablet ? kDefaultPadding : kDefaultPadding / 2,
        ),
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: _ProfileHeader()),

            const SliverToBoxAdapter(
              child: SizedBox(height: kDefaultPadding / 2),
            ),

            if (isTablet)
              SliverToBoxAdapter(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: _ChartContainer(state: state)),
                    const SizedBox(width: kDefaultPadding / 2),
                    Expanded(
                      child: Column(
                        children: [
                          XpContainer(state: state),
                          const SizedBox(height: kDefaultPadding / 2),
                          PointContainer(state: state),
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              SliverToBoxAdapter(child: XpContainer(state: state)),
              const SliverToBoxAdapter(
                child: SizedBox(height: kDefaultPadding / 2),
              ),
              SliverToBoxAdapter(child: PointContainer(state: state)),
              const SliverToBoxAdapter(
                child: SizedBox(height: kDefaultPadding / 2),
              ),
              SliverToBoxAdapter(child: _ChartContainer(state: state)),
            ],

            const SliverToBoxAdapter(child: SizedBox(height: kDefaultPadding)),

            // One-time rewards section
            if (state.userGlobalStats!.onetimePointStandards.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Text(
                  context.t.points_one_time_rewards,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).primaryColorDark,
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: kDefaultPadding / 2),
              ),
              if (isTablet) _itemsGrid(state, isTablet) else _itemsList(state),
            ],

            const SliverToBoxAdapter(child: SizedBox(height: kDefaultPadding)),

            // Repeated rewards section
            if (state.userGlobalStats!.repeatedPointStandards.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Text(
                  context.t.points_repeated_rewards,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).primaryColorDark,
                  ),
                ),
              ),
              const SliverToBoxAdapter(
                child: SizedBox(height: kDefaultPadding / 2),
              ),
              if (isTablet)
                _itemsGrid2(state, isTablet)
              else
                _itemsList2(state),
            ],

            const SliverToBoxAdapter(
              child: SizedBox(height: kBottomNavigationBarHeight),
            ),
          ],
        ),
      ),
    );
  }

  SliverList _itemsList2(YakiPointsState state) {
    return SliverList.separated(
      itemBuilder: (context, index) {
        final standard = state.userGlobalStats!.repeatedPointStandards.values
            .toList()[index];
        final standardAction = state.userGlobalStats!.actions[standard.id];

        int cooldownVal = 0;
        int collectedPoints = 0;

        if (standard.cooldown == 0) {
          cooldownVal = -1;
          if (standardAction != null) {
            collectedPoints = standardAction.allTimePoints;
          }
        } else {
          if (standardAction != null) {
            final actionUnixTimeStamp =
                standardAction.lastUpdated.millisecondsSinceEpoch ~/ 1000 +
                standard.cooldown;
            final currentUnixTimeStamp =
                DateTime.now().millisecondsSinceEpoch ~/ 1000;

            if (actionUnixTimeStamp > currentUnixTimeStamp) {
              final remaining = actionUnixTimeStamp - currentUnixTimeStamp;
              cooldownVal = Duration(seconds: remaining).inMinutes;
            }

            collectedPoints = standardAction.allTimePoints;
          }
        }

        return RepeatedRewardContainer(
          standard: standard,
          cooldownVal: cooldownVal,
          collectedPoints: collectedPoints,
        );
      },
      itemCount: state.userGlobalStats!.repeatedPointStandards.values.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: kDefaultPadding / 2),
    );
  }

  SliverMasonryGrid _itemsGrid2(YakiPointsState state, bool isTablet) {
    return SliverMasonryGrid.extent(
      maxCrossAxisExtent: isTablet ? 360 : 200,
      mainAxisSpacing: kDefaultPadding / 2,
      crossAxisSpacing: kDefaultPadding / 2,
      itemBuilder: (context, index) {
        final standard = state.userGlobalStats!.repeatedPointStandards.values
            .toList()[index];
        final standardAction = state.userGlobalStats!.actions[standard.id];

        int cooldownVal = 0;
        int collectedPoints = 0;

        if (standard.cooldown == 0) {
          cooldownVal = -1;
          if (standardAction != null) {
            collectedPoints = standardAction.allTimePoints;
          }
        } else {
          if (standardAction != null) {
            final actionUnixTimeStamp =
                standardAction.lastUpdated.millisecondsSinceEpoch ~/ 1000 +
                standard.cooldown;
            final currentUnixTimeStamp =
                DateTime.now().millisecondsSinceEpoch ~/ 1000;

            if (actionUnixTimeStamp > currentUnixTimeStamp) {
              final remaining = actionUnixTimeStamp - currentUnixTimeStamp;
              cooldownVal = Duration(seconds: remaining).inMinutes;
            }

            collectedPoints = standardAction.allTimePoints;
          }
        }

        return RepeatedRewardContainer(
          standard: standard,
          cooldownVal: cooldownVal,
          collectedPoints: collectedPoints,
        );
      },
      childCount: state.userGlobalStats!.repeatedPointStandards.values.length,
    );
  }

  SliverList _itemsList(YakiPointsState state) {
    return SliverList.separated(
      itemBuilder: (context, index) {
        final standard = state.userGlobalStats!.onetimePointStandards.values
            .toList()[index];
        final standardAction = state.userGlobalStats!.actions[standard.id];

        final isCompleted = standard.count == standardAction?.count;
        final remainingAttempts = standard.count - (standardAction?.count ?? 0);

        int total = 0;
        int count = 0;

        if (standardAction != null) {
          total = standardAction.allTimePoints;
          count = standardAction.allTimePoints;
        } else {
          total = standard.points.isNotEmpty ? standard.points.first : 0;
        }

        return OneTimeRewardContainer(
          standard: standard,
          count: count,
          total: total,
          isCompleted: isCompleted,
          standardAction: standardAction,
          remainingAttempts: remainingAttempts,
        );
      },
      itemCount: state.userGlobalStats!.onetimePointStandards.values.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: kDefaultPadding / 2),
    );
  }

  SliverMasonryGrid _itemsGrid(YakiPointsState state, bool isTablet) {
    return SliverMasonryGrid.extent(
      maxCrossAxisExtent: isTablet ? 360 : 200,
      mainAxisSpacing: kDefaultPadding / 2,
      crossAxisSpacing: kDefaultPadding / 2,
      itemBuilder: (context, index) {
        final standard = state.userGlobalStats!.onetimePointStandards.values
            .toList()[index];
        final standardAction = state.userGlobalStats!.actions[standard.id];

        final isCompleted = standard.count == standardAction?.count;
        final remainingAttempts = standard.count - (standardAction?.count ?? 0);

        int total = 0;
        int count = 0;

        if (standardAction != null) {
          total = standardAction.allTimePoints;
          count = standardAction.allTimePoints;
        } else {
          total = standard.points.isNotEmpty ? standard.points.first : 0;
        }

        return OneTimeRewardContainer(
          standard: standard,
          count: count,
          total: total,
          isCompleted: isCompleted,
          standardAction: standardAction,
          remainingAttempts: remainingAttempts,
        );
      },
      childCount: state.userGlobalStats!.onetimePointStandards.values.length,
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      children: [
        SizedBox(height: yakiGlassScaffoldTopInset(context)),
        ProfilePicture2(
          size: 120,
          image: nostrRepository.currentMetadata.picture,
          pubkey: nostrRepository.currentMetadata.pubkey,
          padding: 0,
          strokeWidth: 3,
          strokeColor: theme.scaffoldBackgroundColor,
          onClicked: () {},
        ),
      ],
    );
  }
}

class _ChartContainer extends StatelessWidget {
  const _ChartContainer({required this.state});
  final YakiPointsState state;

  @override
  Widget build(BuildContext context) {
    final stats = state.userGlobalStats!;
    final chartList = stats.repeatedPointStandards.values.map((standard) {
      return Chart(standard: standard, action: stats.actions[standard.id]);
    }).toList();

    return PointsIncomeChart(chart: chartList);
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(FeatureIcons.reward, size: 40, color: theme.highlightColor),
          const SizedBox(height: kDefaultPadding / 2 + 2),
          Text(
            context.t.points_error,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: kDefaultPadding),
          TextButton(onPressed: onRetry, child: Text(context.t.sub_retry)),
        ],
      ),
    );
  }
}
