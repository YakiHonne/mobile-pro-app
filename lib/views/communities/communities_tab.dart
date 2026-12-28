import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import '../../models/creator_community.dart';
import '../../utils/utils.dart';
import 'widgets/community_card.dart';
import 'widgets/community_common.dart';
import 'widgets/community_sync_banner.dart';

class CommunitiesTab extends StatelessWidget {
  const CommunitiesTab({
    super.key,
    required this.cubit,
    this.scrollController,
    this.topInset = 0,
    this.bottomInset = 0,
    this.onCreate,
    this.onOpen,
    this.onReview,
  });

  final CreatorCommunitiesCubit cubit;
  final ScrollController? scrollController;
  final double topInset;
  final double bottomInset;
  final VoidCallback? onCreate;
  final ValueChanged<CreatorCommunity>? onOpen;
  final ValueChanged<CreatorCommunity>? onReview;

  static const _side = kDefaultPadding / 1.5;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CreatorCommunitiesCubit, CreatorCommunitiesState>(
      bloc: cubit,
      builder: (context, state) => ReadableColumn(
        child: RefreshIndicator(
          edgeOffset: topInset,
          onRefresh: cubit.load,
          child: ListView(
            controller: scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              _side,
              topInset + kDefaultPadding / 2,
              _side,
              bottomInset,
            ),
            children: _children(context, state),
          ),
        ),
      ),
    );
  }

  List<Widget> _children(BuildContext context, CreatorCommunitiesState state) {
    final toSync = state.toSync;
    final open = onOpen;
    final review = onReview;
    final isEmpty = state.communities.isEmpty && state.unreachable.isEmpty;

    if (isEmpty && !state.isLoading) return [_NoCommunities(onCreate)];

    return [
      if (toSync != null)
        Padding(
          padding: const EdgeInsets.only(bottom: kDefaultPadding / 2),
          child: CommunitySyncBanner(
            community: toSync,
            onLater: cubit.hideBanner,
            onReview: review == null ? null : () => review(toSync),
          ),
        ),
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 6),
            child: Text(
              context.t.cm_yours.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).highlightColor,
                letterSpacing: 0.8,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton.icon(
            style: communityPrimaryButtonStyle(context),
            onPressed: onCreate,
            icon: const Icon(LucideIcons.plus, size: 16),
            label: Text(context.t.cm_new),
          ),
        ],
      ),
      const SizedBox(height: kDefaultPadding / 2.5),
      for (final community in state.communities)
        Padding(
          key: ValueKey(community.groupId),
          padding: const EdgeInsets.only(bottom: kDefaultPadding / 2),
          child: CommunityCard(
            community: community,
            onTap: open == null ? null : () => open(community),
          ),
        ),
      for (final relay in state.unreachable)
        Padding(
          key: ValueKey(relay),
          padding: const EdgeInsets.only(bottom: kDefaultPadding / 2),
          child: _UnreachableRelay(
            relay: relay,
            onRetry: state.isLoading ? null : cubit.load,
          ),
        ),
      if (state.isLoading)
        Padding(
          padding: const EdgeInsets.all(kDefaultPadding),
          child: SpinKitCircle(
            color: Theme.of(context).primaryColorDark,
            size: 24,
          ),
        ),
    ];
  }
}

class _UnreachableRelay extends StatelessWidget {
  const _UnreachableRelay({required this.relay, required this.onRetry});

  final String relay;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsetsDirectional.only(start: kDefaultPadding / 1.5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kDefaultPadding / 1.25),
        border: Border.all(color: theme.dividerColor, width: 0.5),
      ),
      child: Row(
        spacing: kDefaultPadding / 2.5,
        children: [
          Icon(LucideIcons.wifiOff, size: 16, color: theme.highlightColor),
          Expanded(
            flex: 2,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: kDefaultPadding / 2,
              ),
              child: Text(
                context.t.cm_unreachable(relay: relay),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ),
          ),
          Flexible(
            child: TextButton(
              style: TextButton.styleFrom(
                foregroundColor: theme.primaryColor,
                disabledForegroundColor: theme.highlightColor,
                backgroundBuilder: (_, _, child) => child!,
              ),
              onPressed: onRetry,
              child: Text(context.t.checkout_retry),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoCommunities extends StatelessWidget {
  const _NoCommunities(this.onCreate);

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 80, 20, 20),
      child: Column(
        spacing: kDefaultPadding / 2,
        children: [
          Icon(LucideIcons.users, size: 34, color: theme.highlightColor),
          Text(
            context.t.cm_none_title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            context.t.cm_none_desc,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.highlightColor,
            ),
          ),
          TextButton.icon(
            style: communityPrimaryButtonStyle(context).copyWith(
              minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: kDefaultPadding * 1.2),
              ),
            ),
            onPressed: onCreate,
            icon: const Icon(LucideIcons.plus, size: 16),
            label: Text(context.t.cm_new),
          ),
        ],
      ),
    );
  }
}
