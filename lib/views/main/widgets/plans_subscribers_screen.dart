import 'dart:async';

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../desktop/workspace/desktop_workspace_shell.dart';
import '../../../logic/community_sync_cubit/community_sync_cubit.dart';
import '../../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/theme/no_hover_theme.dart';
import '../../../utils/utils.dart';
import '../../communities/communities_tab.dart';
import '../../communities/community_page.dart';
import '../../communities/create_community_page.dart';
import '../../communities/widgets/sync/community_sync_sheet.dart';
import '../../pricing/pricing_screen.dart';
import '../../subscription/widgets/subscription_section.dart';
import '../../subscription/widgets/usage_section.dart';
import '../../plans/plans_screen.dart';
import '../../subscribers/subscribers_screen.dart';
import '../../widgets/fluid_glass_tab_bar.dart';
import '../home_screen.dart';

/// Shared home tab for Plans and Subscribers — an inline glass tab bar
/// switches between the two admin views.
class PlansSubscribersScreen extends StatefulWidget {
  const PlansSubscribersScreen({
    super.key,
    this.onActiveControllerChanged,
    this.communities,
  });

  /// Reports the active sub-view's scroll controller so the bottom bar can
  /// collapse on scroll.
  final ValueChanged<ScrollController>? onActiveControllerChanged;

  final CreatorCommunitiesCubit? communities;

  @override
  State<PlansSubscribersScreen> createState() => _PlansSubscribersScreenState();
}

