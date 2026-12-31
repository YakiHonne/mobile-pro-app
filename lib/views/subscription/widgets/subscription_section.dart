import '../../../utils/theme/no_hover_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../logic/subscription_cubit/subscription_cubit.dart';
import '../../../models/yakipro_pricing_plan_model.dart';
import '../../../models/yakipro_subscription_model.dart';
import '../../../repositories/http_functions_repository.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/stripe_handoff.dart';
import '../../../utils/theme/custom/buttons_theme.dart';
import '../../../utils/utils.dart';
import '../../pricing/widgets/plans_not_loaded.dart';
import '../../settings/widgets/settings_primitives.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/response_snackbar.dart';
import 'restore_purchases.dart';

// ── Date helpers ──────────────────────────────────────────────────────────────

const _kMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String fmtSubDate(int ts) {
  if (ts == 0) return '—';
  final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
  return '${_kMonths[dt.month - 1]} ${dt.day}, ${dt.year}';
}

// ── Main section ──────────────────────────────────────────────────────────────

class SubscriptionSection extends StatefulWidget {
  const SubscriptionSection({
    super.key,
    required this.onUpgrade,
    @visibleForTesting this.loadPlans,
  });
  final VoidCallback onUpgrade;
  final Future<List<PricingPlan>> Function()? loadPlans;

  @override
  State<SubscriptionSection> createState() => _SubscriptionSectionState();
}

class _SubscriptionSectionState extends State<SubscriptionSection> {
  void _toastResult(bool ok, String successMessage) {
    if (!mounted) return;
    ok
        ? BotToastUtils.showSuccess(successMessage)
        : BotToastUtils.showError(context.t.sub_action_failed);
  }

  // The success message is read before the await: arguments evaluate left to
  // right, so reading it after would touch a possibly-unmounted context.
  Future<void> _cancel() async {
    final message = context.t.sub_cancel_success;
    _toastResult(await subscriptionCubit.cancelSubscription(), message);
  }

  Future<void> _resume() async {
    final message = context.t.sub_resume_success;
    _toastResult(await subscriptionCubit.resumeSubscription(), message);
  }

  Future<void> _manageBilling() async {
    final opened = await openStripeHandoff(
      request: subscriptionCubit.billingPortalUrl,
      isCurrent: () => mounted,
    );
    if (mounted && !opened) {
      BotToastUtils.showError(context.t.sub_action_failed);
    }
  }

  Future<void> _changePlan(String planId, String priceId) async {
    final message = context.t.sub_change_success;
    _toastResult(await subscriptionCubit.changePlan(planId, priceId), message);
  }

  Future<void> _cancelChange() async {
    final message = context.t.sub_cancel_change_success;
    _toastResult(await subscriptionCubit.cancelPendingChange(), message);
  }

  @override
  Widget build(BuildContext context) {
    // No buildWhen: the in-flight action flags now live in this state too, and
    // every one of them drives a spinner here. Equatable dedupes the rest.
    return BlocBuilder<SubscriptionCubit, SubscriptionState>(
      bloc: subscriptionCubit,
      builder: (context, state) {
        final theme = Theme.of(context);

        if (state.refreshing && state.subscriptionStatus == null) {
          return Padding(
            padding: const EdgeInsets.all(kDefaultPadding * 2),
            child: Center(
              child: SpinKitCircle(color: theme.primaryColor, size: 32),
            ),
          );
        }

        if (state.subscriptionStatus == null) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              kDefaultPadding,
              kDefaultPadding * 2,
              kDefaultPadding,
              kDefaultPadding,
            ),
            child: Column(
              children: [
                AppIcon(
                  LucideIcons.wifiOff,
                  size: 36,
                  color: theme.highlightColor,
                ),
                const SizedBox(height: kDefaultPadding / 2 + 2),
                Text(
                  context.t.sub_load_error,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: kDefaultPadding / 2 + 2),
                OutlinedButton(
                  onPressed: subscriptionCubit.refreshStatus,
                  child: Text(context.t.sub_retry),
                ),
              ],
            ),
          );
        }

