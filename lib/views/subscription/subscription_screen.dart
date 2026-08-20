// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../utils/theme/glass_settings.dart';
import '../../utils/utils.dart';
import '../pricing/pricing_screen.dart';
import '../widgets/fluid_glass_tab_bar.dart';
import '../widgets/glass/yaki_glass_icon_button.dart';
import '../widgets/glass/yaki_glass_scaffold.dart';
import 'widgets/subscription_section.dart';
import 'widgets/usage_section.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  static Route<void> route() {
    return MaterialPageRoute(
      builder: (context) => YakiGlassScaffold(
        appBar: const _SubscriptionAppBar(),
        body: const SubscriptionScreen(),
      ),
    );
  }

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    subscriptionCubit.loadViewData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _goToPlans() {
    Navigator.of(context).push(PricingScreen.route());
  }

  @override
  Widget build(BuildContext context) {
    final topInset = yakiGlassScaffoldTopInset(context);

    final tabBar = FluidGlassTabBar(
      tabs: [
        GlassTab(label: context.t.sub_subscription_tab),
        GlassTab(label: context.t.sub_usage_tab),
      ],
      controller: _tabController,
      floating: true,
    );

    return Stack(
      children: [
        Positioned.fill(
          child: TabBarView(
            controller: _tabController,
            children: [
              SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  0,
                  topInset + FluidGlassTabBar.kFloatingBarHeight,
                  0,
                  kDefaultPadding * 2,
                ),
                child: ReadableColumn(
                  child: SubscriptionSection(onUpgrade: _goToPlans),
                ),
              ),
              SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  0,
                  topInset + FluidGlassTabBar.kFloatingBarHeight,
                  0,
                  kDefaultPadding * 2,
                ),
                child: ReadableColumn(
                  child: UsageSection(onUpgrade: _goToPlans),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: topInset,
          left: kDefaultPadding,
          right: kDefaultPadding,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: tabBar,
            ),
          ),
        ),
      ],
    );
  }
}

class _SubscriptionAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const _SubscriptionAppBar();

  static const _toolbarHeight = kToolbarHeight;

  @override
  Size get preferredSize => const Size.fromHeight(_toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return GlassAppBar(
      toolbarHeight: _toolbarHeight,
      buttonSettings: GlassSettings.innerAppBar(context),
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding / 1.5),
      leading: Padding(
        padding: const EdgeInsets.only(right: kDefaultPadding / 1.5),
        child: YakiGlassIconButton(
          icon: LucideIcons.chevronLeft,
          settings: GlassSettings.innerAppBar(context),
          onTap: () => Navigator.of(context).pop(),
        ),
      ),
      title: Text(
        context.t.subscription,
        textAlign: TextAlign.center,
        style: theme.textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w700,
        ),
      ),
      actions: const [SizedBox(width: 40)],
    );
  }
}
