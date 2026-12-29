import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import '../../logic/community_sync_cubit/community_sync_cubit.dart';
import '../../models/creator_community.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';
import '../widgets/glass/yaki_glass_nav_app_bar.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import 'manage_community_page.dart';
import 'widgets/community_common.dart';
import 'widgets/community_numbers.dart';
import 'widgets/community_people.dart';
import 'widgets/community_settings.dart';
import 'widgets/sync/community_sync_sheet.dart';

/// What the page can do. Anything left out is shown but locked.
class CommunityActions {
  const CommunityActions({
    this.onSync,
    this.onManage,
    this.onPartOfSubscription,
    this.onAutoSync,
    this.onGraceDays,
    this.canJoinSubscription = true,
  });

  final ValueChanged<CreatorCommunity>? onSync;
  final ValueChanged<CreatorCommunity>? onManage;
  final ValueChanged<bool>? onPartOfSubscription;
  final ValueChanged<bool>? onAutoSync;
  final ValueChanged<int>? onGraceDays;

  /// Whether its relay works with subscriptions.
  final bool canJoinSubscription;
}

class CommunityPage extends StatefulWidget {
  const CommunityPage({
    super.key,
    required this.community,
    required this.cubit,
    this.actions = const CommunityActions(),
  });

  final CreatorCommunity community;
  final CreatorCommunitiesCubit cubit;
  final CommunityActions actions;

  static Route<void> route(
    CreatorCommunity community,
    CreatorCommunitiesCubit cubit,
  ) => MaterialPageRoute(
    builder: (context) => CommunityPage(
      community: community,
      cubit: cubit,
      actions: CommunityActions(
        canJoinSubscription: cubit.worksWithSubscriptions(community.groupId),
        onSync: (community) => unawaited(
          showCommunitySyncSheet(context, cubit, community, CommunityTask.sync),
        ),
        onPartOfSubscription: (isPart) => unawaited(
          showCommunitySyncSheet(
            context,
            cubit,
            community,
            isPart ? CommunityTask.addToSubscription : CommunityTask.takeOut,
          ),
        ),
        onAutoSync: (isOn) => unawaited(
          _save(
            context,
            cubit.saveSettings(community.groupId, isAutoSync: isOn),
          ),
        ),
        onGraceDays: (days) => unawaited(
          _save(
            context,
            cubit.saveSettings(community.groupId, graceDays: days),
          ),
        ),
        onManage: (community) async {
          final isDeleted = await Navigator.of(
            context,
          ).push(ManageCommunityPage.route(community, cubit));
          if (context.mounted &&
              ((isDeleted ?? false) ||
                  cubit.state.deleted.contains(community.groupId))) {
            _close(context);
          }
        },
      ),
    ),
  );

  static Future<void> _save(BuildContext context, Future<bool> saving) async {
    final failed = context.t.cm_action_failed;
    if (!await saving) BotToastUtils.showError(failed);
  }

  /// Only while in front: closing twice would take the page below with it.
  static void _close(BuildContext context) {
    if (ModalRoute.of(context)?.isCurrent ?? false) {
      Navigator.of(context).pop();
    }
  }

  @override
  State<CommunityPage> createState() => _CommunityPageState();
}

class _CommunityPageState extends State<CommunityPage> {
  /// Kept when a later answer no longer lists the community.
  late CreatorCommunity _community = widget.community;

  static const _side = kDefaultPadding / 1.5;