        final s = state.subscriptionStatus!;
        final isStripeActive = s.lastPaymentMethod == 'stripe' && s.active;
        final isIapActive = s.lastPaymentMethod == 'iap' && s.active;
        final showStripeControls =
            isStripeActive && (!kIapEnabled || isDesktopPlatform);
        final isPointsActive = s.lastPaymentMethod == 'points' && s.active;
        // User subscribed via web (Stripe/Lightning/points) but is on a store build
        final showWebManagedBanner =
            kIapEnabled &&
            !isDesktopPlatform &&
            s.active &&
            !isIapActive &&
            !isPointsActive &&
            !s.inTrial &&
            s.lastPaymentMethod.isNotEmpty;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SettingsSectionLabel(context.t.sub_current_plan),
            CurrentPlanGroup(status: s),
            if (s.inTrial || s.cancelAtPeriodEnd) ...[
              const SizedBox(height: kDefaultPadding / 2 - 2),
              SubStatusBanner(status: s),
            ],
            if (!(s.inTrial || showStripeControls)) ...[
              const SizedBox(height: kDefaultPadding / 2 - 2),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: widget.onUpgrade,
                    child: Text(
                      s.active
                          ? context.t.sub_manage_subscription
                          : context.t.pricing_cta_subscribe,
                    ),
                  ),
                ),
              ),
            ],
            if (s.active &&
                (s.nextSubscription > 0 ||
                    s.lastPaymentMethod.isNotEmpty ||
                    s.lastSubscription > 0)) ...[
              SettingsSectionLabel(context.t.sub_billing_details),
              SettingsGroupCard(
                children: [
                  if (!s.cancelAtPeriodEnd && s.nextSubscription > 0)
                    SettingsRow(
                      label: context.t.sub_next_renewal,
                      trailing: Text(
                        _fmtDate(s.nextSubscription),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  if (s.lastPaymentMethod.isNotEmpty)
                    SettingsRow(
                      label: context.t.sub_payment_method,
                      trailing: PaymentMethodLabel(method: s.lastPaymentMethod),
                    ),
                  if (s.lastSubscription > 0)
                    SettingsRow(
                      label: context.t.sub_last_payment,
                      trailing: Text(
                        _fmtDate(s.lastSubscription),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  if (showStripeControls)
                    BillingActionsGroup(
                      status: s,
                      cancelling: state.cancelling,
                      resuming: state.resuming,
                      managingBilling: state.managingBilling,
                      onCancel: () => _showCancelConfirm(context, s),
                      onResume: _resume,
                      onManageBilling: _manageBilling,
                    ),
                ],
              ),
            ],
            if (s.hasPendingChange) ...[
              SettingsSectionLabel(context.t.sub_pending_change),
              PendingChangeGroup(
                status: s,
                cancellingChange: state.cancellingChange,
                // Elsewhere, store builds included, the change is only shown.
                onCancelChange: showStripeControls ? _cancelChange : null,
              ),
            ],
            if (showStripeControls) ...[
              SettingsSectionLabel(context.t.sub_manage_plans),
              PlanSwitcherGroup(
                status: s,
                changingPlan: state.changingPlan,
                onChangePlan: _changePlan,
                loadPlans: widget.loadPlans,
              ),
            ],
            if (s.inTrial) ...[
              SettingsSectionLabel(context.t.sub_actions),
              SubActionsGroup(onUpgrade: widget.onUpgrade),
            ],
            if (kIapEnabled && isMobileStorePlatform && isIapActive) ...[
              SettingsSectionLabel(context.t.pricing_manage_on_store),
              const _ManageOnStoreButton(),
            ],
            if (showWebManagedBanner) ...[
              SettingsSectionLabel(context.t.pricing_manage_on_store),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding,
                ),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding,
                    vertical: kDefaultPadding * 0.75,
                  ),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(kSettingsGroupRadius),
                    border: Border.all(color: theme.dividerColor, width: 0.5),
                  ),
                  child: Text(
                    context.t.sub_managed_via_web,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                ),
              ),
            ],
            if (kIapEnabled && isMobileStorePlatform) ...[
              SettingsSectionLabel(context.t.pricing_restore_purchases),
              const RestorePurchasesButton(),
            ],
            SettingsSectionLabel(context.t.sub_payment_history),
            PaymentHistoryGroup(history: s.history),
            const SizedBox(height: kDefaultPadding * 2),
          ],
        );
      },
    );
  }

  String _fmtDate(int ts) => fmtSubDate(ts);

  void _showCancelConfirm(BuildContext context, YakiProSubscriptionStatus s) {
    showCupertinoCustomDialogue(
      context: context,
      title: context.t.sub_cancel_title,
      description: context.t.sub_cancel_desc(
        date: _fmtDate(s.nextSubscription),
      ),
      setDescriptionMaxLine: true,
      buttonText: context.t.sub_cancel_confirm,
      buttonTextColor: kRed,
      onClicked: () {
        Navigator.of(context).pop();
        _cancel();
      },
    );
  }
}