class _PlansSubscribersScreenState extends State<PlansSubscribersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _plansController = ScrollController();
  final _subscribersController = ScrollController();
  final _subscriptionController = ScrollController();
  final _usageController = ScrollController();
  final _communitiesController = ScrollController();

  CreatorCommunitiesCubit? get _communities => widget.communities;
  bool _subscriptionLoaded = false;
  static const _kHomeIndex = 3;

  /// The list stays in reach next to the desktop pane, where a double click
  /// would open the same page twice.
  (Object, Route<void>)? _opened;

  int get _selected => _tabs.index;

  // Subscribers mounts on first visit and stays mounted — this also defers
  // its one-time onboarding tour until the user actually opens the tab.
  final _visited = <int>{0};

  @override
  void initState() {
    super.initState();
    // DesktopCommunitiesScope does this once the screen is really opened.
    if (!isDesktopPlatform) unawaited(_communities?.loadForPlans());
    _tabs = TabController(length: isDesktopPlatform ? 5 : 3, vsync: this)
      ..addListener(_onTabChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.onActiveControllerChanged?.call(_plansController);
    });
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    _plansController.dispose();
    _subscribersController.dispose();
    _subscriptionController.dispose();
    _usageController.dispose();
    _communitiesController.dispose();
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabs.indexIsChanging) return;
    _visited.add(_selected);
    if (_selected == 2) unawaited(_communities?.loadOnce());
    if (isDesktopPlatform && _selected >= 3 && !_subscriptionLoaded) {
      _subscriptionLoaded = true;
      subscriptionCubit.loadViewData();
    }
    setState(() {});
    final controllers = [
      _plansController,
      _subscribersController,
      _communitiesController,
      if (isDesktopPlatform) ...[_subscriptionController, _usageController],
    ];
    widget.onActiveControllerChanged?.call(controllers[_selected]);
  }

  Widget _desktopSubscriptionSection({
    required bool usage,
    required double topInset,
    required double bottomInset,
  }) {
    return SingleChildScrollView(
      controller: usage ? _usageController : _subscriptionController,
      padding: EdgeInsets.only(top: topInset, bottom: bottomInset),
      child: ReadableColumn(
        child: usage
            ? UsageSection(onUpgrade: _openPricing)
            : SubscriptionSection(onUpgrade: _openPricing),
      ),
    );
  }

  void _createCommunity(CreatorCommunitiesCubit communities) => _openOnce(
    CreateCommunityPage,
    () => CreateCommunityPage.route(
      communities,
      onOpenPlans: () {
        if (!mounted) return;
        // The rail can have led to another screen meanwhile.
        if (isDesktopPlatform) HomeNav.maybeOf(context)?.goTo(_kHomeIndex);
        _tabs.animateTo(0);
      },
    ),
  );

  void _openOnce(Object page, Route<void> Function() route) {
    if (_opened case (
      final opened,
      final current,
    ) when opened == page && current.isCurrent) {
      return;
    }
    final next = route();
    _opened = (page, next);
    DesktopPaneNavigation.push(context, next);
  }

  void _openPricing() {
    DesktopPaneNavigation.push(context, PricingScreen.route());
  }

  @override
  Widget build(BuildContext context) {
    final insets = HomeNav.maybeOf(context);
    final topInset = insets?.topInset ?? 0;
    final barTop = topInset;
    final contentTopInset = barTop + kDefaultPadding * 3;

    return Stack(
      children: [
        Positioned.fill(
          child: IndexedStack(
            index: _selected,
            children: [
              PlansScreen(
                scrollController: _plansController,
                topInsetOverride: contentTopInset,
                communities: _communities,
              ),
              if (_visited.contains(1))
                SubscribersScreen(
                  scrollController: _subscribersController,
                  topInsetOverride: contentTopInset,
                )
              else
                const SizedBox.shrink(),
              if (_communities case final communities?)
                CommunitiesTab(
                  cubit: communities,
                  scrollController: _communitiesController,
                  topInset: contentTopInset,
                  bottomInset: insets?.bottomInset ?? kDefaultPadding * 2,
                  onCreate: () => _createCommunity(communities),
                  onOpen: (community) => _openOnce(
                    community.groupId,
                    () => CommunityPage.route(community, communities),
                  ),
                  onReview: (community) => unawaited(
                    showCommunitySyncSheet(
                      context,
                      communities,
                      community,
                      CommunityTask.sync,
                    ),
                  ),
                ),
              if (isDesktopPlatform) ...[
                _visited.contains(3)
                    ? _desktopSubscriptionSection(
                        usage: false,
                        topInset: contentTopInset,
                        bottomInset: insets?.bottomInset ?? kDefaultPadding * 2,
                      )
                    : const SizedBox.shrink(),
                _visited.contains(4)
                    ? _desktopSubscriptionSection(
                        usage: true,
                        topInset: contentTopInset,
                        bottomInset: insets?.bottomInset ?? kDefaultPadding * 2,
                      )
                    : const SizedBox.shrink(),
              ],
            ],
          ),
        ),
        Positioned(
          top: barTop,
          left: kDefaultPadding,
          right: kDefaultPadding,
          child: Align(
            // Keep the two-tab pill aligned with the centered content column
            // below instead of stretching edge-to-edge on tablets.
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: isDesktopPlatform
                  ? Material(
                      color: Colors.transparent,
                      child: TabBar(
                        controller: _tabs,
                        isScrollable: true,
                        tabAlignment: TabAlignment.start,
                        dividerColor: Colors.transparent,
                        overlayColor: noHoverOverlay(
                          Theme.of(context).colorScheme.onSurface,
                        ),
                        labelColor: Theme.of(context).primaryColorDark,
                        unselectedLabelColor: Theme.of(context).hintColor,
                        indicatorColor: Theme.of(context).primaryColor,
                        tabs: [
                          Tab(text: context.t.plans_tab),
                          Tab(text: context.t.manage_subs_tab),
                          Tab(text: context.t.cm_tab),
                          Tab(text: context.t.sub_subscription_tab),
                          Tab(text: context.t.sub_usage_tab),
                        ],
                      ),
                    )
                  : FluidGlassTabBar(
                      tabs: [
                        GlassTab(label: context.t.plans_tab),
                        GlassTab(label: context.t.manage_subs_tab),
                        GlassTab(label: context.t.cm_tab),
                      ],
                      controller: _tabs,
                      floating: true,
                    ),
            ),
          ),
        ),
      ],
    );
  }
}
