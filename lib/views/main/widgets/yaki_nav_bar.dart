// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:ui';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../utils/theme/glass_settings.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../write_article/article_editor_screen.dart';
import '../../write_note/note_editor_screen.dart';

/// Width of the create-content picker bubble. The bubble is right-aligned over
/// the "+" compose pill instead of spanning the whole screen.
const _kPickerWidth = kDefaultPadding * 9;

/// Floating glass bottom navigation bar — the mobile-app
/// `LiquidGlassBottomNavigationBar` structure.
///
/// A glass tab pill for the top-level views plus a "+" compose pill that opens
/// the create-content picker (note / article bubble). Following
/// [scrollController]'s direction, the bar collapses to its search height on
/// scroll down and expands back on scroll up.
class YakiProNavBar extends StatefulWidget {
  const YakiProNavBar({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
    this.scrollController,
  });

  final int currentIndex;
  final ValueChanged<int> onTabSelected;

  /// The active tab's scroll controller, as a listenable so tab switches (and
  /// the Plans/Subscribers sub-tab switches) retarget collapse. Pass null to
  /// keep the bar pinned expanded.
  final ValueListenable<ScrollController?>? scrollController;

  @override
  State<YakiProNavBar> createState() => _YakiProNavBarState();
}

class _YakiProNavBarState extends State<YakiProNavBar> {
  // Collapse follows scroll *direction*, not absolute offset: scrolling down
  // collapses, scrolling up expands anywhere in the list.
  static const _scrollDeltaThreshold = 12.0;

  bool _isMini = false;
  ScrollController? _currentController;
  double? _lastScrollPixels;

  OverlayEntry? _overlayEntry;

  // Anchors the "+" compose pill measurements for the content-type picker.
  final GlobalKey _barKey = GlobalKey();

  @override
  void dispose() {
    _currentController?.removeListener(_onScroll);
    _overlayEntry?.remove();
    super.dispose();
  }

  void _setMini(bool mini) {
    if (mini == _isMini || !mounted) return;
    setState(() => _isMini = mini);
  }

  void _onScroll() {
    final controller = _currentController;
    if (controller == null || !controller.hasClients) return;

    final position = controller.position;
    final pixels = position.pixels;
    final previous = _lastScrollPixels;
    _lastScrollPixels = pixels;

    // Ignore the rubber-band overscroll at either end.
    if (previous == null || position.outOfRange) return;

    final delta = pixels - previous;
    if (delta >= _scrollDeltaThreshold) {
      _setMini(true);
    } else if (delta <= -_scrollDeltaThreshold) {
      _setMini(false);
    }
  }

  void _syncController(ScrollController? controller) {
    if (controller == _currentController) return;
    _currentController?.removeListener(_onScroll);
    _currentController = controller;
    _lastScrollPixels = null;
    controller?.addListener(_onScroll);
    // New tab starts expanded (a sub-tab switch in the Plans/Subscribers view
    // also lands here). Deltas are rebaselined against the incoming tab's own
    // position after it lays out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _setMini(false);
      if (controller != null && controller.hasClients) {
        _lastScrollPixels = controller.position.pixels;
      }
    });
  }

  void _openPicker() {
    final size = MediaQuery.sizeOf(context);
    const barHeight = kBottomNavigationBarHeight + kDefaultPadding / 2;
    // Collapsed the compose pill shrinks to the search bar height.
    final pillSize = _isMini ? kBottomNavigationBarHeight : barHeight;

    final barBox = _barKey.currentContext!.findRenderObject()! as RenderBox;
    // The pill floats `kDefaultPadding` (package `verticalPadding`) above the
    // bar's bottom edge; park the bubble's tip just above it.
    final pillTopY =
        barBox.localToGlobal(Offset(0, barBox.size.height)).dy -
        kDefaultPadding -
        pillSize;
    final bottomOffset = size.height - pillTopY + kDefaultPadding / 2;

    // The compose pill is the trailing element: its center sits half its own
    // width in from the bar's right edge (after the horizontal padding). The
    // bubble is right-aligned, so its center sits one width in from the
    // screen's right edge (after the horizontal margin).
    final pillCenterX = barBox
        .localToGlobal(
          Offset(barBox.size.width - kDefaultPadding - pillSize / 2, 0),
        )
        .dx;
    // The bubble is right-aligned to the "+" pill itself (the bar can be
    // width-constrained and centered on tablets), not to the screen edge. On
    // phones the bar spans the screen, so this reduces to the original
    // `right: kDefaultPadding` anchoring and keeps mobile pixel-identical.
    final pillRightX = barBox
        .localToGlobal(Offset(barBox.size.width - kDefaultPadding, 0))
        .dx;
    final bubbleRight = (size.width - pillRightX).clamp(
      0.0,
      size.width - _kPickerWidth,
    );
    final bubbleCenterX = size.width - bubbleRight - _kPickerWidth / 2;
    final tipOffset = pillCenterX - bubbleCenterX;

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _PickerOverlay(
        parentContext: context,
        bottomOffset: bottomOffset,
        bubbleRight: bubbleRight,
        tipOffset: tipOffset,
        onDismissed: () {
          entry.remove();
          _overlayEntry = null;
        },
      ),
    );
    _overlayEntry = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
  }

  @override
  Widget build(BuildContext context) {
    final scroll = widget.scrollController;
    if (scroll == null) {
      _syncController(null);
      return _buildBar(context);
    }
    return ValueListenableBuilder<ScrollController?>(
      valueListenable: scroll,
      builder: (context, controller, _) {
        _syncController(controller);
        return _buildBar(context);
      },
    );
  }

  Widget _buildBar(BuildContext context) {
    final tabs = [
      GlassTab(icon: const AppIcon(FeatureIcons.analytics)),
      GlassTab(icon: const AppIcon(FeatureIcons.article)),
      GlassTab(icon: const AppIcon(FeatureIcons.media)),
      GlassTab(icon: const AppIcon(FeatureIcons.card)),
    ];

    return GlassTabBar.searchable(
      key: _barKey,
      selectedIndex: widget.currentIndex,
      onTabSelected: (i) {
        // New tab starts expanded; the incoming controller's baseline is set
        // by _syncController's post-frame callback.
        _setMini(false);
        widget.onTabSelected(i);
      },
      // The pill morphs to its search height when scrolled down; the "+" pill
      // stays visible as the compose action.
      isSearchActive: _isMini,
      barHeight: kBottomNavigationBarHeight + kDefaultPadding / 2,
      searchBarHeight: kBottomNavigationBarHeight,
      scrollController: _currentController,
      settings: GlassSettings.bottomBar(context),
      iconSize: 25,
      labelFontSize: 11,
      tabs: tabs,
      searchConfig: GlassSearchBarConfig(
        // Never grow into a text field — this pill is the "+" compose button.
        expandWhenActive: false,
        showsCancelButton: false,
        collapsedTabWidth: kBottomNavigationBarHeight,
        searchIcon: const AppIcon(FeatureIcons.add, size: 25),
        onSearchToggle: (isComposeTap) {
          HapticFeedback.mediumImpact();
          if (isComposeTap) {
            _openPicker();
            return;
          }
          // Tapping the collapsed tab pill only expands the bar back.
          _setMini(false);
        },
        collapsedLogoBuilder: (context) =>
            Center(child: tabs[widget.currentIndex].icon),
      ),
    );
  }
}