// ── Plan badge ────────────────────────────────────────────────────────────────

class PlanBadge extends StatelessWidget {
  const PlanBadge({super.key, required this.plan});
  final String plan;

  static const _kOrange = Color(0xFFf97316);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Color bg, fg;
    if (plan == 'premium') {
      bg = _kOrange.withValues(alpha: 0.15);
      fg = _kOrange;
    } else {
      bg = theme.cardColor;
      fg = theme.highlightColor;
    }
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2,
        vertical: kDefaultPadding / 4 - 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        border: Border.all(color: fg.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(kDefaultPadding),
      ),
      child: Text(
        plan[0].toUpperCase() + plan.substring(1),
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}

// ── Payment method label ──────────────────────────────────────────────────────

class PaymentMethodLabel extends StatelessWidget {
  const PaymentMethodLabel({super.key, required this.method});
  final String method;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (method == 'lightning') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(LucideIcons.zap, size: 14, color: theme.highlightColor),
          const SizedBox(width: kDefaultPadding / 4),
          Text(
            context.t.settings_payment_method_lightning,
            style: theme.textTheme.bodySmall,
          ),
        ],
      );
    }
    if (method == 'stripe') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(
            LucideIcons.creditCard,
            size: 14,
            color: theme.highlightColor,
          ),
          const SizedBox(width: kDefaultPadding / 4),
          Text(
            context.t.settings_payment_method_card,
            style: theme.textTheme.bodySmall,
          ),
        ],
      );
    }
    if (method == 'iap') {
      final store = mobileStore;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            switch (store) {
              MobileStore.apple => Icons.apple,
              MobileStore.google => Icons.android,
              null => Icons.storefront,
            },
            size: 14,
            color: theme.highlightColor,
          ),
          const SizedBox(width: kDefaultPadding / 4),
          Text(switch (store) {
            MobileStore.apple => 'App Store',
            MobileStore.google => 'Google Play',
            null => context.t.checkout_method_iap,
          }, style: theme.textTheme.bodySmall),
        ],
      );
    }
    if (method == 'points') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(LucideIcons.trophy, size: 14, color: theme.highlightColor),
          const SizedBox(width: kDefaultPadding / 4),
          Text(
            context.t.settings_payment_method_points,
            style: theme.textTheme.bodySmall,
          ),
        ],
      );
    }
    return Text(
      '—',
      style: theme.textTheme.bodySmall?.copyWith(color: theme.highlightColor),
    );
  }
}

// ── Current plan group ────────────────────────────────────────────────────────

class CurrentPlanGroup extends StatelessWidget {
  const CurrentPlanGroup({super.key, required this.status});
  final YakiProSubscriptionStatus status;

  @override
  Widget build(BuildContext context) {
    final s = status;
    String statusLabel;
    Color statusColor;
    if (!s.active) {
      statusLabel = context.t.sub_status_inactive;
      statusColor = Colors.red;
    } else if (s.inTrial) {
      statusLabel = context.t.sub_status_trial;
      statusColor = const Color(0xFF697BD8);
    } else if (s.cancelAtPeriodEnd) {
      statusLabel = context.t.sub_status_cancelling;
      statusColor = const Color(0xFFf97316);
    } else {
      statusLabel = context.t.sub_status_active;
      statusColor = Colors.green;
    }

    return SettingsGroupCard(
      children: [
        SettingsRow(
          label: context.t.sub_plan_label,
          trailing: PlanBadge(plan: s.plan),
        ),
        SettingsRow(
          label: context.t.sub_status_label,
          trailing: SettingsStatusBadge(label: statusLabel, color: statusColor),
        ),
      ],
    );
  }
}

// ── Status banner ─────────────────────────────────────────────────────────────

class SubStatusBanner extends StatelessWidget {
  const SubStatusBanner({super.key, required this.status});
  final YakiProSubscriptionStatus status;

  static const _kOrange = Color(0xFFf97316);
  static const _kPurple = Color(0xFF697BD8);

  @override
  Widget build(BuildContext context) {
    final s = status;
    if (s.inTrial) {
      return _SubBanner(
        color: _kPurple,
        text: context.t.sub_trial_active(date: fmtSubDate(s.trialEndsAt)),
      );
    }
    if (s.cancelAtPeriodEnd) {
      return _SubBanner(
        color: _kOrange,
        text: context.t.sub_ending_on(date: fmtSubDate(s.nextSubscription)),
      );
    }
    return const SizedBox.shrink();
  }
}

