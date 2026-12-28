import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../logic/create_community_cubit/create_community_cubit.dart';
import '../../../../repositories/creator_plans_repository.dart';
import '../../../../utils/utils.dart';
import '../community_common.dart';
import '../manage/manage_common.dart';

class CreateAccessStep extends StatelessWidget {
  const CreateAccessStep({
    super.key,
    required this.state,
    required this.onInviteOnly,
    required this.onSubscribers,
    required this.onRetryPlans,
    required this.onOpenPlans,
  });

  final CreateCommunityState state;
  final ValueChanged<bool> onInviteOnly;
  final VoidCallback onSubscribers;
  final VoidCallback onRetryPlans;
  final VoidCallback onOpenPlans;

  @override
  Widget build(BuildContext context) {
    // What the relay was told already cannot be chosen again here.
    final isFixed = state.hasStarted;
    return Column(
      spacing: 12,
      children: [
        for (final isInviteOnly in [false, true])
          CommunityOption(
            isSelected:
                !state.isForSubscribers && state.isInviteOnly == isInviteOnly,
            onTap: isFixed ? null : () => onInviteOnly(isInviteOnly),
            child: ManageLabel(
              icon: isInviteOnly ? LucideIcons.lock : LucideIcons.globe,
              title: isInviteOnly
                  ? context.t.cm_invite_only
                  : context.t.cm_public,
              description: isInviteOnly
                  ? context.t.cm_invite_only_desc
                  : context.t.cm_public_desc,
            ),
          ),
        _subscribers(context, isFixed: isFixed),
      ],
    );
  }

  Widget _subscribers(BuildContext context, {required bool isFixed}) {
    final theme = Theme.of(context);
    final style = theme.textTheme.labelLarge;
    final status = state.plansStatus;
    return CommunityOption(
      isSelected: state.isForSubscribers,
      isLocked:
          !state.isForSubscribers &&
          (status == OwnPlansStatus.none || status == OwnPlansStatus.notLoaded),
      onTap: isFixed
          ? null
          : switch (status) {
              OwnPlansStatus.loaded => onSubscribers,
              OwnPlansStatus.none => onOpenPlans,
              OwnPlansStatus.notLoaded => onRetryPlans,
              null => null,
            },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          ManageLabel(
            icon: LucideIcons.crown,
            title: context.t.cm_subscribers,
            description: context.t.cm_subscribers_desc,
          ),
          switch (status) {
            null => SpinKitCircle(color: theme.primaryColorDark, size: 16),
            OwnPlansStatus.loaded => const SizedBox.shrink(),
            OwnPlansStatus.notLoaded => Text(
              context.t.cm_own_plans_failed,
              style: style,
            ),
            OwnPlansStatus.none => Text.rich(
              TextSpan(
                text: '${context.t.cm_needs_plans} ',
                children: [
                  TextSpan(
                    text: context.t.cm_set_up_plans,
                    style: TextStyle(
                      color: theme.primaryColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              style: style,
            ),
          },
        ],
      ),
    );
  }
}
