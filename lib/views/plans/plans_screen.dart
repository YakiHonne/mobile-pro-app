import 'dart:async';

import '../widgets/adaptive_modal.dart';
import '../../desktop/workspace/desktop_workspace_shell.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import '../../logic/plans_cubit/plans_cubit.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/utils.dart';
import '../../utils/stripe_handoff.dart';
import '../communities/widgets/included_section.dart';
import '../main/home_screen.dart';
import '../pricing/pricing_screen.dart';
import 'widgets/enable_stripe_sheet.dart';
import 'widgets/plans_primitives.dart';
import 'widgets/pricing_section.dart';
import 'widgets/provider_section.dart';
import 'widgets/save_bar.dart';

class PlansScreen extends StatelessWidget {
  const PlansScreen({
    super.key,
    this.scrollController,
    this.topInsetOverride,
    this.createCubit = PlansCubit.new,
    this.communities,
  });

  final ScrollController? scrollController;

  /// Overrides the `HomeNav` top inset (used when embedded below a tab bar).
  final double? topInsetOverride;
  final PlansCubit Function() createCubit;

  /// Lists the communities in the subscription under the prices when given.
  final CreatorCommunitiesCubit? communities;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => createCubit()..load(),
      child: BlocSelector<PlansCubit, PlansState, bool>(
        selector: (state) => state.status == PlansStatus.saving,
        builder: (_, isSaving) => AbsorbPointer(
          absorbing: isSaving,
          child: _PlansBody(
            scrollController: scrollController,
            topInsetOverride: topInsetOverride,
            communities: communities,
          ),
        ),
      ),
    );
  }
}

class _PlansBody extends StatefulWidget {
  const _PlansBody({
    this.scrollController,
    this.topInsetOverride,
    this.communities,
  });

  final ScrollController? scrollController;
  final double? topInsetOverride;
  final CreatorCommunitiesCubit? communities;

  @override
  State<_PlansBody> createState() => _PlansBodyState();
}

class _PlansBodyState extends State<_PlansBody> {
  bool _isShown = false;

  /// Read at tap time, never cached: an unknown user must not lock a paying
  /// creator out of their own plans.
  bool get _isPaid => yakiProAuthCubit.state.user?.isActivePaidSub ?? true;

  Future<void> _goPricing() async {
    await DesktopPaneNavigation.push(context, PricingScreen.route());
    if (!mounted) return;
    final cubit = context.read<PlansCubit>();
    await cubit.load();
    cubit.edit(const PlansEdits());
  }

