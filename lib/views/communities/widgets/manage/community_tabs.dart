import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../widgets/fluid_glass_tab_bar.dart';

/// Scrolls sideways when the labels do not fit, instead of cutting them off.
class CommunityTabs extends StatelessWidget {
  const CommunityTabs({
    super.key,
    required this.controller,
    required this.labels,
  });

  static const double _labelPadding = 8;
  static const double _barInset = 40;

  final TabController controller;
  final List<String> labels;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final needed = _neededWidth(context);
      final bar = FluidGlassTabBar(
        floating: true,
        controller: controller,
        tabs: [for (final label in labels) GlassTab(label: label)],
      );
      return needed <= constraints.maxWidth
          ? bar
          : _ScrollingTabs(controller: controller, width: needed, child: bar);
    },
  );

  double _neededWidth(BuildContext context) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    final style = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600);
    var widest = 0.0;
    for (final label in labels) {
      painter
        ..text = TextSpan(text: label, style: style)
        ..layout();
      widest = math.max(widest, painter.width);
    }
    painter.dispose();
    return (widest + _labelPadding) * labels.length + _barInset;
  }
}

class _ScrollingTabs extends StatefulWidget {
  const _ScrollingTabs({
    required this.controller,
    required this.width,
    required this.child,
  });

  final TabController controller;
  final double width;
  final Widget child;

  @override
  State<_ScrollingTabs> createState() => _ScrollingTabsState();
}

class _ScrollingTabsState extends State<_ScrollingTabs> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_showSelected);
    WidgetsBinding.instance.addPostFrameCallback((_) => _showSelected());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_showSelected);
    _scroll.dispose();
    super.dispose();
  }

  void _showSelected() {
    if (!mounted || !_scroll.hasClients) return;
    final position = _scroll.position;
    final target =
        position.maxScrollExtent *
        widget.controller.index /
        (widget.controller.length - 1);
    if (target == position.pixels) return;
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    child: SizedBox(width: widget.width, child: widget.child),
  );
}
