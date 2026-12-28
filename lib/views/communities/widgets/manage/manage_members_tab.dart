import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:nostr_core_enhanced/models/models.dart';

import '../../../../logic/manage_community_cubit/manage_community_cubit.dart';
import '../../../../utils/utils.dart';
import '../../../widgets/adaptive_modal.dart';
import '../../../widgets/data_providers.dart';
import '../../../widgets/modal_sheet_container.dart';
import '../../../widgets/profile_picture.dart';
import '../community_common.dart';
import 'community_basics_fields.dart';
import 'community_person_search.dart';
import 'manage_common.dart';

class ManageMembersTab extends StatefulWidget {
  const ManageMembersTab({super.key, required this.padding});

  final EdgeInsets padding;

  @override
  State<ManageMembersTab> createState() => _ManageMembersTabState();
}

class _ManageMembersTabState extends State<ManageMembersTab> {
  final _search = TextEditingController();

  ManageCommunityCubit get _cubit => context.read<ManageCommunityCubit>();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add(Metadata person) async {
    FocusScope.of(context).unfocus();
    final name = person.getName();
    final isConfirmed = await confirmManageAction(
      context,
      title: context.t.cm_add_title(name: name),
      description: context.t.cm_add_desc,
      button: context.t.subs_add_btn,
    );
    if (!isConfirmed || !mounted) return;
    final result = await _cubit.addMember(person.pubkey);
    if (!mounted) return;
    if (result == ManageResult.done || result == ManageResult.alreadyMember) {
      _search.clear();
    }
    showManageResult(
      context,
      result,
      success: context.t.cm_member_added(name: name),
    );
  }

  Future<void> _openActions(String pubkey) async {
    final cubit = _cubit;
    final state = cubit.state;
    final action = await showAdaptiveModal<_MemberAction>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: kTransparent,
      builder: (_) => ModalSheetContainer(
        child: _MemberActionsSheet([
          if (state.canSetRoles(cubit.me, pubkey)) ...[
            if (!state.isAdmin(pubkey)) _MemberAction.makeAdmin,
            if (state.isAdmin(pubkey) || !state.isModerator(pubkey))
              _MemberAction.makeModerator,
            if (state.isModerator(pubkey)) _MemberAction.removeRole,
          ],
          if (state.canRemove(cubit.me, pubkey)) _MemberAction.remove,
        ]),
      ),
    );
    if (action == null || !mounted) return;

    final name =
        (metadataCubit.getMemoryMetadata(pubkey) ??
                Metadata.empty(pubkey: pubkey))
            .getName();
    final isConfirmed = await switch (action) {
      _MemberAction.makeAdmin => confirmManageAction(
        context,
        title: context.t.cm_make_admin_title(name: name),
        description: context.t.cm_make_admin_desc,
        button: context.t.cm_make_admin,
      ),
      _MemberAction.remove => confirmManageAction(
        context,
        title: context.t.cm_remove_member_title(name: name),
        description: context.t.cm_remove_member_desc,
        button: context.t.subs_remove_confirm,
        isDestructive: true,
      ),
      _ => Future.value(true),
    };
    if (!isConfirmed) return;

    final result = await switch (action) {
      _MemberAction.makeAdmin => cubit.setRole(
        pubkey,
        ManageCommunityCubit.adminRole,
      ),
      _MemberAction.makeModerator => cubit.setRole(
        pubkey,
        ManageCommunityState.moderatorRole,
      ),
      _MemberAction.removeRole => cubit.setRole(pubkey, null),
      _MemberAction.remove => cubit.removeMember(pubkey),
    };
    if (!mounted) return;
    showManageResult(
      context,
      result,
      success: action == _MemberAction.remove
          ? context.t.cm_member_removed(name: name)
          : context.t.cm_role_changed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<ManageCommunityCubit>().state;
    final people = state.admins == null ? const <String>[] : state.people;

    return ReadableColumn(
      child: ListView.separated(
        padding: widget.padding,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: people.length + 1,
        separatorBuilder: (context, index) => index == 0
            ? const SizedBox(height: 6)
            : communityRowDivider(context),
        itemBuilder: (context, index) => index == 0
            ? state.admins == null
                  ? ManagePlaceholder(
                      status: state.status,
                      message: context.t.cm_load_failed,
                      onRetry: _cubit.load,
                    )
                  : _searchField(state, people.toSet())
            : _personRow(state, people[index - 1]),
      ),
    );
  }