  Future<void> _openInYakiHonne(String link) async {
    final failed = context.t.inaccessibleLink.capitalizeFirst();
    var isOpen = false;
    try {
      // Only an external launch lets YakiHonne's app take the link.
      isOpen = await launchUrl(
        Uri.parse(link),
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      lg.i('CommunityPage.open: ${e.runtimeType}');
    }
    if (!isOpen) BotToastUtils.showError(failed);
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CreatorCommunitiesCubit, CreatorCommunitiesState>(
      bloc: widget.cubit,
      // Manage community was left while it was still deleting.
      listenWhen: (before, state) =>
          before.deleted != state.deleted &&
          state.deleted.contains(_community.groupId),
      listener: (context, _) {
        removeCoveredPage(context);
        CommunityPage._close(context);
      },
      builder: (context, state) {
        _community = state.communities.firstWhere(
          (c) => c.groupId == _community.groupId,
          // Its old numbers must not look like current ones.
          orElse: () => _community.withStatus(
            isForSubscribers: _community.isForSubscribers,
            data: null,
          ),
        );
        return YakiGlassScaffold(
          appBar: YakiGlassNavAppBar(title: _community.name, showsTitle: true),
          body: Material(
            type: MaterialType.transparency,
            child: ReadableColumn(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(
                      _side,
                      yakiGlassScaffoldTopInset(context),
                      _side,
                      MediaQuery.paddingOf(context).bottom + kDefaultPadding,
                    ),
                    sliver: SliverMainAxisGroup(slivers: _slivers(state)),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  List<Widget> _slivers(CreatorCommunitiesState state) {
    final community = _community;
    final actions = widget.actions;
    final data = community.data;
    final sync = actions.onSync;
    final manage = actions.onManage;
    final changes = community.changes;
    final link = community.yakiHonneLink;

    return [
      SliverToBoxAdapter(child: _Hero(community)),
      if (community.isForSubscribers) ...[
        SliverToBoxAdapter(
          child: CommunityNumbers(
            community: community,
            activeSubscribers: state.activeSubscribers,
          ),
        ),
        if (state.activeSubscribers == null)
          SliverPadding(
            padding: const EdgeInsets.only(top: kDefaultPadding / 2),
            sliver: SliverToBoxAdapter(
              child: state.isLoading
                  ? SpinKitCircle(
                      color: Theme.of(context).primaryColorDark,
                      size: 24,
                    )
                  : CommunityRetryCard(
                      message: context.t.cm_numbers_failed,
                      onRetry: widget.cubit.load,
                    ),
            ),
          ),
        if (changes > 0)
          SliverPadding(
            padding: const EdgeInsets.only(top: kDefaultPadding / 1.5),
            sliver: SliverToBoxAdapter(
              child: TextButton.icon(
                style: communityPrimaryButtonStyle(context).copyWith(
                  minimumSize: const WidgetStatePropertyAll(
                    Size.fromHeight(48),
                  ),
                ),
                // It could have been taken out of the subscription.
                onPressed: sync == null || !state.arePlansKnown
                    ? null
                    : () => sync(community),
                icon: const Icon(LucideIcons.refreshCw, size: 16),
                label: Text(
                  changes == 1
                      ? context.t.cm_sync_one
                      : context.t.cm_sync(number: '$changes'),
                ),
              ),
            ),
          ),
        if (data != null) ...[
          CommunityPeople(
            title: context.t.cm_paid_waiting,
            people: data.waiting,
            detail: (person) => person.at == 0
                ? ''
                : context.t.cm_since(date: communityDate(context, person.at)),
          ),
          CommunityPeople(
            title: context.t.cm_sub_ended,
            people: data.ended,
            detail: (person) {
              if (person.at == 0) return '';
              return person.isDue
                  ? context.t.cm_ended(date: communityDate(context, person.at))
                  : context.t.cm_removed_on(
                      date: communityDate(
                        context,
                        person.at + data.graceDays * Duration.secondsPerDay,
                      ),
                    );
            },
          ),
        ],
      ],
      SliverToBoxAdapter(
        child: CommunitySettings(
          community: community,
          lockedReason: !state.arePlansKnown
              ? null
              : !state.hasPrices
              ? context.t.cm_needs_plans
              : !actions.canJoinSubscription
              ? context.t.cm_relay_no_subs_note
              : null,
          // Not while what it shows is being replaced.
          onPartOfSubscription:
              state.arePlansKnown &&
                  !state.isLoading &&
                  (community.isForSubscribers
                      ? state.activeSubscribers != null
                      : state.hasPrices && actions.canJoinSubscription)
              ? actions.onPartOfSubscription
              : null,
          onAutoSync: state.isSavingSettings ? null : actions.onAutoSync,
          onGraceDays: state.isSavingSettings ? null : actions.onGraceDays,
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.only(top: kDefaultPadding),
        sliver: SliverToBoxAdapter(
          child: CommunityRows(
            isFilled: true,
            children: [
              _LinkRow(
                icon: LucideIcons.settings2,
                title: context.t.cm_manage,
                trailing: LucideIcons.chevronRight,
                onTap: manage == null ? null : () => manage(community),
              ),
              _LinkRow(
                icon: LucideIcons.messagesSquare,
                title: context.t.cm_open_yakihonne,
                subtitle: context.t.cm_open_yakihonne_desc,
                trailing: LucideIcons.externalLink,
                onTap: link == null ? null : () => _openInYakiHonne(link),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.community);

  final CreatorCommunity community;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 14),
      child: Row(
        spacing: 14,
        children: [
          CommunityAvatar(
            name: community.name,
            picture: community.picture,
            size: 56,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  community.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                ...communityDetails(context, community),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow({
    required this.icon,
    required this.title,
    required this.trailing,
    required this.onTap,
    this.subtitle,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final IconData trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? kCommunityLockedOpacity : 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: kCommunityRowPadding,
              child: Row(
                spacing: kDefaultPadding / 2,
                children: [
                  Icon(icon, size: 18, color: theme.primaryColorDark),
                  Expanded(
                    child: CommunityRowText(title: title, subtitle: subtitle),
                  ),
                  Icon(trailing, size: 18, color: theme.highlightColor),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
