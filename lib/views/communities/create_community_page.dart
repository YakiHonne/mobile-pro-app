import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../logic/create_community_cubit/create_community_cubit.dart';
import '../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';
import '../pricing/pricing_screen.dart';
import '../widgets/glass/yaki_glass_nav_app_bar.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import 'community_page.dart';
import 'widgets/create/create_access_step.dart';
import 'widgets/create/create_relay_step.dart';
import 'widgets/create/create_review_step.dart';
import 'widgets/create/relay_sign_in_sheet.dart';
import 'widgets/manage/community_basics_fields.dart';
import 'widgets/manage/manage_common.dart';

class CreateCommunityPage extends StatelessWidget {
  const CreateCommunityPage({
    super.key,
    required this.communities,
    required this.onOpenPlans,
    this.pickImage = pickCommunityImage,
    this.pricingRoute = PricingScreen.route,
  });

  final CreatorCommunitiesCubit communities;

  /// Called after this page was closed.
  final VoidCallback onOpenPlans;
  final PickCommunityImage pickImage;
  final Route<void> Function() pricingRoute;

  static Route<void> route(
    CreatorCommunitiesCubit communities, {
    required VoidCallback onOpenPlans,
  }) => MaterialPageRoute(
    builder: (_) => BlocProvider(
      create: (_) => communities.create()..load(),
      child: CreateCommunityPage(
        communities: communities,
        onOpenPlans: onOpenPlans,
      ),
    ),
  );

  static const _side = kDefaultPadding / 1.5;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CreateCommunityCubit>();
    final state = context.watch<CreateCommunityCubit>().state;
    final isFirst = state.step == CreateCommunityStep.basics;
    final isLast = state.step == CreateCommunityStep.review;

