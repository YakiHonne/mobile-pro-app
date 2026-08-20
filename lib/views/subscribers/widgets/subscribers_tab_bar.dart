import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../utils/utils.dart';
import '../../widgets/fluid_glass_tab_bar.dart';

class SubscribersTabBar extends StatelessWidget {
  const SubscribersTabBar({super.key, required this.tabs});
  final TabController tabs;

  @override
  Widget build(BuildContext context) {
    final labels = [
      context.t.subs_tab_delegated,
      context.t.subs_tab_direct,
      context.t.subs_tab_payments,
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kDefaultPadding,
        kDefaultPadding,
        kDefaultPadding,
        0,
      ),
      child: FluidGlassTabBar(
        tabs: labels.map((label) => GlassTab(label: label)).toList(),
        controller: tabs,
      ),
    );
  }
}