class _SubBanner extends StatelessWidget {
  const _SubBanner({required this.color, required this.text});
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding / 2 + 4,
        vertical: kDefaultPadding / 2,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        border: Border.all(color: color.withValues(alpha: 0.35)),
        borderRadius: BorderRadius.circular(kSettingsGroupRadius),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: color,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Pending change group ──────────────────────────────────────────────────────

class PendingChangeGroup extends StatelessWidget {
  const PendingChangeGroup({
    super.key,
    required this.status,
    required this.cancellingChange,
    required this.onCancelChange,
  });

  final YakiProSubscriptionStatus status;
  final bool cancellingChange;
  final VoidCallback? onCancelChange;

  @override
  Widget build(BuildContext context) {
    final s = status;
    final theme = Theme.of(context);

    return Column(
      children: [
        SettingsGroupCard(
          children: [
            SettingsRow(
              label: context.t.sub_change_label,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PlanBadge(plan: s.plan),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: kDefaultPadding / 4,
                    ),
                    child: Text(
                      '→',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.highlightColor,
                      ),
                    ),
                  ),
                  PlanBadge(plan: s.pendingPlan),
                ],
              ),
            ),
            SettingsRow(
              label: context.t.sub_takes_effect,
              trailing: Text(
                fmtSubDate(s.nextSubscription),
                style: theme.textTheme.bodySmall,
              ),
            ),
            if (s.pendingPlanSince > 0)
              SettingsRow(
                label: context.t.sub_scheduled_on,
                trailing: Text(
                  fmtSubDate(s.pendingPlanSince),
                  style: theme.textTheme.bodySmall,
                ),
              ),
          ],
        ),
        if (onCancelChange != null) ...[
          const SizedBox(height: kDefaultPadding / 2 - 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: cancellingChange ? null : onCancelChange,
                child: cancellingChange
                    ? SpinKitCircle(color: theme.primaryColor, size: 16)
                    : Text(context.t.sub_cancel_change),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

// ── Plan switcher group ───────────────────────────────────────────────────────

class PlanSwitcherGroup extends StatefulWidget {
  const PlanSwitcherGroup({
    super.key,
    required this.status,
    required this.changingPlan,
    required this.onChangePlan,
    this.loadPlans,
  });

  final YakiProSubscriptionStatus status;
  final String? changingPlan;
  final void Function(String planId, String priceId) onChangePlan;
  final Future<List<PricingPlan>> Function()? loadPlans;

  @override
  State<PlanSwitcherGroup> createState() => _PlanSwitcherGroupState();
}

class _PlanSwitcherGroupState extends State<PlanSwitcherGroup> {
  List<PricingPlan> _plans = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final load =
        widget.loadPlans ?? HttpFunctionsRepository.yakiProGetSubscriptionPlans;
    final plans = await load();
    if (!mounted) return;
    setState(() {
      _plans = plans;
      _isLoading = false;
    });
  }

  void _retry() {
    setState(() => _isLoading = true);
    _load();
  }

  void _confirmSwitch(PricingPlan plan) {
    final navigator = Navigator.of(context, rootNavigator: true);
    final status = widget.status;
    final account = currentSigner?.getPublicKey();
    final price = '${plan.price} ${context.t.settings_plan_period}';
    final current =
        _plans.where((p) => p.plan == status.plan).firstOrNull?.name ??
        status.plan.capitalizeFirst();
    showCupertinoCustomDialogue(
      context: context,
      title: context.t.sub_switch_title(plan: plan.name),
      description: status.nextSubscription > 0
          ? context.t.sub_switch_desc(
              price: price,
              date: fmtSubDate(status.nextSubscription),
              current: current,
            )
          : context.t.sub_switch_desc_no_date(price: price, current: current),
      isDestructive: false,
      setTitleMaxLine: true,
      setDescriptionMaxLine: true,
      buttonText: context.t.sub_switch_confirm,
      buttonTextColor: Theme.of(context).primaryColor,
      onClicked: () {
        navigator.pop();
        if (!mounted) return;
        // What was agreed to may no longer hold for this account.
        if (widget.status != status ||
            currentSigner?.getPublicKey() != account) {
          BotToastUtils.showError(context.t.sub_action_failed);
          return;
        }
        widget.onChangePlan(plan.plan, plan.priceId);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (_isLoading) {
      return Padding(
        padding: const EdgeInsets.all(kDefaultPadding),
        child: Center(
          child: SpinKitCircle(color: theme.primaryColor, size: 32),
        ),
      );
    }
    if (_plans.isEmpty) return PlansNotLoaded(onRetry: _retry);

    final s = widget.status;
    final hasPending = s.hasPendingChange;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      child: Column(
        children: [
          Row(
            children: _plans.map((plan) {
              final isCurrent = plan.plan == s.plan;
              final isLoading = widget.changingPlan == plan.plan;
              // A plan that is ending must be resumed first: its next renewal,
              // which the question names, will not happen.
              final isUnavailable =
                  hasPending || s.cancelAtPeriodEnd || plan.priceId.isEmpty;
              final isDisabled = isCurrent || isLoading || isUnavailable;

              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: plan == _plans.first ? 0 : kDefaultPadding / 2 - 2,
                  ),
                  child: Container(
                    padding: const EdgeInsets.all(kDefaultPadding / 2 + 4),
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? theme.primaryColor.withValues(alpha: 0.05)
                          : theme.cardColor,
                      borderRadius: BorderRadius.circular(kSettingsGroupRadius),
                      border: Border.all(
                        color: isCurrent
                            ? theme.primaryColor
                            : theme.dividerColor,
                        width: isCurrent ? 1.5 : 0.5,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Flexible(
                              child: Text(
                                plan.name,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (isCurrent)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: kDefaultPadding / 4,
                                  vertical: kDefaultPadding / 4 - 3,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.primaryColor.withValues(
                                    alpha: 0.12,
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    kDefaultPadding,
                                  ),
                                ),
                                child: Text(
                                  context.t.sub_current,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: theme.primaryColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: kDefaultPadding / 4),
                        Text(
                          plan.price,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          context.t.settings_plan_period,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.highlightColor,
                          ),
                        ),
                        const SizedBox(height: kDefaultPadding / 2 + 2),
                        SizedBox(
                          width: double.infinity,
                          child: isCurrent
                              ? OutlinedButton(
                                  onPressed: null,
                                  style:
                                      OutlinedButton.styleFrom(
                                        foregroundColor: theme.primaryColor,
                                        side: BorderSide(
                                          color: theme.primaryColor.withValues(
                                            alpha: 0.4,
                                          ),
                                        ),
                                      ).copyWith(
                                        overlayColor: noHoverOverlay(
                                          Theme.of(
                                            context,
                                          ).colorScheme.onSurface,
                                        ),
                                      ),
                                  child: Text(context.t.sub_current),
                                )
                              : TextButton(
                                  style: isUnavailable
                                      ? TbuttonsTheme.offTextButtonStyle(theme)
                                      : null,
                                  onPressed: isDisabled
                                      ? null
                                      : () => _confirmSwitch(plan),
                                  child: isLoading
                                      ? SpinKitCircle(color: kWhite, size: 14)
                                      : Text(context.t.sub_switch),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          if (s.lastPaymentMethod.isNotEmpty) ...[
            const SizedBox(height: kDefaultPadding / 2),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding / 2 + 4,
                vertical: kDefaultPadding / 2,
              ),
              decoration: BoxDecoration(
                color: theme.primaryColor.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(kSettingsGroupRadius),
                border: Border.all(
                  color: theme.primaryColor.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  AppIcon(
                    LucideIcons.lightbulb,
                    size: 18,
                    color: theme.primaryColor,
                  ),
                  const SizedBox(width: kDefaultPadding / 2),
                  Expanded(
                    child: Text(
                      s.lastPaymentMethod == 'lightning'
                          ? context.t.sub_note_lightning
                          : context.t.sub_note_stripe,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ── Sub actions group ─────────────────────────────────────────────────────────

class SubActionsGroup extends StatelessWidget {
  const SubActionsGroup({super.key, required this.onUpgrade});

  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      child: SizedBox(
        width: double.infinity,
        child: TextButton(
          onPressed: onUpgrade,
          child: Text(context.t.sub_upgrade_now),
        ),
      ),
    );
  }
}

// ── Billing actions group ─────────────────────────────────────────────────────

class BillingActionsGroup extends StatelessWidget {
  const BillingActionsGroup({
    super.key,
    required this.status,
    required this.cancelling,
    required this.resuming,
    required this.managingBilling,
    required this.onCancel,
    required this.onResume,
    required this.onManageBilling,
  });

  final YakiProSubscriptionStatus status;
  final bool cancelling;
  final bool resuming;
  final bool managingBilling;
  final VoidCallback onCancel;
  final VoidCallback onResume;
  final VoidCallback onManageBilling;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = status;

    return Padding(
      padding: const EdgeInsets.all(kDefaultPadding / 2 + 2),
      child: Row(
        children: [
          Expanded(
            child: TextButton(
              onPressed: managingBilling ? null : onManageBilling,
              style: TbuttonsTheme.solidTextButtonStyle(theme.primaryColor),
              child: managingBilling
                  ? const SpinKitCircle(color: kWhite, size: 16)
                  : Text(context.t.sub_manage_billing),
            ),
          ),
          const SizedBox(width: kDefaultPadding / 2 - 2),
          Expanded(
            child: s.cancelAtPeriodEnd
                ? TextButton(
                    onPressed: resuming ? null : onResume,
                    style: TbuttonsTheme.solidTextButtonStyle(
                      theme.primaryColor,
                    ),
                    child: resuming
                        ? const SpinKitCircle(color: kWhite, size: 16)
                        : Text(context.t.sub_resume),
                  )
                : TextButton(
                    onPressed: cancelling ? null : onCancel,
                    style: TbuttonsTheme.solidTextButtonStyle(
                      Colors.red,
                      borderColor: Colors.red,
                    ),
                    child: cancelling
                        ? const SpinKitCircle(color: kWhite, size: 16)
                        : Text(context.t.cancel.capitalizeFirst()),
                  ),
          ),
        ],
      ),
    );
  }
}

// ── Manage on store button ────────────────────────────────────────────────────

class _ManageOnStoreButton extends StatelessWidget {
  const _ManageOnStoreButton();

  static const _kIosUrl = 'https://apps.apple.com/account/subscriptions';
  static const _kAndroidUrl =
      'https://play.google.com/store/account/subscriptions';

  @override
  Widget build(BuildContext context) {
    final store = mobileStore;
    if (store == null) return const SizedBox.shrink();
    final isApple = store == MobileStore.apple;
    final url = isApple ? _kIosUrl : _kAndroidUrl;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      child: SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          icon: Icon(isApple ? Icons.apple : Icons.android, size: 18),
          label: Text(
            isApple ? 'Manage on App Store' : 'Manage on Google Play',
          ),
          onPressed: () =>
              launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
        ),
      ),
    );
  }
}

// ── Payment history group ─────────────────────────────────────────────────────

const int _kPaymentsPerPage = 5;

class PaymentHistoryGroup extends StatefulWidget {
  const PaymentHistoryGroup({super.key, required this.history});
  final List<YakiProPaymentRecord> history;

  @override
  State<PaymentHistoryGroup> createState() => _PaymentHistoryGroupState();
}

class _PaymentHistoryGroupState extends State<PaymentHistoryGroup> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final history = widget.history;

    if (history.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: kDefaultPadding),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(kSettingsGroupRadius),
            border: Border.all(color: theme.dividerColor, width: 0.5),
          ),
          child: Text(
            context.t.sub_no_payments,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final records = history.reversed.toList();
    final totalPages = (records.length / _kPaymentsPerPage).ceil();
    final currentPage = _page >= totalPages ? totalPages - 1 : _page;
    final pageRecords = records
        .skip(currentPage * _kPaymentsPerPage)
        .take(_kPaymentsPerPage)
        .toList();

    return SettingsGroupCard(
      children: [
        for (final entry in pageRecords)
          SettingsRow(
            label: fmtSubDate(entry.lastSubscription),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PaymentMethodLabel(method: entry.lastPaymentMethod),
                const SizedBox(width: kDefaultPadding / 2),
                PlanBadge(plan: entry.plan),
              ],
            ),
          ),
        if (totalPages > 1)
          _PaginationBar(
            page: currentPage,
            totalPages: totalPages,
            onPrevious: currentPage > 0
                ? () => setState(() => _page = currentPage - 1)
                : null,
            onNext: currentPage < totalPages - 1
                ? () => setState(() => _page = currentPage + 1)
                : null,
          ),
      ],
    );
  }
}

class _PaginationBar extends StatelessWidget {
  const _PaginationBar({
    required this.page,
    required this.totalPages,
    required this.onPrevious,
    required this.onNext,
  });
  final int page;
  final int totalPages;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding / 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            onPressed: onPrevious,
            icon: const AppIcon(LucideIcons.chevronLeft, size: 18),
            tooltip: 'Previous',
          ),
          Text(
            '${page + 1} / $totalPages',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.highlightColor,
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: const AppIcon(LucideIcons.chevronRight, size: 18),
            tooltip: 'Next',
          ),
        ],
      ),
    );
  }
}
