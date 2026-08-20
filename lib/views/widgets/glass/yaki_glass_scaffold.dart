import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../utils/constants.dart';

/// Top inset a [YakiGlassScaffold] body needs so its first item clears the
/// glass app bar.
///
/// `GlassScaffold` runs `extendBody: true` by default — the whole point is
/// that content passes *behind* the transparent bar so the top edge fade
/// reads — so nothing is reserved above the body. Add this to the **scroll
/// view's own `padding`** (never to a `Padding` around it): inside the scroll
/// view the first item clears the bar and later items still travel under it.
///
/// Uses [kToolbarHeight] because that is [YakiGlassNavAppBar]'s default
/// toolbar height.
double yakiGlassScaffoldTopInset(BuildContext context) =>
    MediaQuery.paddingOf(context).top + kToolbarHeight + kDefaultPadding / 2;

/// App-wide default wrapper over the package's [GlassScaffold].
///
/// Pins the background to the theme's scaffold colour (so edge-fade fallbacks
/// use the right tint in dark mode) while keeping the iOS-style transparent
/// bar defaults. Use it exactly like `Scaffold`:
///
/// ```dart
/// YakiGlassScaffold(
///   appBar: GlassNavAppBar(title: 'Curation'),
///   body: CustomScrollView(slivers: [...]),
/// )
/// ```
class YakiGlassScaffold extends StatelessWidget {
  const YakiGlassScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.bottomBar,
    this.bodyOverlays,
    this.settings,
    this.statusBarStyle = GlassStatusBarStyle.none,
    this.edgeToEdge = false,
    this.extendBody = true,
    this.appBarHeight = 44.0,
    this.bottomBarHeight,
    this.backgroundColor,
    this.enableBackgroundSampling = false,
    this.edgeFade = true,
    this.topEdgeFade,
    this.bottomEdgeFade,
    this.resizeToAvoidBottomInset,
  });

  final Widget body;

  /// Typically a [GlassAppBar] (see [GlassNavAppBar]). Anything works.
  final Widget? appBar;

  /// Typically a [GlassTabBar.bottom] or floating pill bar.
  final Widget? bottomBar;

  /// Floating elements rendered above the body but below the bars.
  final List<Widget>? bodyOverlays;

  /// Glass layer settings for the page's rendering context.
  final LiquidGlassSettings? settings;

  /// Status bar icon style.
  final GlassStatusBarStyle statusBarStyle;

  /// Whether to render edge-to-edge.
  final bool edgeToEdge;

  /// Whether the body extends behind the bars. Set `false` when the body
  /// manages its own layout (chat, full-screen forms, editors).
  final bool extendBody;

  /// Preferred app bar height used for padding calculations.
  final double appBarHeight;

  /// Height of [bottomBar]; defaults to 60.0 when a bar is present.
  final double? bottomBarHeight;

  /// Solid background colour. Defaults to the theme scaffold colour so the
  /// glass page and edge-fade fallback always match the theme.
  final Color? backgroundColor;

  /// Whether the solid background should be captured as a GPU texture for
  /// glass colour absorption.
  ///
  /// Defaults to `false`: every scaffold in the app uses a solid theme
  /// colour, so the captured texture is just that colour — which the edge
  /// fade already paints from [backgroundColor]. Keeping it off also avoids
  /// the package's [GlassScrollEdgeEffect] caching the texture from the
  /// first build and painting stale edge-fade colours after a theme switch.
  final bool enableBackgroundSampling;

  /// Master toggle for content edge fading around the bars.
  final bool edgeFade;

  /// Per-edge fade overrides, following [edgeFade] when null.
  final bool? topEdgeFade;
  final bool? bottomEdgeFade;

  /// Whether the body resizes when the keyboard appears.
  final bool? resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    return GlassScaffold(
      backgroundColor:
          backgroundColor ?? Theme.of(context).scaffoldBackgroundColor,
      enableBackgroundSampling: enableBackgroundSampling,
      appBar: appBar,
      appBarHeight: appBarHeight,
      bottomBar: bottomBar,
      bottomBarHeight: bottomBarHeight,
      bodyOverlays: bodyOverlays,
      settings: settings,
      statusBarStyle: statusBarStyle,
      edgeToEdge: edgeToEdge,
      extendBody: extendBody,
      edgeFade: edgeFade,
      topEdgeFade: topEdgeFade,
      bottomEdgeFade: bottomEdgeFade,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: body,
    );
  }
}