// Full-screen overlay entry: dims the background and animates the bubble
// in from the + button's position with a bounce.
class _PickerOverlay extends StatefulWidget {
  const _PickerOverlay({
    required this.parentContext,
    required this.bottomOffset,
    required this.bubbleRight,
    required this.tipOffset,
    required this.onDismissed,
  });

  final BuildContext parentContext;
  final double bottomOffset;

  /// Offset of the bubble's right edge from the screen's right edge, so the
  /// bubble sits directly over the "+" pill even when the bar is centered.
  final double bubbleRight;

  /// Horizontal shift of the bubble's pointer from the bubble's center, so it
  /// can aim at the "+" pill instead of dead-center.
  final double tipOffset;
  final VoidCallback onDismissed;

  @override
  State<_PickerOverlay> createState() => _PickerOverlayState();
}

class _PickerOverlayState extends State<_PickerOverlay>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    reverseDuration: const Duration(milliseconds: 180),
  )..forward();

  late final _scale = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeIn,
  );
  late final _fade = CurvedAnimation(
    parent: _controller,
    curve: const Interval(0, 0.4, curve: Curves.easeOut),
    reverseCurve: Curves.easeIn,
  );

  void _dismiss() => _controller.reverse().whenComplete(widget.onDismissed);

  // Alignment matching the bubble's pointer position (bottom edge, shifted
  // horizontally by tipOffset) so the bubble visibly grows from the "+" pill.
  Alignment _growFrom(double bubbleWidth) {
    final x = bubbleWidth <= 0
        ? 0.0
        : (2 * widget.tipOffset / bubbleWidth).clamp(-1.0, 1.0);
    return Alignment(x, 1.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: FadeTransition(
            opacity: _fade,
            child: GestureDetector(
              onTap: _dismiss,
              behavior: HitTestBehavior.opaque,
              child: Container(
                color: (themeCubit.isDark ? kBlack : Colors.white).withValues(
                  alpha: 0.4,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          right: widget.bubbleRight,
          width: _kPickerWidth,
          bottom: widget.bottomOffset,
          child: GestureDetector(
            // Prevent taps on the picker itself from dismissing.
            onTap: () {},
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                // Grow out of the "+" pill instead of the bubble's center: the
                // anchor tracks the pointer (bottom, shifted by tipOffset).
                alignment: _growFrom(_kPickerWidth),
                child: _ContentTypePicker(
                  parentContext: widget.parentContext,
                  tipOffset: widget.tipOffset,
                  onDismiss: _dismiss,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ContentTypePicker extends StatelessWidget {
  const _ContentTypePicker({
    required this.parentContext,
    required this.tipOffset,
    required this.onDismiss,
  });

  final BuildContext parentContext;
  final double tipOffset;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        FeatureIcons.note,
        context.t.write_picker_note_title,
        () {
          onDismiss();
          Navigator.of(
            parentContext,
          ).push(MaterialPageRoute(builder: (_) => const NoteEditorScreen()));
        },
      ),
      (
        FeatureIcons.article,
        context.t.write_picker_article_title,
        () {
          onDismiss();
          Navigator.of(parentContext).push(ArticleEditorScreen.route());
        },
      ),
    ];

    const vTipWidth = 24.0;
    const vTipHeight = 10.0;
    const radius = kDefaultPadding * 1.5;

    return ClipPath(
      clipper: _BubbleClipper(
        radius: radius,
        vTipWidth: vTipWidth,
        vTipHeight: vTipHeight,
        tipOffset: tipOffset,
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: CustomPaint(
          painter: _BubblePainter(
            fillColor: Theme.of(
              context,
            ).scaffoldBackgroundColor.withValues(alpha: 0.55),
            borderColor: Theme.of(context).dividerColor,
            radius: radius,
            vTipWidth: vTipWidth,
            vTipHeight: vTipHeight,
            tipOffset: tipOffset,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              kDefaultPadding,
              kDefaultPadding,
              kDefaultPadding,
              kDefaultPadding + vTipHeight,
            ),
            child: IntrinsicHeight(
              child: Row(
                spacing: kDefaultPadding / 4,
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0)
                      VerticalDivider(
                        width: 1,
                        thickness: 1,
                        indent: kDefaultPadding / 3,
                        endIndent: kDefaultPadding / 3,
                        color: Theme.of(context).dividerColor,
                      ),
                    Builder(
                      builder: (context) {
                        final (icon, title, onTap) = items[i];
                        return _item(onTap, icon, context, title);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Expanded _item(
    Null Function() onTap,
    IconData icon,
    BuildContext context,
    String title,
  ) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.translucent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: kDefaultPadding / 2,
          children: [
            AppIcon(icon, size: 25, color: Theme.of(context).primaryColorDark),
            Text(
              title,
              style: Theme.of(context).textTheme.labelLarge!.copyWith(
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Clips the widget into a rounded rect with a V-tip at the bottom.
class _BubbleClipper extends CustomClipper<Path> {
  const _BubbleClipper({
    required this.radius,
    required this.vTipWidth,
    required this.vTipHeight,
    required this.tipOffset,
  });

  final double radius;
  final double vTipWidth;
  final double vTipHeight;
  final double tipOffset;

  @override
  Path getClip(Size size) =>
      _buildPath(size, radius, vTipWidth, vTipHeight, tipOffset);

  @override
  bool shouldReclip(_BubbleClipper old) =>
      old.radius != radius ||
      old.vTipWidth != vTipWidth ||
      old.vTipHeight != vTipHeight ||
      old.tipOffset != tipOffset;
}

// Fills and strokes the same bubble shape so the border matches the clip.
class _BubblePainter extends CustomPainter {
  const _BubblePainter({
    required this.fillColor,
    required this.borderColor,
    required this.radius,
    required this.vTipWidth,
    required this.vTipHeight,
    required this.tipOffset,
  });

  final Color fillColor;
  final Color borderColor;
  final double radius;
  final double vTipWidth;
  final double vTipHeight;
  final double tipOffset;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildPath(size, radius, vTipWidth, vTipHeight, tipOffset);

    canvas.drawPath(path, Paint()..color = fillColor);
    canvas.drawPath(
      path,
      Paint()
        ..color = borderColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.fillColor != fillColor ||
      old.borderColor != borderColor ||
      old.radius != radius ||
      old.vTipWidth != vTipWidth ||
      old.vTipHeight != vTipHeight ||
      old.tipOffset != tipOffset;
}

// Shared path: rounded rect with a downward V-tip at the bottom. The tip sides
// are quadratic beziers that leave the bottom edge horizontally, so the V flows
// out of the heavily rounded body instead of cutting sharp lines into it.
Path _buildPath(
  Size size,
  double radius,
  double vTipWidth,
  double vTipHeight,
  double tipOffset,
) {
  final cx = size.width / 2 + tipOffset;
  final bodyBottom = size.height - vTipHeight;

  return Path()
    ..moveTo(radius, 0)
    ..lineTo(size.width - radius, 0)
    ..arcToPoint(Offset(size.width, radius), radius: Radius.circular(radius))
    ..lineTo(size.width, bodyBottom - radius)
    ..arcToPoint(
      Offset(size.width - radius, bodyBottom),
      radius: Radius.circular(radius),
    )
    ..lineTo(cx + vTipWidth / 2, bodyBottom)
    ..quadraticBezierTo(cx, bodyBottom, cx, size.height)
    ..quadraticBezierTo(cx, bodyBottom, cx - vTipWidth / 2, bodyBottom)
    ..lineTo(radius, bodyBottom)
    ..arcToPoint(
      Offset(0, bodyBottom - radius),
      radius: Radius.circular(radius),
    )
    ..lineTo(0, radius)
    ..arcToPoint(Offset(radius, 0), radius: Radius.circular(radius))
    ..close();
}
