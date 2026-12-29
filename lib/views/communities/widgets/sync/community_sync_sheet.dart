import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../logic/community_sync_cubit/community_sync_cubit.dart';
import '../../../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import '../../../../models/creator_community.dart';
import '../../../../models/creator_community_data.dart';
import '../../../../utils/bot_toast_util.dart';
import '../../../../utils/utils.dart';
import '../../../widgets/adaptive_modal.dart';
import '../../../widgets/modal_sheet_container.dart';
import '../community_common.dart';

/// Shows what has to be signed for one community, and sends it.
Future<void> showCommunitySyncSheet(
  BuildContext context,
  CreatorCommunitiesCubit communities,
  CreatorCommunity community,
  CommunityTask task,
) {
  if (task == CommunityTask.sync) communities.setSyncShown();
  return showAdaptiveModal<void>(
    context: context,
    // Over the whole desktop workspace, not only the pane it was opened from.
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: kTransparent,
    builder: (_) => BlocProvider(
      create: (_) => communities.sync(community, task)..start(),
      child: ModalSheetContainer(
        child: CommunitySyncSheet(community: community, task: task),
      ),
    ),
  );
}

class CommunitySyncSheet extends StatelessWidget {
  const CommunitySyncSheet({
    super.key,
    required this.community,
    required this.task,
  });

  final CreatorCommunity community;
  final CommunityTask task;

  bool get _isSync => task == CommunityTask.sync;

  @override
  Widget build(BuildContext context) =>
      BlocConsumer<CommunitySyncCubit, CommunitySyncState>(
        listenWhen: (before, state) =>
            before.status != state.status &&
            state.status == CommunitySyncStatus.done,
        listener: (context, _) {
          if (_isSync) return;
          BotToastUtils.showSuccess(context.t.cm_saved);
          if (ModalRoute.of(context)?.isCurrent ?? false) {
            Navigator.of(context).pop();
          }
        },
        builder: (context, state) => PopScope(
          canPop: !state.isRunning,
          child: GestureDetector(
            // Dragging closes a sheet without asking PopScope.
            behavior: HitTestBehavior.opaque,
            onVerticalDragStart: state.isRunning ? (_) {} : null,
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    const _Handle(),
                    if (_isSync && state.status == CommunitySyncStatus.done)
                      ..._done(context, state)
                    else ...[
                      ..._heading(context),
                      ..._content(context, state),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  List<Widget> _heading(BuildContext context) {
    final theme = Theme.of(context);
    final title = theme.textTheme.titleMedium?.copyWith(
      fontSize: 17,
      fontWeight: FontWeight.w700,
    );
    final name = community.name;
    if (_isSync) {
      return [
        Row(
          spacing: 10,
          children: [
            CommunityAvatar(name: name, picture: community.picture),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.t.cm_sync_title(name: name),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: title,
                  ),
                  Text(
                    community.groupId.host,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _dim(context),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
              onPressed: () => Navigator.of(context).maybePop(),
              icon: Icon(LucideIcons.x, size: 20, color: theme.highlightColor),
            ),
          ],
        ),
      ];
    }
    final isAdding = task == CommunityTask.addToSubscription;
    return [
      Text(
        isAdding
            ? context.t.cm_sub_on_title(name: name)
            : context.t.cm_sub_off_title(name: name),
        style: title,
      ),
      Text(
        isAdding ? context.t.cm_sub_on_desc : context.t.cm_sub_off_desc,
        style: theme.textTheme.labelLarge,
      ),
    ];
  }

  List<Widget> _content(BuildContext context, CommunitySyncState state) {
    if (state.status == CommunitySyncStatus.loading) {
      return [
        Padding(
          padding: const EdgeInsets.all(kDefaultPadding),
          child: SpinKitCircle(
            color: Theme.of(context).primaryColorDark,
            size: 24,
          ),
        ),
      ];
    }
    final cubit = context.read<CommunitySyncCubit>();
    final failure = state.failure;
    final approvals = _approvals(context, state);
    final isTakingOut = task == CommunityTask.takeOut;
    return [
      if (isTakingOut && state.steps.isNotEmpty)
        for (final isPublic in [false, true])
          _choice(context, state, isPublic: isPublic),
      if (approvals != null) Text(approvals, style: _dim(context)),
      if (!isTakingOut && state.steps.isNotEmpty)
        CommunityRows(
          isFilled: true,
          children: [
            for (final kind in state.kinds)
              _StepRow(state: state, kind: kind, isSync: _isSync),
          ],
        ),
      if (failure != null)
        Semantics(
          liveRegion: true,
          child: Text(
            _failureText(context, failure, state.relayMessage),
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: kRed),
          ),
        ),
      _Button(
        label: switch (state.status) {
          CommunitySyncStatus.running => context.t.cm_signing,
          CommunitySyncStatus.failed => context.t.checkout_retry,
          _ => switch (task) {
            CommunityTask.sync => context.t.cm_sync_button,
            CommunityTask.addToSubscription => context.t.cm_sub_on_button,
            CommunityTask.takeOut => context.t.cm_sub_off_button,
          },
        },
        onPressed: state.isRunning ? null : () => unawaited(cubit.run()),
      ),
    ];
  }

  Widget _choice(
    BuildContext context,
    CommunitySyncState state, {
    required bool isPublic,
  }) {
    final theme = Theme.of(context);
    return CommunityOption(
      isSelected: state.becomesPublic == isPublic,
      onTap: state.status == CommunitySyncStatus.ready
          ? () => context.read<CommunitySyncCubit>().setBecomesPublic(
              isPublic: isPublic,
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            isPublic ? context.t.cm_become_public : context.t.cm_keep_private,
            style: theme.textTheme.labelLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            isPublic
                ? context.t.cm_make_public_desc
                : context.t.cm_keep_private_desc,
            style: _dim(context),
          ),
        ],
      ),
    );
  }