  Widget _searchField(ManageCommunityState state, Set<String> people) {
    final theme = Theme.of(context);
    final isAdding = state.task == ManageTask.addMember;
    return Column(
      children: [
        TextField(
          controller: _search,
          enabled: !state.isBusy,
          autocorrect: false,
          style: theme.textTheme.labelLarge,
          decoration: communityFieldDecoration(theme).copyWith(
            hintText: context.t.cm_add_person,
            hintStyle: theme.textTheme.labelLarge?.copyWith(
              color: theme.highlightColor,
            ),
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            prefixIcon: Icon(
              LucideIcons.userPlus,
              size: 18,
              color: theme.highlightColor,
            ),
            suffixIcon: isAdding
                ? SpinKitCircle(color: theme.primaryColorDark, size: 18)
                : null,
          ),
        ),
        ValueListenableBuilder(
          valueListenable: _search,
          builder: (context, value, _) {
            final query = value.text.trim();
            return query.isEmpty || state.isBusy
                ? const SizedBox.shrink()
                : CommunityPersonSearch(
                    query: query,
                    excluded: people,
                    onSelected: (person) => unawaited(_add(person)),
                  );
          },
        ),
      ],
    );
  }

  Widget _personRow(ManageCommunityState state, String pubkey) {
    final theme = Theme.of(context);
    final me = _cubit.me;
    final canChange =
        state.canSetRoles(me, pubkey) || state.canRemove(me, pubkey);
    return MetadataProvider(
      key: ValueKey(pubkey),
      pubkey: pubkey,
      child: (metadata, _) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          spacing: 10,
          children: [
            ProfilePicture2(
              size: 36,
              image: metadata.picture,
              pubkey: pubkey,
              padding: 0,
              strokeWidth: 0,
              strokeColor: kTransparent,
              onClicked: () {},
            ),
            Expanded(
              child: Text(
                metadata.getName(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelLarge,
              ),
            ),
            if (state.isAdmin(pubkey))
              _RoleBadge(context.t.cm_admin, isAccent: true)
            else if (state.isModerator(pubkey))
              _RoleBadge(context.t.cm_moderator),
            if (canChange)
              SizedBox.square(
                dimension: 40,
                child: state.target == pubkey
                    ? SpinKitCircle(color: theme.primaryColorDark, size: 18)
                    : IconButton(
                        padding: EdgeInsets.zero,
                        tooltip: context.t.cm_actions(name: metadata.getName()),
                        onPressed: state.isBusy
                            ? null
                            : () => unawaited(_openActions(pubkey)),
                        icon: Icon(
                          LucideIcons.ellipsis,
                          size: 20,
                          color: theme.highlightColor,
                        ),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RoleBadge extends StatelessWidget {
  const _RoleBadge(this.label, {this.isAccent = false});

  final String label;
  final bool isAccent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isAccent ? theme.primaryColor : theme.dividerColor,
          width: 0.5,
        ),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: isAccent ? theme.primaryColor : theme.highlightColor,
        ),
      ),
    );
  }
}

enum _MemberAction { makeAdmin, makeModerator, removeRole, remove }

class _MemberActionsSheet extends StatelessWidget {
  const _MemberActionsSheet(this.actions);

  final List<_MemberAction> actions;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 10),
            for (final action in actions) _row(context, action),
          ],
        ),
      ),
    ),
  );

  Widget _row(BuildContext context, _MemberAction action) {
    final theme = Theme.of(context);
    final color = action == _MemberAction.remove
        ? kRed
        : theme.primaryColorDark;
    final (icon, label) = switch (action) {
      _MemberAction.makeAdmin => (
        LucideIcons.shieldCheck,
        context.t.cm_make_admin,
      ),
      _MemberAction.makeModerator => (
        LucideIcons.shield,
        context.t.cm_make_moderator,
      ),
      _MemberAction.removeRole => (
        LucideIcons.shieldOff,
        context.t.cm_remove_role,
      ),
      _MemberAction.remove => (
        LucideIcons.userMinus,
        context.t.cm_remove_member,
      ),
    };
    return InkWell(
      onTap: () => Navigator.of(context).pop(action),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
        child: Row(
          spacing: 16,
          children: [
            Icon(icon, size: 20, color: color),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