  /// Catches taps the row's own `IgnorePointer` swallowed while unpaid.
  Widget _paywalled({required bool locked, required Widget child}) => locked
      ? GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _goPricing,
          child: child,
        )
      : child;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PlansCubit, PlansState>(
      listener: (context, state) {
        if (state.status == PlansStatus.error && state.errorMessage != null) {
          BotToastUtils.showError(state.errorMessage!);
        }
      },
      builder: (context, state) {
        final cubit = context.read<PlansCubit>();
        final provider = state.provider;
        final accountId = provider?.id;
        final fiatCurrency =
            (state.plans.fiatCurrency ??
                    localDatabaseRepository.getActiveCurrency())
                .toUpperCase();
        final isPaid = _isPaid;
        final isBusy =
            state.status == PlansStatus.loading ||
            state.status == PlansStatus.saving;
        if (state.status == PlansStatus.loaded) _isShown = true;
        final hasPending = _isShown && state.hasChangesToSave && !isBusy;

        if (state.status == PlansStatus.loading && !_isShown) {
          return Center(
            child: SpinKitCircle(
              color: Theme.of(context).primaryColor,
              size: 32,
            ),
          );
        }

        final insets = HomeNav.maybeOf(context);
        final topInset = widget.topInsetOverride ?? insets?.topInset ?? 0;

        final edits = state.edits;
        final fiatSection = state.isFiatEnabled && state.isFiatKnown
            ? PlansPricingSection(
                title: context.t.plans_fiat_stripe,
                currency: fiatCurrency,
                prices: state.fiat,
                onAdd: (p) => cubit.edit(edits.withFiat([...edits.fiat, p])),
                onRemoveLocal: (i) => cubit.edit(
                  edits.withFiat(
                    [...edits.fiat]..removeAt(i - state.plans.fiat.length),
                  ),
                ),
                onDelete: (priceId) => _remove(priceId, 'fiat'),
              )
            : null;
        final lnSection = state.isLnEnabled
            ? PlansPricingSection(
                title: context.t.plans_lightning,
                currency: 'SATS',
                prices: state.ln,
                onAdd: (p) => cubit.edit(edits.withLn([...edits.ln, p])),
                onRemoveLocal: (i) => cubit.edit(
                  edits.withLn(
                    [...edits.ln]..removeAt(i - state.plans.ln.length),
                  ),
                ),
                onDelete: (priceId) => _remove(priceId, 'lightning'),
              )
            : null;

        return ReadableColumn(
          child: Stack(
            children: [
              RefreshIndicator(
                onRefresh: () async {
                  unawaited(widget.communities?.loadForPlans());
                  await cubit.load();
                  cubit.edit(const PlansEdits());
                },
                child: SafeArea(
                  bottom: true,
                  top: false,
                  child: CustomScrollView(
                    controller: widget.scrollController,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(height: topInset),
                            PlansSectionLabel(
                              context.t.plans_payment_providers,
                            ),
                            _paywalled(
                              locked: !isPaid,
                              child: PlansGroupCard(
                                children: [
                                  if (!state.isFiatKnown)
                                    PlansNotLoadedRow(
                                      label: context.t.plans_fiat_stripe,
                                      message: context.t.plans_fiat_not_loaded,
                                      onRetry: isBusy ? null : cubit.load,
                                    )
                                  else
                                    PlansProviderRow(
                                      label: context.t.plans_fiat_stripe,
                                      enabled:
                                          state.isSetup && state.isFiatEnabled,
                                      canToggle:
                                          state.isSetup &&
                                          (isPaid || state.isFiatEnabled),
                                      onToggle: state.isSetup
                                          ? cubit.switchFiat
                                          : null,
                                    ),
                                  if (accountId != null)
                                    PlansAccountRow(
                                      accountId: '#$accountId',
                                      onCopy: () {
                                        Clipboard.setData(
                                          ClipboardData(text: accountId),
                                        );
                                        BotToastUtils.showSuccess(
                                          context.t.nwcCopied,
                                        );
                                      },
                                      onManage: provider?.isSetup == true
                                          ? () async {
                                              final opened =
                                                  await openStripeHandoff(
                                                    request: cubit
                                                        .getProviderLoginUrl,
                                                    isCurrent: () =>
                                                        mounted &&
                                                        !cubit.isClosed,
                                                  );
                                              if (context.mounted && !opened) {
                                                BotToastUtils.showError(
                                                  context
                                                      .t
                                                      .plans_finish_setup_failed,
                                                );
                                              }
                                            }
                                          : null,
                                      busy: isBusy,
                                    ),
                                ],
                              ),
                            ),
                            if (state.isFiatKnown || provider != null)
                              PlansStripeActionRow(
                                provider: provider,
                                isBusy: isBusy,
                                onSetup: isPaid
                                    ? () => _openEnableStripe(context)
                                    : _goPricing,
                                cubit: cubit,
                              ),
                            const SizedBox(height: kDefaultPadding / 2 - 2),
                            _paywalled(
                              locked: !isPaid,
                              child: PlansGroupCard(
                                children: [
                                  if (state.isLightningKnown)
                                    PlansProviderRow(
                                      label: context.t.plans_lightning,
                                      sublabel:
                                          context.t.plans_lightning_subtitle,
                                      enabled: state.isLnEnabled,
                                      canToggle: isPaid || state.isLnEnabled,
                                      onToggle: cubit.switchLightning,
                                    )
                                  else
                                    PlansNotLoadedRow(
                                      label: context.t.plans_lightning,
                                      message:
                                          context.t.plans_lightning_not_loaded,
                                      onRetry: isBusy ? null : cubit.load,
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: kDefaultPadding / 2 - 2),
                            PlansSectionLabel(context.t.plans_pricing_tiers),
                            if (fiatSection == null && lnSection == null)
                              const PlansEmptyMethods()
                            else if (context.isTablet)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (fiatSection != null) ...[
                                    Expanded(child: fiatSection),
                                    if (lnSection != null)
                                      const SizedBox(
                                        width: kDefaultPadding / 2,
                                      ),
                                  ],
                                  if (lnSection != null)
                                    Expanded(child: lnSection),
                                ],
                              )
                            else ...[
                              if (fiatSection != null) ...[
                                fiatSection,
                                const SizedBox(height: kDefaultPadding / 2 + 2),
                              ],
                              if (lnSection != null) ...[
                                lnSection,
                                const SizedBox(height: kDefaultPadding / 2 + 2),
                              ],
                            ],
                            if (widget.communities case final communities?
                                when (state.isFiatEnabled &&
                                        state.fiat.isNotEmpty) ||
                                    (state.isLnEnabled && state.ln.isNotEmpty))
                              IncludedSection(cubit: communities),
                            SizedBox(
                              height:
                                  (insets?.bottomInset ?? kDefaultPadding * 2) +
                                  ((hasPending || isBusy)
                                      ? kPlansSaveBarHeight + kDefaultPadding
                                      : 0),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (hasPending || isBusy)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: (insets?.keyboardInset ?? 0) > 0
                      ? kDefaultPadding / 2
                      : (insets?.navBarTopInset ?? kDefaultPadding * 2),
                  child: PlansSaveBar(isBusy: isBusy, onSave: _save),
                ),
            ],
          ),
        );
      },
    );
  }

  void _showFailure(PlansSaveResult result, PlansState state) =>
      BotToastUtils.showError(switch (result) {
        PlansSaveResult.notLoaded => context.t.plans_not_loaded,
        PlansSaveResult.notPublished when state.needsPublish =>
          context.t.plans_not_published,
        _ => context.t.plans_save_failed,
      });

  Future<void> _remove(String priceId, String method) async {
    final cubit = context.read<PlansCubit>();
    final result = await cubit.removeProduct(priceId: priceId, method: method);
    if (!mounted || result == PlansSaveResult.done) return;
    _showFailure(result, cubit.state);
  }

  Future<void> _save() async {
    final cubit = context.read<PlansCubit>();
    final successMsg = context.t.plans_save_success;
    final result = await cubit.save();
    if (!mounted) return;
    result == PlansSaveResult.done
        ? BotToastUtils.showSuccess(successMsg)
        : _showFailure(result, cubit.state);
  }

  void _openEnableStripe(BuildContext context) {
    showAdaptiveModal(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: context.read<PlansCubit>(),
        child: const EnableStripeSheet(),
      ),
    );
  }
}
