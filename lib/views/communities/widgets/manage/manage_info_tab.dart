import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../logic/manage_community_cubit/manage_community_cubit.dart';
import '../../../../utils/utils.dart';
import 'community_basics_fields.dart';
import 'manage_common.dart';

class ManageInfoTab extends StatelessWidget {
  const ManageInfoTab({
    super.key,
    required this.onDelete,
    required this.padding,
  });

  final VoidCallback onDelete;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ManageCommunityCubit>();
    final state = context.watch<ManageCommunityCubit>().state;
    final info = state.info;
    final edits = state.infoEdits;

    return ReadableColumn(
      child: ListView(
        padding: padding,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: [
          if (info == null)
            ManagePlaceholder(
              status: state.status,
              message: context.t.cm_load_failed,
              onRetry: cubit.load,
            )
          else ...[
            CommunityBasicsFields(
              name: edits.name ?? info.name,
              about: edits.about ?? info.about,
              picture: edits.picture ?? info.picture,
              banner: edits.banner ?? info.banner,
              onName: cubit.setName,
              onAbout: cubit.setAbout,
              onPicture: cubit.setPicture,
              onBanner: cubit.setBanner,
            ),
            const SizedBox(height: 14),
            ManageButton(
              label: context.t.plans_save,
              isLoading: state.task == ManageTask.info,
              onPressed: state.canSaveInfo
                  ? () => unawaited(_save(context))
                  : null,
            ),
            // Only admins get here, but a role can have changed since.
            if (state.admins == null || state.isAdmin(cubit.me))
              Padding(
                padding: const EdgeInsets.only(top: kDefaultPadding / 2),
                child: Center(
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      backgroundColor: kTransparent,
                      disabledBackgroundColor: kTransparent,
                      foregroundColor: kRed,
                      backgroundBuilder: (_, _, child) => child!,
                    ),
                    onPressed: state.isBusy ? null : onDelete,
                    icon: const Icon(LucideIcons.trash2, size: 16),
                    label: Text(context.t.cm_delete),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static Future<void> _save(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final result = await context.read<ManageCommunityCubit>().saveInfo();
    if (context.mounted) {
      showManageResult(context, result, success: context.t.cm_saved);
    }
  }
}
