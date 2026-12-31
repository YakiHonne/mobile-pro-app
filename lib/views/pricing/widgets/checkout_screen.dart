import '../../widgets/adaptive_modal.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:lottie/lottie.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../logic/checkout_cubit/checkout_cubit.dart';
import '../../../logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import '../../../models/yakipro_pricing_plan_model.dart';
import '../../../routes/navigator.dart';
import '../../../utils/utils.dart';
import '../../settings/widgets/settings_primitives.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/glass/yaki_glass_nav_app_bar.dart';
import '../../widgets/glass/yaki_glass_scaffold.dart';
import 'identity_onboarding_view.dart';
import 'lightning_invoice_sheet.dart';

/// Renders one plan purchase end to end: the in-flight and error states (no
/// toasts — everything renders here), the success screen, and the identity
/// onboarding that follows it. [CheckoutCubit] owns the payment itself.
class CheckoutScreen extends StatelessWidget {
  const CheckoutScreen({
    super.key,
    required this.plan,
    required this.method,
    this.activeAndroidPurchase,
    @visibleForTesting this.createCubit,
  });

  final PricingPlan plan;
  final CheckoutMethod method;
  final CheckoutCubit Function()? createCubit;

  /// The user's current Play subscription, when switching plans — passed so
  /// Play replaces it in place rather than starting a parallel subscription.
  final PurchaseDetails? activeAndroidPurchase;

  static Route<bool> route({
    required PricingPlan plan,
    required CheckoutMethod method,
    PurchaseDetails? activeAndroidPurchase,
  }) => MaterialPageRoute<bool>(
    builder: (_) => CheckoutScreen(
      plan: plan,
      method: method,
      activeAndroidPurchase: activeAndroidPurchase,
    ),
  );

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          (createCubit?.call() ??
                CheckoutCubit(
                  plan: plan,
                  method: method,
                  activeAndroidPurchase: activeAndroidPurchase,
                ))
            ..start(),
      child: const _CheckoutBody(),
    );
  }
}

class _CheckoutBody extends StatelessWidget {
  const _CheckoutBody();

  String _methodLabel(CheckoutMethod method) => switch (method) {
    CheckoutMethod.iap => t.checkout_method_iap,
    CheckoutMethod.stripe => t.checkout_method_stripe,
    CheckoutMethod.lightning => t.checkout_method_ln,
  };

  Future<void> _showInvoiceSheet(
    BuildContext context,
    CheckoutCubit cubit,
    String invoice,
  ) async {
    cubit.invoiceShown();
    await showAdaptiveModal<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => LightningInvoiceSheet(
        invoice: invoice,
        planName: cubit.plan.name,
        sats: cubit.plan.sats,
        pubkey: cubit.pubkey,
        onPaymentHint: () async {
          await cubit.lightningPaymentHint();
          if (cubit.state.phase == CheckoutPhase.success &&
              sheetContext.mounted &&
              (ModalRoute.of(sheetContext)?.isCurrent ?? false)) {
            Navigator.of(sheetContext).pop();
          }
        },
        isCurrent: () => cubit.isLightningSessionCurrent,
      ),
    );
    cubit.lightningDismissed();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CheckoutCubit>();
    final method = _methodLabel(cubit.method);

