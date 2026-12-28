import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../logic/manage_community_cubit/manage_community_cubit.dart';
import '../../../../models/creator_community.dart';
import '../../../../models/creator_community_data.dart';
import '../../../../utils/bot_toast_util.dart';
import '../../../../utils/utils.dart';
import '../community_common.dart';
import 'manage_common.dart';

class ManageInvitesTab extends StatefulWidget {
  const ManageInvitesTab({
    super.key,
    required this.community,
    required this.arePlansKnown,
    required this.padding,
  });

  final CreatorCommunity community;
  final bool arePlansKnown;
  final EdgeInsets padding;

  @override
  State<ManageInvitesTab> createState() => _ManageInvitesTabState();
}

class _ManageInvitesTabState extends State<ManageInvitesTab> {
  ManageCommunityCubit get _cubit => context.read<ManageCommunityCubit>();

  @override
  void initState() {
    super.initState();
    if (_cubit.state.needsInvite) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }
  }

  void _load() {
    if (mounted) unawaited(_cubit.loadInvites());
  }

  Future<void> _create() async {
    final (:result, :link) = await _cubit.createInvite();
    if (!mounted) return;
    link == null
        ? showManageResult(context, result, success: '')
        : await _copy(link);
  }

  Future<void> _copyInvite(CommunityInvite invite) async {
    final link = await _cubit.linkOf(invite);
    if (!mounted) return;
    link == null
        ? BotToastUtils.showError(context.t.cm_action_failed)
        : await _copy(link);
  }

  Future<void> _copy(String link) async {
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) BotToastUtils.showSuccess(context.t.cm_invite_copied);
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<ManageCommunityCubit, ManageCommunityState>(
        listenWhen: (before, now) => !before.needsInvite && now.needsInvite,
        listener: (_, _) => _load(),
        child: ReadableColumn(child: _content(context)),
      );

  Widget _content(BuildContext context) {
    final cubit = _cubit;
    final state = context.watch<ManageCommunityCubit>().state;
    if (state.info != null && !state.needsInvite) {
      return const _AnyoneCanJoin();
    }

    // Our API gives these codes to people who paid. Nobody else may use them.
    final hasSubscriberCodes =
        cubit.isForSubscribers() || widget.community.data != null;
    final hidesCodes =
        hasSubscriberCodes || cubit.isAccessLocked || !widget.arePlansKnown;
    final invites = hidesCodes
        ? state.invites.where((invite) => invite.isShared).toList()
        : state.invites;

    return ListView(
      padding: widget.padding,
      children: [
        if (state.info == null)
          ManagePlaceholder(
            status: state.status,
            message: context.t.cm_load_failed,
            onRetry: cubit.load,
          )
        else ...[
          if (hasSubscriberCodes) ...[
            ManageCard(
              child: ManageLabel(
                icon: LucideIcons.crown,
                title: context.t.cm_codes_ready(
                  number: '${widget.community.data?.freeCodes ?? '—'}',
                  total: '${CreatorCommunityData.fullCodes}',
                ),
                description: context.t.cm_codes_ready_desc,
              ),
            ),
            ManageHeading(context.t.cm_invite_free),
          ],
          Text(
            context.t.cm_invites_desc,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).highlightColor,
            ),
          ),
          const SizedBox(height: 14),
          ManageButton(
            label: context.t.cm_new_link,
            isLoading: state.task == ManageTask.invite,
            onPressed: state.isBusy ? null : () => unawaited(_create()),
          ),
          const SizedBox(height: 22),
          if (state.invitesStatus != ManageStatus.ready)
            ManagePlaceholder(
              status: state.invitesStatus,
              message: context.t.cm_invites_failed,
              onRetry: _load,
            )
          else if (invites.isEmpty)
            Text(
              context.t.cm_no_invites,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).highlightColor,
              ),
            )
          else
            CommunityRows(
              isFilled: true,
              children: [
                for (final invite in invites)
                  _InviteRow(
                    invite: invite,
                    onCopy: () => unawaited(_copyInvite(invite)),
                  ),
              ],
            ),
        ],
      ],
    );
  }
}

class _InviteRow extends StatelessWidget {
  const _InviteRow({required this.invite, required this.onCopy});

  final CommunityInvite invite;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
      child: Row(
        spacing: 10,
        children: [
          Icon(LucideIcons.ticket, size: 18, color: theme.highlightColor),
          Expanded(
            child: CommunityRowText(
              title: invite.code,
              subtitle: context.t.cm_created_on(
                date: MaterialLocalizations.of(
                  context,
                ).formatShortDate(invite.date),
              ),
            ),
          ),
          IconButton(
            tooltip: context.t.copy,
            onPressed: onCopy,
            icon: Icon(
              LucideIcons.copy,
              size: 18,
              color: theme.primaryColorDark,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnyoneCanJoin extends StatelessWidget {
  const _AnyoneCanJoin();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(kDefaultPadding * 1.5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: kDefaultPadding / 2,
          children: [
            Container(
              padding: const EdgeInsets.all(kDefaultPadding / 1.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: theme.primaryColor),
              ),
              child: Icon(LucideIcons.globe, color: theme.primaryColor),
            ),
            Text(
              context.t.cm_invites_public,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              context.t.cm_invites_public_desc,
              textAlign: TextAlign.center,
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.highlightColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
