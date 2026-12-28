import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import '../../../models/creator_community.dart';
import '../../../utils/utils.dart';
import '../../plans/widgets/plans_primitives.dart';
import 'community_common.dart';

/// "Included with your subscription", under the prices of the Plans tab.
class IncludedSection extends StatelessWidget {
  const IncludedSection({super.key, required this.cubit});

  final CreatorCommunitiesCubit cubit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return BlocBuilder<CreatorCommunitiesCubit, CreatorCommunitiesState>(
      bloc: cubit,
      buildWhen: (previous, current) =>
          previous.included != current.included ||
          previous.arePlansKnown != current.arePlansKnown ||
          previous.isLoading != current.isLoading,
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlansSectionLabel(context.t.cm_included),
          PlansGroupCard(
            children: [
              _row(
                context,
                leading: Icon(
                  LucideIcons.crown,
                  size: 18,
                  color: theme.primaryColor,
                ),
                title: context.t.cm_included_posts,
              ),
              for (final community in state.included)
                _communityRow(context, community),
              if (!state.arePlansKnown && !state.isLoading)
                PlansNotLoadedRow(
                  label: context.t.cm_tab,
                  message: context.t.cm_included_unknown,
                  onRetry: cubit.load,
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              kDefaultPadding,
              kDefaultPadding / 2,
              kDefaultPadding,
              kDefaultPadding / 2,
            ),
            child: Text(
              context.t.cm_included_note,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.highlightColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _communityRow(BuildContext context, CreatorCommunity community) {
    final count = community.membersCount;
    // Without its name from the relay, the address says more than the id.
    final name = community.info == null
        ? community.groupId.host
        : community.name;
    return _row(
      context,
      leading: CommunityAvatar(
        name: name,
        picture: community.picture,
        size: 28,
      ),
      title: name,
      trailing: [
        context.t.cm_community,
        if (count != null) communityMembersLabel(context, count),
      ].join(' · '),
    );
  }

  Widget _row(
    BuildContext context, {
    required Widget leading,
    required String title,
    String? trailing,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 1.5,
        vertical: kDefaultPadding / 2,
      ),
      child: Row(
        spacing: kDefaultPadding / 2,
        children: [
          leading,
          Expanded(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelLarge,
            ),
          ),
          if (trailing != null)
            ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: kDefaultPadding * 8.5,
              ),
              child: Text(
                trailing,
                textAlign: TextAlign.end,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
