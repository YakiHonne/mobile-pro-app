import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../logic/checkout_cubit/checkout_cubit.dart';
import '../../logic/checkout_cubit/store_prices.dart';
import '../../logic/checkout_cubit/store_purchases.dart';
import '../../logic/metadata_cubit/metadata_cubit.dart';
import '../../models/yakipro_pricing_plan_model.dart';
import '../../repositories/http_functions_repository.dart';
import '../../utils/bot_toast_util.dart';
import '../../utils/desktop_platform.dart';
import '../../utils/utils.dart';
import '../subscription/widgets/restore_purchases.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import '../widgets/logout_sheet.dart';
import '../widgets/response_snackbar.dart';
import 'widgets/checkout_screen.dart';
import 'widgets/plain_text_button.dart';
import 'widgets/plan_card.dart';
import 'widgets/plans_not_loaded.dart';
import 'widgets/pricing_hero.dart';

class PricingScreen extends StatefulWidget {
  const PricingScreen({
    super.key,
    this.blocking = false,
    @visibleForTesting this.loadPlans,
  });

  final Future<List<PricingPlan>> Function()? loadPlans;

  // true when shown because the trial ended / access is blocked: hides the
  // close button and disables back-navigation, since there's no home to
  // return to until the user picks a plan.
  final bool blocking;

  static Route<void> route() =>
      MaterialPageRoute(builder: (_) => const PricingScreen());

  @override
  State<PricingScreen> createState() => _PricingScreenState();
}

class _PricingScreenState extends State<PricingScreen> {
  bool _isLn = false;
  List<PricingPlan> _plans = [];
  bool _plansLoading = true;
  Map<String, String> _storePrices = const {};
  bool _pricesLoading = false;
  late final PageController _pageCtrl;
  int _page = 0;

  bool get _useIap => kIapEnabled && !isDesktopPlatform;