    return PopScope(
      canPop: isFirst && !state.isCreating,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) cubit.back();
      },
      child: YakiGlassScaffold(
        appBar: YakiGlassNavAppBar(
          title: context.t.cm_create_title,
          subtitle: _stepLabel(context, state.step),
          showsTitle: true,
          leadingIcon: isFirst ? LucideIcons.x : LucideIcons.chevronLeft,
          onBack: () => Navigator.of(context).maybePop(),
        ),
        body: Material(
          type: MaterialType.transparency,
          child: SafeArea(
            top: false,
            child: ReadableColumn(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  _side,
                  yakiGlassScaffoldTopInset(context),
                  _side,
                  kDefaultPadding / 1.5,
                ),
                child: Column(
                  children: [
                    _Progress(state.step),
                    Expanded(
                      child: SingleChildScrollView(
                        key: ValueKey(state.step),
                        padding: const EdgeInsets.symmetric(
                          vertical: kDefaultPadding / 1.5,
                        ),
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        child: _step(context, state),
                      ),
                    ),
                    ManageButton(
                      label: isLast
                          ? context.t.cm_create
                          : context.t.article_editor_next,
                      isLoading: state.isCreating,
                      onPressed: state.canGoOn
                          ? () {
                              FocusScope.of(context).unfocus();
                              isLast
                                  ? unawaited(_create(context))
                                  : cubit.next();
                            }
                          : null,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _step(BuildContext context, CreateCommunityState state) {
    final cubit = context.read<CreateCommunityCubit>();
    return switch (state.step) {
      CreateCommunityStep.basics => CommunityBasicsFields(
        name: state.basics.name,
        about: state.basics.about,
        picture: state.basics.picture,
        banner: state.basics.banner,
        onName: cubit.setName,
        onAbout: cubit.setAbout,
        onPicture: cubit.setPicture,
        onBanner: cubit.setBanner,
        pickImage: (onUploadStarted) async {
          try {
            return await pickImage(() {
              cubit.setUploading(isUploading: true);
              onUploadStarted();
            });
          } finally {
            cubit.setUploading(isUploading: false);
          }
        },
      ),
      CreateCommunityStep.access => CreateAccessStep(
        state: state,
        onInviteOnly: (isInviteOnly) =>
            cubit.setInviteOnly(isInviteOnly: isInviteOnly),
        onSubscribers: cubit.setForSubscribers,
        onRetryPlans: cubit.loadPlans,
        onOpenPlans: () {
          if (!_isInFront(context)) return;
          Navigator.of(context).pop();
          onOpenPlans();
        },
      ),
      CreateCommunityStep.relay => CreateRelayStep(
        state: state,
        onSelect: cubit.selectRelay,
        onSeePlans: (relay) async {
          await Navigator.of(context).push(pricingRoute());
          await cubit.checkRelay(relay);
        },
      ),
      CreateCommunityStep.review => CreateReviewStep(state: state),
    };
  }

  static String _stepLabel(BuildContext context, CreateCommunityStep step) {
    final index = '${step.index + 1}';
    final total = '${CreateCommunityStep.values.length}';
    return switch (step) {
      CreateCommunityStep.basics => context.t.cm_step_basics(
        index: index,
        total: total,
      ),
      CreateCommunityStep.access => context.t.cm_step_access(
        index: index,
        total: total,
      ),
      CreateCommunityStep.relay => context.t.cm_step_relay(
        index: index,
        total: total,
      ),
      CreateCommunityStep.review => context.t.cm_step_review(
        index: index,
        total: total,
      ),
    };
  }

  /// Still mounted while it closes, when closing again takes the next page.
  static bool _isInFront(BuildContext context) =>
      ModalRoute.of(context)?.isCurrent ?? false;

  Future<void> _create(BuildContext context) async {
    final cubit = context.read<CreateCommunityCubit>();
    final result = await cubit.create();
    if (!context.mounted) return;
    final hasStarted = cubit.state.hasStarted;

    switch (result) {
      case CreateCommunityResult.created:
        BotToastUtils.showSuccess(context.t.cm_created);
        final community = cubit.state.community;
        if (community != null && _isInFront(context)) {
          unawaited(
            Navigator.of(
              context,
            ).pushReplacement(CommunityPage.route(community, communities)),
          );
        }
      case CreateCommunityResult.refused:
        BotToastUtils.showError(
          hasStarted ? context.t.cm_refused : context.t.cm_create_refused,
        );
      case CreateCommunityResult.notJoined:
        BotToastUtils.showError(context.t.cm_create_not_joined);
      case CreateCommunityResult.notSigned:
        hasStarted
            ? BotToastUtils.showWarning(context.t.cm_create_stopped)
            : BotToastUtils.showError(context.t.cm_action_failed);
      case CreateCommunityResult.plansNotUpdated:
        BotToastUtils.showWarning(context.t.cm_not_in_plans);
      case CreateCommunityResult.stopped:
        hasStarted
            ? BotToastUtils.showWarning(context.t.cm_create_stopped)
            : BotToastUtils.showError(context.t.cm_no_answer);
      case CreateCommunityResult.signInNeeded:
        await _signIn(context);
    }
  }

  Future<void> _signIn(BuildContext context) async {
    final cubit = context.read<CreateCommunityCubit>();
    final relay = cubit.state.relays
        .where((r) => r.relay == cubit.state.selectedRelay)
        .firstOrNull;
    if (relay == null || !_isInFront(context)) return;
    final isAccepted = await showRelaySignInSheet(context, relay.host);
    if (!isAccepted || !context.mounted) return;
    final isSignedIn = await cubit.signIn();
    if (!context.mounted) return;
    isSignedIn
        ? await _create(context)
        : BotToastUtils.showError(context.t.cm_action_failed);
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.step);

  final CreateCommunityStep step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      spacing: 6,
      children: [
        for (final item in CreateCommunityStep.values)
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 4,
              decoration: BoxDecoration(
                color: item.index <= step.index
                    ? theme.primaryColor
                    : theme.dividerColor,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
      ],
    );
  }
}