  List<Widget> _done(BuildContext context, CommunitySyncState state) {
    final theme = Theme.of(context);
    final added = state.peopleIn(CommunityStepKind.addPeople);
    final removed = state.peopleIn(CommunityStepKind.removePeople);
    final hasSynced = state.steps.isNotEmpty;
    return [
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Column(
          spacing: 10,
          children: [
            Icon(LucideIcons.circleCheck, size: 44, color: theme.primaryColor),
            Text(
              hasSynced ? context.t.cm_synced : context.t.cm_up_to_date,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (hasSynced)
              Text(
                [
                  context.t.cm_synced_added(number: '$added'),
                  context.t.cm_synced_removed(number: '$removed'),
                  context.t.cm_synced_codes(number: '${state.codesReady}'),
                ].join(' · '),
                textAlign: TextAlign.center,
                style: _dim(context),
              ),
          ],
        ),
      ),
      _Button(
        label: context.t.cm_done,
        onPressed: () => Navigator.of(context).maybePop(),
      ),
    ];
  }

  static TextStyle? _dim(BuildContext context) => Theme.of(
    context,
  ).textTheme.labelLarge?.copyWith(color: Theme.of(context).highlightColor);

  /// Null when nothing has to be signed.
  static String? _approvals(BuildContext context, CommunitySyncState state) {
    final left = state.approvals;
    if (left == 0) return null;
    // While it is signing the number belongs to the start of this run.
    if (!state.hasSigned || (state.isRunning && left == state.steps.length)) {
      return left == 1
          ? context.t.cm_approvals_one
          : context.t.cm_approvals(number: '$left');
    }
    return left == 1
        ? context.t.cm_approvals_one_more
        : context.t.cm_approvals_more(number: '$left');
  }

