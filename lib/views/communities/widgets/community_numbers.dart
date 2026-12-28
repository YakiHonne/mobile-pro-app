import 'package:flutter/material.dart';

import '../../../models/creator_community.dart';
import '../../../models/creator_community_data.dart';
import '../../../utils/utils.dart';

class CommunityNumbers extends StatelessWidget {
  const CommunityNumbers({
    super.key,
    required this.community,
    required this.activeSubscribers,
  });

  final CreatorCommunity community;
  final int? activeSubscribers;

  @override
  Widget build(BuildContext context) {
    final data = community.data;
    return Column(
      spacing: kDefaultPadding / 2.5,
      children: [
        _row(context, [
          (context.t.cm_members_title, community.membersCount),
          (context.t.cm_active_subscribers, activeSubscribers),
        ]),
        _row(context, [
          (context.t.cm_waiting_to_join, data?.waiting.length),
          (
            context.t.cm_invites_ready,
            data == null
                ? null
                : '${data.freeCodes} / ${CreatorCommunityData.fullCodes}',
          ),
        ]),
      ],
    );
  }

  Widget _row(BuildContext context, List<(String, Object?)> numbers) =>
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: kDefaultPadding / 2.5,
          children: [
            for (final (label, value) in numbers)
              Expanded(child: _number(context, label, value)),
          ],
        ),
      );

  Widget _number(BuildContext context, String label, Object? value) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.dividerColor, width: 0.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 3,
          children: [
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.highlightColor,
              ),
            ),
            Text(
              '${value ?? '—'}',
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
