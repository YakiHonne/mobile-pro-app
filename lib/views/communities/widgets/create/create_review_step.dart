import 'package:flutter/material.dart';
import 'package:nostr_core_enhanced/models/models.dart';

import '../../../../logic/create_community_cubit/create_community_cubit.dart';
import '../../../../utils/utils.dart';
import '../community_common.dart';

class CreateReviewStep extends StatelessWidget {
  const CreateReviewStep({super.key, required this.state});

  final CreateCommunityState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final basics = state.basics;
    final about = basics.about.trim();
    final relay = state.selectedRelay;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CommunityRows(
          isFilled: true,
          children: [
            Padding(
              padding: kCommunityRowPadding,
              child: Row(
                spacing: 10,
                children: [
                  CommunityAvatar(
                    name: basics.name,
                    picture: basics.picture,
                    size: 52,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          basics.name.trim(),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (about.isNotEmpty)
                          Text(
                            about,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontSize: 13,
                              color: theme.highlightColor,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            _Row(
              context.t.cm_access,
              state.isForSubscribers
                  ? context.t.cm_subscribers
                  : state.isInviteOnly
                  ? context.t.cm_invite_only
                  : context.t.cm_public,
            ),
            _Row(
              context.t.cm_relay,
              relay == null ? '' : GroupId('', relay).host,
            ),
            _Row(context.t.cm_members_can_post, context.t.cm_can_post_list),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          _approvals(context),
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.highlightColor,
          ),
        ),
      ],
    );
  }

  String _approvals(BuildContext context) {
    final left = state.approvalsLeft;
    if (left == 0) return context.t.cm_keep_open;
    if (state.signed.isEmpty) return context.t.cm_approve(number: '$left');
    return left == 1
        ? context.t.cm_approve_one_more
        : context.t.cm_approve_more(number: '$left');
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelLarge;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Padding(
        padding: kCommunityRowPadding,
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              flex: 2,
              child: Text(
                label,
                style: style?.copyWith(color: Theme.of(context).highlightColor),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(value, textAlign: TextAlign.end, style: style),
            ),
          ],
        ),
      ),
    );
  }
}