  @override
  void initState() {
    super.initState();
    // Slightly under a full page so the neighbouring card peeks in, making the
    // horizontal swipe discoverable.
    _pageCtrl = PageController(viewportFraction: 0.88)
      ..addListener(() {
        final p = _pageCtrl.page?.round() ?? 0;
        if (p != _page) setState(() => _page = p);
      });
    _fetchPlans();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchPlans() async {
    final load =
        widget.loadPlans ?? HttpFunctionsRepository.yakiProGetSubscriptionPlans;
    final result = await load();
    if (!mounted) return;
    setState(() {
      _plans = result;
      _plansLoading = false;
      _pricesLoading = _useIap && result.isNotEmpty;
    });
    if (!_pricesLoading) return;
    final prices = await loadStorePrices(result.map((p) => p.iapProductId));
    if (!mounted) return;
    setState(() {
      _storePrices = prices;
      _pricesLoading = false;
    });
  }

  void _retryPlans() {
    setState(() => _plansLoading = true);
    _fetchPlans();
  }

  /// Hands the plan off to [CheckoutScreen], which owns the payment, its
  /// states, the success screen and onboarding.
  Future<void> _checkout(PricingPlan plan) async {
    // A restore reads the same store updates, and may make buying unnecessary.
    if (_useIap && subscriptionCubit.state.restoringPurchases) return;
    await Navigator.of(context).push(
      CheckoutScreen.route(
        plan: plan,
        method: _useIap
            ? CheckoutMethod.iap
            : _isLn
            ? CheckoutMethod.lightning
            : CheckoutMethod.stripe,
      ),
    );
    if (mounted) setState(() {});
  }

  void _confirmChangeUser(BuildContext context) {
    showLogoutSheet(
      context,
      isChangingUser: true,
      onConfirm: () => settingsCubit.onLogoutTap(onPop: () {}),
    );
  }

  void _confirmDeleteAccount(BuildContext context) {
    showAccountDeletionDialogue(
      context: context,
      onDelete: () {
        settingsCubit.deleteUserAccount(
          onSuccess: () {
            Navigator.of(context).pop();
            BotToastUtils.showSuccess(context.t.deleteAccountMessage);
            settingsCubit.onLogoutTap(onPop: () {});
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pubkey = currentSigner?.getPublicKey() ?? '';
    // Our dollar price is not what the store charges, so it is never shown.
    final plans = _useIap
        ? [
            for (final plan in _plans)
              withPrice(plan, _storePrices[plan.iapProductId] ?? ''),
          ]
        : _plans;
    final userPlan = yakiProAuthCubit.state.user?.plan ?? '';
    final lastPaymentMethod =
        yakiProAuthCubit.state.user?.lastPaymentMethod ?? '';
    final isActivePaidSub =
        yakiProAuthCubit.state.user?.active == true &&
        yakiProAuthCubit.state.user?.inTrial == false;
    // User subscribed via web (Stripe/Lightning) while IAP is enabled — read-only on this screen
    final isWebManaged =
        _useIap && isActivePaidSub && lastPaymentMethod != 'iap';

    return PopScope(
      canPop: !widget.blocking,
      child: YakiGlassScaffold(
        body: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: BlocBuilder<MetadataCubit, MetadataState>(
                  bloc: metadataCubit,
                  builder: (context, metaState) {
                    final meta = metaState.metadataCache[pubkey];
                    final picture = meta?.picture ?? '';
                    final name =
                        (meta?.displayName.isNotEmpty == true
                            ? meta!.displayName
                            : meta?.name) ??
                        '';
                    final nip05 = yakiProAuthCubit.state.user?.nip05;
                    final email = nip05?.isActive == true
                        ? '${nip05!.name}@yakihonne.com'
                        : '';
                    return ReadableColumn(
                      child: PricingHeroHeader(
                        picture: picture,
                        name: name,
                        pubkey: pubkey,
                        isLn: _isLn,
                        blocking: widget.blocking,
                        email: email,
                        onChangeUser: widget.blocking
                            ? () => _confirmChangeUser(context)
                            : null,
                        // null hides the USD/Sats toggle — store controls pricing on IAP
                        onToggleLn: _useIap
                            ? null
                            : (v) => setState(() => _isLn = v),
                        onClose: widget.blocking
                            ? null
                            : () => Navigator.of(context).pop(),
                      ),
                    );
                  },
                ),
              ),
              if (isWebManaged)
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.fromLTRB(
                      kDefaultPadding,
                      kDefaultPadding,
                      kDefaultPadding,
                      0,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: kDefaultPadding,
                      vertical: kDefaultPadding * 0.75,
                    ),
                    decoration: BoxDecoration(
                      color: theme.primaryColor.withValues(alpha: 0.08),
                      border: Border.all(
                        color: theme.primaryColor.withValues(alpha: 0.3),
                      ),
                      borderRadius: BorderRadius.circular(kDefaultPadding / 2),
                    ),
                    child: Text(
                      context.t.pricing_web_managed,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.primaryColor,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              if (_plansLoading)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(kDefaultPadding * 2),
                    child: Center(
                      child: SpinKitCircle(color: theme.primaryColor),
                    ),
                  ),
                )
              else if (plans.isEmpty)
                SliverToBoxAdapter(child: PlansNotLoaded(onRetry: _retryPlans))
              else if (context.isTablet)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    kDefaultPadding,
                    kDefaultPadding,
                    kDefaultPadding,
                    0,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final itemWidth =
                            (constraints.maxWidth - kDefaultPadding / 2) / 2;
                        return Wrap(
                          spacing: kDefaultPadding / 2,
                          runSpacing: kDefaultPadding / 2,
                          children: [
                            for (final plan in plans)
                              SizedBox(
                                width: itemWidth,
                                child: PlanCard(
                                  plan: plan,
                                  isLn: _useIap ? false : _isLn,
                                  isPriceLoading: _pricesLoading,
                                  isCurrent:
                                      isActivePaidSub && userPlan == plan.plan,
                                  isUpgrade:
                                      isActivePaidSub &&
                                      plan.plan == 'premium' &&
                                      userPlan == 'basic',
                                  onCheckout: isWebManaged
                                      ? null
                                      : () => _checkout(plan),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
                )
              else ...[
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 500,
                    child: PageView.builder(
                      controller: _pageCtrl,
                      padEnds: false,
                      itemCount: plans.length,
                      itemBuilder: (context, i) {
                        final plan = plans[i];
                        return Padding(
                          padding: EdgeInsets.fromLTRB(
                            kDefaultPadding,
                            kDefaultPadding,
                            i == plans.length - 1 ? kDefaultPadding : 0,
                            kDefaultPadding / 2,
                          ),
                          child: PlanCard(
                            plan: plan,
                            isLn: _useIap ? false : _isLn,
                            isPriceLoading: _pricesLoading,
                            scrollable: true,
                            isCurrent: isActivePaidSub && userPlan == plan.plan,
                            isUpgrade:
                                isActivePaidSub &&
                                plan.plan == 'premium' &&
                                userPlan == 'basic',
                            onCheckout: isWebManaged
                                ? null
                                : () => _checkout(plan),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                if (plans.length > 1)
                  SliverToBoxAdapter(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < plans.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            height: 6,
                            width: i == _page ? 18 : 6,
                            decoration: BoxDecoration(
                              color: i == _page
                                  ? theme.primaryColor
                                  : theme.dividerColor,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],

              if (widget.blocking && StorePurchases.isSupported)
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.only(top: kDefaultPadding / 2),
                    child: RestorePurchasesButton(isPlain: true),
                  ),
                ),

              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    kDefaultPadding,
                    kDefaultPadding,
                    kDefaultPadding,
                    kDefaultPadding / 4,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (plans.isNotEmpty)
                        Text(
                          context.t.pricing_footer,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.highlightColor,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      const _PaywallLegalLinks(),
                      if (widget.blocking)
                        PlainTextButton(
                          label: context.t.deleteAccount.capitalizeFirst(),
                          onPressed: () => _confirmDeleteAccount(context),
                          color: Colors.red,
                          isSmall: true,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Terms of Use and Privacy Policy links, mandatory on any auto-renewable
/// subscription paywall (App Store guideline 3.1.2).
class _PaywallLegalLinks extends StatelessWidget {
  const _PaywallLegalLinks();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PlainTextButton(
          label: context.t.termsOfUse,
          onPressed: () => openWebPage(url: termsUrl, openInternal: false),
          color: theme.highlightColor,
          isSmall: true,
        ),
        Text(
          '·',
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.highlightColor,
          ),
        ),
        PlainTextButton(
          label: context.t.privacyPolicy,
          onPressed: () => openWebPage(url: privacyUrl, openInternal: false),
          color: theme.highlightColor,
          isSmall: true,
        ),
      ],
    );
  }
}
