import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import '../../logic/manage_community_cubit/manage_community_cubit.dart';
import '../../models/creator_community.dart';
import '../../utils/utils.dart';
import '../widgets/fluid_glass_tab_bar.dart';
import '../widgets/glass/yaki_glass_nav_app_bar.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import 'widgets/community_common.dart';
import 'widgets/manage/community_tabs.dart';
import 'widgets/manage/manage_access_tab.dart';
import 'widgets/manage/manage_common.dart';
import 'widgets/manage/manage_info_tab.dart';
import 'widgets/manage/manage_invites_tab.dart';
import 'widgets/manage/manage_members_tab.dart';

class ManageCommunityPage extends StatefulWidget {
  const ManageCommunityPage({
    super.key,
    required this.community,
    required this.communities,
  });

  final CreatorCommunity community;
  final CreatorCommunitiesCubit communities;

  /// Returns true when the community was deleted.
  static Route<bool> route(
    CreatorCommunity community,
    CreatorCommunitiesCubit communities,
  ) => MaterialPageRoute(
    builder: (_) => BlocProvider(
      create: (_) => communities.manage(community)..load(),
      child: ManageCommunityPage(
        community: community,
        communities: communities,
      ),
    ),
  );

  @override
  State<ManageCommunityPage> createState() => _ManageCommunityPageState();
}

class _ManageCommunityPageState extends State<ManageCommunityPage>
    with SingleTickerProviderStateMixin {
  late final _tabs = TabController(length: 4, vsync: this);

  /// Kept when a later answer no longer lists the community.
  late CreatorCommunity _community = widget.community;

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  /// Here and not in its tab, which is gone when another one is opened.
  Future<void> _delete() async {
    final cubit = context.read<ManageCommunityCubit>();
    final name = _community.name;
    final isConfirmed = await confirmManageAction(
      context,
      title: context.t.cm_delete_title(name: name),
      description: _community.isForSubscribers
          ? context.t.cm_delete_sub_desc
          : context.t.cm_delete_desc,
      button: context.t.delete,
      isDestructive: true,
    );
    if (!isConfirmed) return;

    var result = await cubit.deleteCommunity();
    while (result == ManageResult.stillInPlans) {
      if (!mounted) return;
      if (!_isInFront) return removeCoveredPage(context);
      final triesAgain = await confirmManageAction(
        context,
        title: context.t.cm_still_in_plans(name: name),
        description: context.t.cm_still_in_plans_desc,
        button: context.t.checkout_retry,
      );
      if (!triesAgain) break;
      result = await cubit.finishDeleting();
    }
    if (!mounted) return;
    showManageResult(context, result, success: context.t.cm_deleted);
    if (result != ManageResult.done && result != ManageResult.stillInPlans) {
      return;
    }
    _isInFront ? Navigator.of(context).pop(true) : removeCoveredPage(context);
  }

  /// Still mounted while it closes, when closing again takes the next page.
  bool get _isInFront => ModalRoute.of(context)?.isCurrent ?? false;

  @override
  Widget build(BuildContext context) {
    final top = yakiGlassScaffoldTopInset(context);
    final padding = EdgeInsets.fromLTRB(
      kDefaultPadding / 1.5,
      top + FluidGlassTabBar.kFloatingBarHeight - kManageTabsOverlap,
      kDefaultPadding / 1.5,
      MediaQuery.paddingOf(context).bottom + kDefaultPadding,
    );

    return BlocConsumer<CreatorCommunitiesCubit, CreatorCommunitiesState>(
      bloc: widget.communities,
      listenWhen: (before, state) =>
          before.deleted != state.deleted &&
          state.deleted.contains(_community.groupId),
      listener: (context, _) {
        // The page that is deleting still has to tell how it went.
        final cubit = context.read<ManageCommunityCubit>();
        if (cubit.state.task != ManageTask.delete) removeCoveredPage(context);
      },
      builder: (context, state) {
        _community = state.communities.firstWhere(
          (c) => c.groupId == _community.groupId,
          orElse: () => _community,
        );
        return YakiGlassScaffold(
          appBar: YakiGlassNavAppBar(
            title: context.t.cm_manage,
            subtitle: _community.name,
            showsTitle: true,
          ),
          body: Material(
            type: MaterialType.transparency,
            child: Stack(
              children: [
                Positioned.fill(
                  child: TabBarView(
                    controller: _tabs,
                    children: [
                      ManageInfoTab(
                        onDelete: () => unawaited(_delete()),
                        padding: padding,
                      ),
                      ManageAccessTab(padding: padding),
                      ManageMembersTab(padding: padding),
                      ManageInvitesTab(
                        community: _community,
                        arePlansKnown: state.arePlansKnown,
                        padding: padding,
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: top - kManageTabsOverlap,
                  left: 0,
                  right: 0,
                  child: ReadableColumn(
                    child: CommunityTabs(
                      controller: _tabs,
                      labels: [
                        context.t.cm_info,
                        context.t.cm_access,
                        context.t.cm_members_title,
                        context.t.cm_invites,
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
