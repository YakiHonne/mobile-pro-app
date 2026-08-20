import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../utils/theme/glass_settings.dart';

/// Glass tab bar used in fluid mode, driven by a [TabController].
///
/// [floating] picks `GlassTabBar.bottom` (the DM view's floating pill) over
/// `GlassTabBar.inline` (in-page switcher). [segmented] picks
/// `GlassSegmentedControl` instead — reserved for 2–3 peer options that fit
/// without scrolling, not for tab bars over feeds.
class FluidGlassTabBar extends StatelessWidget {
  /// On-screen height of the floating pill: [barHeight] plus the two 20px
  /// vertical paddings `GlassTabBar.bottom` applies around the bar content.
  /// Callers overlay the pill with a `Stack` and pad content by this much.
  static const double kFloatingBarHeight = 80;

  const FluidGlassTabBar({
    super.key,
    required this.tabs,
    this.controller,
    this.onTap,
    this.floating = false,
    this.segmented = false,
    this.barHeight = 40,
  });

  final List<GlassTab> tabs;

  /// Defaults to the ambient [DefaultTabController].
  final TabController? controller;

  /// Extra side effect on selection, on top of moving the controller.
  final ValueChanged<int>? onTap;

  final bool floating;
  final bool segmented;
  final double barHeight;

  @override
  Widget build(BuildContext context) {
    final tabController = controller ?? DefaultTabController.of(context);

    // GlassTabBar is index-driven, so it has to be rebuilt when the controller
    // moves — including swipes on the TabBarView.
    return AnimatedBuilder(
      animation: tabController.animation ?? tabController,
      builder: (context, _) {
        void select(int index) {
          tabController.animateTo(index);
          onTap?.call(index);
        }

        final theme = Theme.of(context);

        if (segmented) {
          return GlassSegmentedControl(
            height: barHeight,
            settings: GlassSettings.segmentedControl(context),
            selectedIndex: tabController.index,
            onSegmentSelected: select,
            selectedTextStyle: theme.textTheme.labelMedium!.copyWith(
              color: theme.primaryColorDark,
              fontWeight: FontWeight.w600,
            ),
            unselectedTextStyle: theme.textTheme.labelMedium!.copyWith(
              color: theme.highlightColor,
            ),
            segments: tabs
                .map((t) => GlassSegment(icon: t.icon, label: t.label))
                .toList(),
          );
        }

        return floating
            ? GlassTabBar.bottom(
                barHeight: barHeight,
                settings: GlassSettings.floatingTabBar(context),
                selectedIndex: tabController.index,
                onTabSelected: select,
                selectedIconColor: theme.primaryColorDark,
                unselectedIconColor: theme.highlightColor,
                unselectedLabelStyle: theme.textTheme.labelMedium!.copyWith(
                  fontWeight: FontWeight.w500,
                ),
                tabs: tabs,
              )
            : GlassTabBar.inline(
                barHeight: barHeight,
                settings: GlassSettings.inlineTabBar(context),
                selectedIndex: tabController.index,
                onTabSelected: select,
                selectedIconColor: theme.primaryColorDark,
                unselectedIconColor: theme.highlightColor,
                unselectedLabelStyle: theme.textTheme.labelMedium!.copyWith(
                  fontWeight: FontWeight.w500,
                ),
                tabs: tabs,
              );
      },
    );
  }
}