  static String _failureText(
    BuildContext context,
    CommunitySyncFailure failure,
    String relayMessage,
  ) => switch (failure) {
    CommunitySyncFailure.notSigned => context.t.cm_not_signed,
    CommunitySyncFailure.tooSlow => context.t.cm_too_slow,
    CommunitySyncFailure.noAnswer => context.t.cm_no_answer,
    CommunitySyncFailure.refused =>
      relayMessage.isEmpty
          ? context.t.cm_refused
          : context.t.cm_relay_refused(message: relayMessage),
    CommunitySyncFailure.signInNeeded => context.t.cm_sign_in_needed,
    CommunitySyncFailure.notAllowed => context.t.cm_not_allowed,
    CommunitySyncFailure.numbersUnknown => context.t.cm_numbers_failed,
    CommunitySyncFailure.plansUnknown => context.t.cm_own_plans_unknown,
    CommunitySyncFailure.plansNotUpdated => context.t.cm_plans_not_sent,
    CommunitySyncFailure.notPrivate => context.t.cm_not_private,
    CommunitySyncFailure.isPublic => context.t.cm_now_public,
    CommunitySyncFailure.notSaved => context.t.cm_not_saved,
    CommunitySyncFailure.otherCreator => context.t.cm_other_creator,
  };
}

class _Handle extends StatelessWidget {
  const _Handle();

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 42,
      height: 4,
      decoration: BoxDecoration(
        color: Theme.of(context).dividerColor,
        borderRadius: BorderRadius.circular(4),
      ),
    ),
  );
}

class _Button extends StatelessWidget {
  const _Button({required this.label, required this.onPressed});

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    style: communityPrimaryButtonStyle(
      context,
    ).copyWith(minimumSize: const WidgetStatePropertyAll(Size.fromHeight(48))),
    onPressed: onPressed,
    child: Text(label, textAlign: TextAlign.center),
  );
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.state,
    required this.kind,
    required this.isSync,
  });

  final CommunitySyncState state;
  final CommunityStepKind kind;
  final bool isSync;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (icon, label) = _describe(context);
    final isCurrent = state.currentKind == kind;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 46),
      child: Padding(
        padding: kCommunityRowPadding,
        child: Row(
          spacing: 10,
          children: [
            Icon(icon, size: 18, color: theme.highlightColor),
            Expanded(child: Text(label, style: theme.textTheme.labelLarge)),
            if (state.isDone(kind))
              const Icon(LucideIcons.circleCheck, size: 20, color: kGreen)
            else if (isCurrent && state.isRunning)
              SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: theme.primaryColorDark,
                  backgroundColor: theme.dividerColor,
                ),
              )
            else if (isCurrent && state.status == CommunitySyncStatus.failed)
              const Icon(LucideIcons.circleX, size: 20, color: kRed),
          ],
        ),
      ),
    );
  }

  (IconData, String) _describe(BuildContext context) {
    final people = state.peopleIn(kind);
    final codes = state.newCodes;
    return switch (kind) {
      CommunityStepKind.addPeople => (
        LucideIcons.userPlus,
        people == 1
            ? context.t.cm_sync_add_one
            : context.t.cm_sync_add(number: '$people'),
      ),
      CommunityStepKind.removePeople => (
        LucideIcons.userMinus,
        people == 1
            ? context.t.cm_sync_remove_one
            : context.t.cm_sync_remove(number: '$people'),
      ),
      CommunityStepKind.codes when isSync => (
        LucideIcons.ticket,
        codes == 1
            ? context.t.cm_sync_codes_one(
                total: '${CreatorCommunityData.fullCodes}',
              )
            : context.t.cm_sync_codes(
                number: '$codes',
                total: '${CreatorCommunityData.fullCodes}',
              ),
      ),
      CommunityStepKind.codes => (
        LucideIcons.ticket,
        codes == 1
            ? context.t.cm_sub_on_codes_one
            : context.t.cm_sub_on_codes(number: '$codes'),
      ),
      CommunityStepKind.makePrivate => (
        LucideIcons.lock,
        context.t.cm_sub_on_private,
      ),
      CommunityStepKind.addToPlans => (
        LucideIcons.crown,
        context.t.cm_sub_on_plans,
      ),
      // Taking it out has its choices instead of these.
      CommunityStepKind.removeFromPlans => (
        LucideIcons.crown,
        context.t.cm_sub_off_button,
      ),
      CommunityStepKind.makePublic => (
        LucideIcons.globe,
        context.t.cm_become_public,
      ),
    };
  }
}