    return BlocConsumer<CheckoutCubit, CheckoutState>(
      listenWhen: (prev, next) =>
          prev.phase != next.phase || prev.invoice != next.invoice,
      listener: (context, state) {
        // A check can end while this screen is already leaving.
        if (state.phase == CheckoutPhase.cancelled &&
            (ModalRoute.of(context)?.isCurrent ?? true)) {
          Navigator.of(context).pop(false);
        }
        // `_showInvoiceSheet` clears the invoice from state before opening, so
        // a later phase-only emit can't land here and reopen the sheet.
        final invoice = state.invoice;
        if (invoice != null) _showInvoiceSheet(context, cubit, invoice);
      },
      builder: (context, state) {
        if (state.phase == CheckoutPhase.onboarding) {
          return IdentityOnboardingView(
            onDone: () => YNavigator.popToRoot(context),
            onSkip: () => YNavigator.popToRoot(context),
          );
        }

        final plan = cubit.method == CheckoutMethod.lightning
            ? withPrice(
                cubit.plan,
                cubit.plan.sats,
                period: t.pricing_sats_period,
              )
            : state.storePrice.isEmpty
            ? cubit.plan
            : withPrice(cubit.plan, state.storePrice);

        // Only the store purchase genuinely can't be abandoned mid-flight —
        // every other phase must offer a way out.
        final canLeave =
            state.phase != CheckoutPhase.paying ||
            cubit.method != CheckoutMethod.iap;
        final isSuccess = state.phase == CheckoutPhase.success;

        return PopScope(
          canPop: canLeave && !isSuccess,
          child: YakiGlassScaffold(
            appBar: YakiGlassNavAppBar(
              title: isSuccess ? t.pricing_payment_confirmed : t.checkout_title,
              leadingIcon: LucideIcons.x,
              onBack: canLeave && !isSuccess
                  ? () => Navigator.of(context).pop(false)
                  : null,
            ),
            body: SafeArea(
              top: false,
              child: ReadableColumn(
                child: Padding(
                  // These bodies are Columns, not scroll views, so the glass
                  // bar's inset has to be reserved here or the summary card
                  // sits under it. The success body is the exception: nothing
                  // of it sits under the bar, and reserving the inset would
                  // push its centred content down by half the bar's height.
                  padding: EdgeInsets.fromLTRB(
                    kDefaultPadding,
                    isSuccess ? 0 : yakiGlassScaffoldTopInset(context),
                    kDefaultPadding,
                    isSuccess ? 0 : kDefaultPadding,
                  ),
                  child: switch (state.phase) {
                    CheckoutPhase.paying => _PayingBody(
                      plan: plan,
                      method: method,
                      notice: state.notice,
                    ),
                    CheckoutPhase.waiting => _WaitingBody(
                      plan: plan,
                      method: method,
                      wait: state.wait,
                      onCheck: cubit.checkAgain,
                      onClose: () => Navigator.of(context).pop(false),
                    ),
                    CheckoutPhase.handedOff => _HandedOffBody(
                      plan: plan,
                      method: method,
                      onDone: () async {
                        await cubit.finishStripeHandoff();
                        if (context.mounted) Navigator.of(context).pop(true);
                      },
                    ),
                    CheckoutPhase.failed => _FailedBody(
                      error: state.error,
                      onRetry: cubit.start,
                      onCancel: () => Navigator.of(context).pop(false),
                    ),
                    CheckoutPhase.success => _SuccessBody(
                      plan: plan,
                      onOnboard: () {
                        // Unknown user (state not loaded yet) falls through to
                        // onboarding: showing it twice beats never showing it.
                        final onboarded =
                            context
                                .read<YakiProAuthCubit>()
                                .state
                                .user
                                ?.onboarded ??
                            false;
                        if (onboarded) {
                          Navigator.of(context).pop(true);
                        } else {
                          cubit.startOnboarding();
                        }
                      },
                    ),
                    CheckoutPhase.onboarding ||
                    CheckoutPhase.cancelled => const SizedBox.shrink(),
                  },
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Order summary shared by the in-flight and success states, so the user sees
/// exactly what they're paying for while it settles.
class OrderSummaryCard extends StatelessWidget {
  const OrderSummaryCard({super.key, required this.plan, required this.method});

  final PricingPlan plan;
  final String method;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Label outside the card, uppercase — the app's settings convention.
        Padding(
          padding: const EdgeInsets.only(
            left: kDefaultPadding / 2,
            bottom: kDefaultPadding / 2 - 2,
          ),
          child: Text(
            context.t.checkout_order_summary.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.highlightColor,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kSettingsGroupRadius),
            border: Border.all(color: theme.dividerColor, width: 0.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(kSettingsGroupRadius),
            child: Column(
              children: [
                _row(context, context.t.checkout_plan, plan.name),
                _divider(theme),
                _row(context, context.t.checkout_method, method),
                // Total last and tinted — it's the figure being charged.
                if (plan.price.isNotEmpty) ...[
                  _divider(theme),
                  _row(
                    context,
                    context.t.checkout_total,
                    '${plan.price} ${plan.period}',
                    strong: true,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _divider(ThemeData theme) => Divider(
    height: 0.5,
    thickness: 0.5,
    indent: kDefaultPadding,
    color: theme.dividerColor,
  );

  Widget _row(
    BuildContext context,
    String label,
    String value, {
    bool strong = false,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: kDefaultPadding,
        vertical: kDefaultPadding / 2 + 2,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.highlightColor,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: strong ? theme.primaryColor : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PayingBody extends StatelessWidget {
  const _PayingBody({
    required this.plan,
    required this.method,
    required this.notice,
  });

  final PricingPlan plan;
  final String method;
  final String notice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        OrderSummaryCard(plan: plan, method: method),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: kDefaultPadding,
            children: [
              SpinKitCircle(color: theme.primaryColor, size: 42),
              Column(
                spacing: kDefaultPadding / 4,
                children: [
                  Text(
                    context.t.checkout_processing,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    notice.isNotEmpty
                        ? notice
                        : context.t.checkout_processing_hint,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Terminal state for Stripe: checkout continues in the browser, so all this
/// screen can do is explain that and get out of the way.
class _HandedOffBody extends StatelessWidget {
  const _HandedOffBody({
    required this.plan,
    required this.method,
    required this.onDone,
  });

  final PricingPlan plan;
  final String method;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        OrderSummaryCard(plan: plan, method: method),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: kDefaultPadding,
            children: [
              AppIcon(
                LucideIcons.externalLink,
                size: 40,
                color: theme.primaryColor,
              ),
              Text(
                context.t.checkout_stripe_opened,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.highlightColor,
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: TextButton(onPressed: onDone, child: Text(context.t.ok)),
        ),
      ],
    );
  }
}

/// The payment may have been taken but is not confirmed, so this must read
/// neither as a failure nor as an invitation to pay again.
class _WaitingBody extends StatelessWidget {
  const _WaitingBody({
    required this.plan,
    required this.method,
    required this.wait,
    required this.onCheck,
    required this.onClose,
  });

  final PricingPlan plan;
  final String method;
  final CheckoutWait wait;
  final VoidCallback onCheck;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = switch (wait) {
      CheckoutWait.store => context.t.checkout_wait_store,
      CheckoutWait.pending => context.t.checkout_wait_pending,
      CheckoutWait.server => context.t.checkout_wait_server,
    };
    return Column(
      children: [
        OrderSummaryCard(plan: plan, method: method),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              child: Column(
                spacing: kDefaultPadding,
                children: [
                  AppIcon(
                    LucideIcons.clock,
                    size: 40,
                    color: theme.primaryColor,
                  ),
                  Column(
                    spacing: kDefaultPadding / 4,
                    children: [
                      Text(
                        context.t.checkout_wait_title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.highlightColor,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (wait == CheckoutWait.server) ...[
          SizedBox(
            width: double.infinity,
            child: TextButton(
              onPressed: onCheck,
              child: Text(context.t.checkout_check_again),
            ),
          ),
          const SizedBox(height: kDefaultPadding / 2),
          _SecondaryAction(label: context.t.ok, onTap: onClose),
        ] else
          SizedBox(
            width: double.infinity,
            child: TextButton(onPressed: onClose, child: Text(context.t.ok)),
          ),
      ],
    );
  }
}

class _SecondaryAction extends StatelessWidget {
  const _SecondaryAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.translucent,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding / 2,
          vertical: kDefaultPadding / 4,
        ),
        width: double.infinity,
        alignment: Alignment.center,
        child: Text(
          label,
          style: theme.textTheme.labelLarge!.copyWith(
            color: theme.primaryColorDark,
          ),
        ),
      ),
    );
  }
}

class _FailedBody extends StatelessWidget {
  const _FailedBody({
    required this.error,
    required this.onRetry,
    required this.onCancel,
  });

  final String error;
  final VoidCallback onRetry;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: kDefaultPadding,
            children: [
              AppIcon(LucideIcons.circleAlert, size: 44, color: Colors.red),
              Column(
                spacing: kDefaultPadding / 4,
                children: [
                  Text(
                    context.t.checkout_failed,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    error,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.highlightColor,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: TextButton(
            onPressed: onRetry,
            child: Text(context.t.checkout_retry),
          ),
        ),
        const SizedBox(height: kDefaultPadding / 2),
        _SecondaryAction(label: context.t.cancel, onTap: onCancel),
      ],
    );
  }
}

/// Confirms the purchase, then hands off to identity onboarding on its own.
/// No buttons: the user has already paid, and the only thing left is setup.
class _SuccessBody extends StatefulWidget {
  const _SuccessBody({required this.plan, required this.onOnboard});

  final PricingPlan plan;
  final VoidCallback onOnboard;

  @override
  State<_SuccessBody> createState() => _SuccessBodyState();
}

class _SuccessBodyState extends State<_SuccessBody> {
  static const _kDwell = Duration(seconds: 2);

  Timer? _advance;

  @override
  void initState() {
    super.initState();
    _advance = Timer(_kDwell, () {
      if (mounted) widget.onOnboard();
    });
  }

  @override
  void dispose() {
    _advance?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final plan = widget.plan;
    return FadeIn(
      child: Center(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: kDefaultPadding,
              children: [
                Center(
                  child: Lottie.asset(
                    LottieAnimations.success,
                    height: 13.h,
                    fit: BoxFit.contain,
                    frameRate: const FrameRate(60),
                    repeat: false,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: kDefaultPadding / 4,
                  children: [
                    Text(
                      plan.name,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge!.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (plan.price.isNotEmpty)
                      Text(
                        '${plan.price} ${plan.period}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium!.copyWith(
                          color: theme.primaryColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    Text(
                      context.t.pricing_footer,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.highlightColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
