import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/models/models.dart';

import '../../../../logic/manage_community_cubit/manage_community_cubit.dart';
import '../../../../utils/utils.dart';
import '../community_common.dart';
import 'manage_common.dart';

class ManageAccessTab extends StatelessWidget {
  const ManageAccessTab({super.key, required this.padding});

  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ManageCommunityCubit>();
    final state = context.watch<ManageCommunityCubit>().state;
    final info = state.info;

    return ReadableColumn(
      child: ListView(
        padding: padding,
        children: [
          if (info == null)
            ManagePlaceholder(
              status: state.status,
              message: context.t.cm_load_failed,
              onRetry: cubit.load,
            )
          else ...[
            if (cubit.isAccessLocked)
              _LockedAccess(
                type: info.type,
                isForSubscribers: cubit.isForSubscribers(),
              )
            else
              for (final isInviteOnly in [false, true])
                Padding(
                  padding: EdgeInsets.only(top: isInviteOnly ? 12 : 0),
                  child: CommunityOption(
                    isSelected:
                        isInviteOnly ==
                        (state.accessEdits.isInviteOnly ??
                            info.type != CommunityType.public),
                    onTap: () =>
                        cubit.setInviteOnly(isInviteOnly: isInviteOnly),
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
                ),
            ManageHeading(context.t.cm_members_can_post),
            CommunityRows(
              isFilled: true,
              children: [
                for (final post in CommunityPostType.values)
                  _PostRow(
                    post: post,
                    isAllowed: state.isAllowed(post),
                    onChanged: (value) => cubit.setPost(post, isAllowed: value),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            ManageButton(
              label: context.t.plans_save,
              isLoading: state.task == ManageTask.access,
              onPressed: state.canSaveAccess
                  ? () => unawaited(_save(context))
                  : null,
            ),
          ],
        ],
      ),
    );
  }

  static Future<void> _save(BuildContext context) async {
    final cubit = context.read<ManageCommunityCubit>();
    var result = await cubit.saveAccess();
    if (!context.mounted) return;
    if (result == ManageResult.confirmPublic) {
      final isConfirmed = await confirmManageAction(
        context,
        title: context.t.cm_make_public_title,
        description: context.t.cm_make_public_desc,
        button: context.t.cm_make_public,
      );
      if (!isConfirmed) return;
      result = await cubit.saveAccess(isPublicConfirmed: true);
    }
    if (context.mounted) {
      showManageResult(context, result, success: context.t.cm_saved);
    }
  }
}

class _LockedAccess extends StatelessWidget {
  const _LockedAccess({required this.type, required this.isForSubscribers});

  final CommunityType type;
  final bool isForSubscribers;

  @override
  Widget build(BuildContext context) => ManageCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The flags can differ from the subscription when changed elsewhere.
        switch (type) {
          CommunityType.subscribers => ManageLabel(
            icon: LucideIcons.lock,
            title: context.t.cm_members_only,
            description: isForSubscribers
                ? context.t.cm_members_only_desc
                : context.t.cm_members_only_read,
          ),
          CommunityType.inviteOnly => ManageLabel(
            icon: LucideIcons.lock,
            title: context.t.cm_invite_only,
            description: context.t.cm_access_locked,
          ),
          CommunityType.public => ManageLabel(
            icon: LucideIcons.globe,
            title: context.t.cm_public,
            description: context.t.cm_access_locked,
          ),
        },
        // The setting is on the page this one was opened from.
        if (isForSubscribers)
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).primaryColor,
              backgroundColor: kTransparent,
              padding: EdgeInsets.zero,
              // A rounded one would cut off the text at both ends.
              shape: const RoundedRectangleBorder(),
              minimumSize: const Size(0, 40),
              alignment: AlignmentDirectional.bottomStart,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              backgroundBuilder: (_, _, child) => child!,
            ),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.t.cm_open_settings),
          ),
      ],
    ),
  );
}

class _PostRow extends StatelessWidget {
  const _PostRow({
    required this.post,
    required this.isAllowed,
    required this.onChanged,
  });

  final CommunityPostType post;
  final bool isAllowed;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, label) = switch (post) {
      CommunityPostType.polls => (LucideIcons.chartBarBig, context.t.cm_polls),
      CommunityPostType.events => (LucideIcons.calendar, context.t.cm_events),
      CommunityPostType.zapGoals => (LucideIcons.zap, context.t.cm_zap_goals),
      CommunityPostType.reactions => (
        LucideIcons.smile,
        context.t.cm_reactions,
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        spacing: 10,
        children: [
          Icon(icon, size: 18, color: theme.highlightColor),
          Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
          CommunitySwitch(label: label, value: isAllowed, onChanged: onChanged),
        ],
      ),
    );
  }
}
