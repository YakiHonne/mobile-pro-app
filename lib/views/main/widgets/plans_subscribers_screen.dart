import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../utils/utils.dart';
import '../../plans/plans_screen.dart';
import '../../subscribers/subscribers_screen.dart';
import '../../widgets/fluid_glass_tab_bar.dart';
import '../home_screen.dart';

/// Shared home tab for Plans and Subscribers — an inline glass tab bar
/// switches between the two admin views.
class PlansSubscribersScreen extends StatefulWidget {
  const PlansSubscribersScreen({super.key, this.onActiveControllerChanged});

  /// Reports the active sub-view's scroll controller so the bottom bar can
  /// collapse on scroll.
  final ValueChanged<ScrollController>? onActiveControllerChanged;

  @override
  State<PlansSubscribersScreen> createState() => _PlansSubscribersScreenState();
}

class _PlansSubscribersScreenState extends State<PlansSubscribersScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  final _plansController = ScrollController();
  final _subscribersController = ScrollController();

  int get _selected => _tabs.index;

  // Subscribers mounts on first visit and stays mounted — this also defers
  // its one-time onboarding tour until the user actually opens the tab.
  final _visited = <int>{0};

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this)..addListener(_onTabChanged);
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
    super.dispose();
  }

  void _onTabChanged() {
    if (_tabs.indexIsChanging) return;
    setState(() => _visited.add(_selected));
    widget.onActiveControllerChanged?.call(
      _selected == 0 ? _plansController : _subscribersController,
    );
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
              ),
              if (_visited.contains(1))
                SubscribersScreen(
                  scrollController: _subscribersController,
                  topInsetOverride: contentTopInset,
                )
              else
                const SizedBox.shrink(),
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
              child: FluidGlassTabBar(
                tabs: [
                  GlassTab(label: context.t.plans_tab),
                  GlassTab(label: context.t.manage_subs_tab),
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
