import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../common/responsive.dart';
import '../../i18n/translations/translations.g.dart';

/// Opens a page in the workspace side navigator while keeping its stack intact.
class DesktopPaneController {
  Future<dynamic> Function(Route<dynamic>)? _push;
  bool Function()? _isInUse;

  /// Whether a page is open in the side pane, or a dialog in either pane.
  bool get isInUse => _isInUse?.call() ?? false;

  Future<T?> push<T extends Object?>(Route<T> route) async =>
      await _push?.call(route) as T?;
}

class DesktopPaneNavigation extends InheritedWidget {
  const DesktopPaneNavigation({
    super.key,
    required this.controller,
    required super.child,
  });
  final DesktopPaneController controller;

  static Future<T?> push<T extends Object?>(
    BuildContext context,
    Route<T> route,
  ) {
    final scope = context
        .dependOnInheritedWidgetOfExactType<DesktopPaneNavigation>();
    return scope == null
        ? Navigator.of(context).push(route)
        : scope.controller.push(route);
  }

  @override
  bool updateShouldNotify(DesktopPaneNavigation oldWidget) =>
      controller != oldWidget.controller;
}

/// An isolated workspace frame. Pane content and navigation are injected so the
/// shell can be tested without accounts, networking or production routing.
class DesktopWorkspaceShell extends StatefulWidget {
  const DesktopWorkspaceShell({
    super.key,
    required this.mainBuilder,
    required this.companionBuilder,
    this.railBuilder,
    this.railFooterBuilder,
    this.paneController,
    this.onMainBack,
    this.onMainDismissTransient,
    this.canHandleMainBack,
  });

  final WidgetBuilder mainBuilder;
  final WidgetBuilder companionBuilder;
  final WidgetBuilder? railBuilder;
  final Widget Function(BuildContext, bool)? railFooterBuilder;
  final DesktopPaneController? paneController;
  final Future<bool> Function()? onMainBack;
  final Future<bool> Function()? onMainDismissTransient;
  final bool Function()? canHandleMainBack;

  @override
  State<DesktopWorkspaceShell> createState() => _DesktopWorkspaceShellState();
}

class _DesktopWorkspaceShellState extends State<DesktopWorkspaceShell>
    with WidgetsBindingObserver {
  final _mainKey = GlobalKey<NavigatorState>();
  final _companionKey = GlobalKey<NavigatorState>();
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  late final _mainRoutes = DesktopPaneRouteObserver(onChanged: _routesChanged);
  late final _companionRoutes = DesktopPaneRouteObserver(
    onChanged: _routesChanged,
  );
  final _guideFocus = FocusNode();
  FocusNode? _overlayInvoker;
  bool _companionOpen = false;
  bool _companionFocused = false;
  bool _wide = false;
  double _requestedWidth = 520;
  double? _requestedFraction;
  double _splitAvailable = 0;
  bool _changedWidth = false;
  SharedPreferences? _preferences;
  final _dividerFocus = FocusNode();
  static const _widthKey = 'desktop_workspace_companion_width';
  static const _fractionKey = 'desktop_workspace_companion_fraction';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.paneController == null) _requestedWidth = 360;
    widget.paneController?._push = _pushCompanion;
    widget.paneController?._isInUse = () =>
        _companionKey.currentState?.canPop() == true ||
        _mainKey.currentState?.canPop() == true ||
        widget.canHandleMainBack?.call() == true;
    SharedPreferences.getInstance().then((preferences) {
      _preferences = preferences;
      if (_changedWidth) {
        if (widget.paneController == null) {
          preferences.setDouble(_widthKey, _requestedWidth);
        } else if (_requestedFraction != null) {
          preferences.setDouble(_fractionKey, _requestedFraction!);
        }
        return;
      }
      if (widget.paneController != null) {
        final fraction = preferences.get(_fractionKey);
        if (mounted &&
            !_changedWidth &&
            fraction is double &&
            fraction.isFinite &&
            fraction > 0 &&
            fraction < 1) {
          setState(() => _requestedFraction = fraction);
        }
        return;
      }
      final saved = preferences.get(_widthKey);
      if (mounted && !_changedWidth && saved is double && saved.isFinite) {
        setState(() => _requestedWidth = saved.clamp(320.0, 520.0));
      }
    });
  }

  Future<dynamic> _pushCompanion(Route<dynamic> route) {
    if (!_wide) _openGuide();
    _setPaneFocus(true);
    return _companionKey.currentState!.push(route);
  }

  @override
  void dispose() {
    widget.paneController?._push = null;
    widget.paneController?._isInUse = null;
    WidgetsBinding.instance.removeObserver(this);
    _dividerFocus.dispose();
    _guideFocus.dispose();
    super.dispose();
  }

  void _routesChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.paneController != null &&
          !_wide &&
          _companionOpen &&
          _companionKey.currentState?.canPop() == false) {
        _closeGuide();
      } else {
        setState(() {});
      }
    });
  }

  void _setPaneFocus(bool companion) {
    if (_companionFocused != companion && mounted) {
      setState(() => _companionFocused = companion);
    }
  }

  bool get _canHandleBack =>
      (!_wide && _companionOpen) ||
      (_companionFocused
          ? _companionKey.currentState?.canPop() == true
          : (widget.canHandleMainBack?.call() == true ||
                _mainKey.currentState?.canPop() == true));

  void _resetWidth() {
    setState(() {
      _requestedWidth = widget.paneController == null ? 360 : 520;
      _requestedFraction = null;
      _changedWidth = true;
    });
    if (widget.paneController == null) {
      _preferences?.setDouble(_widthKey, 360);
    } else {
      _preferences?.remove(_fractionKey);
    }
  }

  void _resize(double width, double minimum, double maximum) {
    final next = width.clamp(minimum, maximum);
    setState(() {
      _requestedWidth = next;
      if (widget.paneController != null && _splitAvailable > 0) {
        _requestedFraction = next / _splitAvailable;
      }
      _changedWidth = true;
    });
    if (widget.paneController == null) {
      _preferences?.setDouble(_widthKey, next);
    } else if (_requestedFraction != null) {
      _preferences?.setDouble(_fractionKey, _requestedFraction!);
    }
  }

  void _openGuide() {
    _overlayInvoker = FocusManager.instance.primaryFocus;
    setState(() => _companionOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _companionOpen && !_wide) _guideFocus.requestFocus();
    });
  }

  void _closeGuide() {
    setState(() {
      _companionOpen = false;
      _companionFocused = false;
    });
    final invoker = _overlayInvoker;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && invoker?.context != null && invoker!.canRequestFocus) {
        invoker.requestFocus();
      }
    });
  }

  Future<bool> _dismissTransient() async {
    if (_companionFocused && await _companionRoutes.dismissTransient()) {
      return true;
    }
    if (!_companionFocused) {
      if (await widget.onMainDismissTransient?.call() == true) return true;
      if (await _mainRoutes.dismissTransient()) return true;
    }
    return false;
  }

  @override
  Future<bool> didPopRoute() => _back();

  Future<bool> _back({bool escape = false}) async {
    if (await _dismissTransient()) return true;
    if (!_wide && _companionOpen) {
      if (widget.paneController != null &&
          _companionKey.currentState?.canPop() == true) {
        await _companionKey.currentState!.maybePop();
      } else {
        _closeGuide();
      }
      return true;
    }
    if (escape) return false;
    if (_companionFocused) {
      if (_companionKey.currentState?.canPop() == true) {
        await _companionKey.currentState!.maybePop();
        return true;
      }
    } else {
      if (await widget.onMainBack?.call() == true) return true;
      if (_mainKey.currentState?.canPop() == true) {
        await _mainKey.currentState!.maybePop();
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 400;
        final expandedRail = constraints.maxWidth >= 1450;
        final railWidth = constraints.maxWidth.clamp(
          0.0,
          compact ? 48.0 : (expandedRail ? 294.6667 : 98.6667),
        );
        final workspaceInset = widget.paneController == null ? 0.0 : 20 / 1.5;
        final workspaceWidth =
            (constraints.maxWidth - railWidth - workspaceInset).clamp(
              0.0,
              double.infinity,
            );
        final wide = workspaceWidth >= 800;
        _wide = wide;
        final dividerWidth = widget.paneController == null ? 8.0 : 2.0;
        _splitAvailable = (workspaceWidth - dividerWidth).clamp(
          0.0,
          double.infinity,
        );
        final maxCompanion = widget.paneController == null
            ? (constraints.maxWidth - railWidth - 408).clamp(320.0, 520.0)
            : ((_splitAvailable - 1) / 2).clamp(0.0, 600.0);
        // Near the split breakpoint, allow the companion to dip just below
        // 400 so the main pane remains strictly wider.
        final minCompanion = widget.paneController == null
            ? 320.0
            : maxCompanion.clamp(0.0, 400.0);
        final desired =
            widget.paneController != null && _requestedFraction != null
            ? _splitAvailable * _requestedFraction!
            : _requestedWidth;
        final companionWidth = desired.clamp(minCompanion, maxCompanion);
        final showCompanion = wide || _companionOpen;
        return PopScope(
          canPop: !_canHandleBack,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) _back();
          },
          child: Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true):
                  _BackIntent(),
              SingleActivator(LogicalKeyboardKey.escape): _EscapeIntent(),
            },
            child: Actions(
              actions: {
                _BackIntent: CallbackAction<_BackIntent>(
                  onInvoke: (_) {
                    _back();
                    return null;
                  },
                ),
                _EscapeIntent: CallbackAction<_EscapeIntent>(
                  onInvoke: (_) {
                    _back(escape: true);
                    return null;
                  },
                ),
              },
              child: Scaffold(
                key: _scaffoldKey,
                drawer: compact
                    ? Drawer(
                        child: SafeArea(
                          child: ListView(
                            children: [
                              Align(
                                alignment: Alignment.centerRight,
                                child: DesktopLabeledIconButton(
                                  label: context.t.desktopCloseMenu,
                                  icon: Icons.close,
                                  onPressed: () =>
                                      _scaffoldKey.currentState?.closeDrawer(),
                                ),
                              ),
                              if (widget.railBuilder != null)
                                _RailScope(
                                  expanded: true,
                                  child: Builder(builder: widget.railBuilder!),
                                ),
                              if (widget.railFooterBuilder != null)
                                Builder(
                                  builder: (context) =>
                                      widget.railFooterBuilder!(context, true),
                                ),
                            ],
                          ),
                        ),
                      )
                    : null,
                body: Row(
                  children: [
                    SizedBox(
                      width: railWidth,
                      child: compact
                          ? ListView(
                              children: [
                                DesktopLabeledIconButton(
                                  label: context.t.desktopOpenMenu,
                                  icon: Icons.menu,
                                  onPressed: () =>
                                      _scaffoldKey.currentState?.openDrawer(),
                                ),
                                if (!wide && widget.paneController == null)
                                  DesktopLabeledIconButton(
                                    onPressed: _companionOpen
                                        ? _closeGuide
                                        : _openGuide,
                                    icon: Icons.menu_book_outlined,
                                    label: _companionOpen
                                        ? context.t.desktopCloseGuide
                                        : context.t.desktopOpenGuide,
                                  ),
                              ],
                            )
                          : Padding(
                              padding: const EdgeInsets.all(20 / 1.5),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(35),
                                child: BackdropFilter(
                                  filter: ImageFilter.blur(
                                    sigmaX: 20,
                                    sigmaY: 20,
                                  ),
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: expandedRail ? 20 / 1.5 : 5,
                                      vertical: 20 / 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Theme.of(context)
                                          .scaffoldBackgroundColor
                                          .withValues(
                                            alpha:
                                                Theme.of(context).brightness ==
                                                    Brightness.dark
                                                ? .55
                                                : .75,
                                          ),
                                      borderRadius: BorderRadius.circular(35),
                                      border: Border.all(
                                        color: Theme.of(context).dividerColor,
                                        width: .5,
                                      ),
                                    ),
                                    child: _RailScope(
                                      expanded: expandedRail,
                                      child: LayoutBuilder(
                                        builder: (context, railConstraints) {
                                          final footer = widget
                                              .railFooterBuilder
                                              ?.call(context, expandedRail);
                                          return Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              if (railConstraints.maxHeight >=
                                                  550) ...[
                                                Padding(
                                                  padding: EdgeInsets.only(
                                                    left: expandedRail ? 10 : 0,
                                                    top: 10,
                                                  ),
                                                  child: Align(
                                                    alignment: expandedRail
                                                        ? Alignment.centerLeft
                                                        : Alignment.center,
                                                    child: SvgPicture.asset(
                                                      expandedRail
                                                          ? 'assets/icons/logos/logo-purple.svg'
                                                          : 'assets/icons/logos/logo-mark-purple.svg',
                                                      height: 24,
                                                      colorFilter:
                                                          ColorFilter.mode(
                                                            Theme.of(
                                                              context,
                                                            ).primaryColorDark,
                                                            BlendMode.srcIn,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(height: 10),
                                              ],
                                              Expanded(
                                                child: ListView(
                                                  children: [
                                                    if (widget.railBuilder !=
                                                        null)
                                                      Builder(
                                                        builder:
                                                            widget.railBuilder!,
                                                      )
                                                    else
                                                      DesktopLabeledIconButton(
                                                        onPressed: () {},
                                                        icon: Icons
                                                            .article_outlined,
                                                        label: context
                                                            .t
                                                            .nav_content,
                                                        selected: true,
                                                      ),
                                                    if (!wide &&
                                                        widget.paneController ==
                                                            null)
                                                      DesktopLabeledIconButton(
                                                        onPressed:
                                                            _companionOpen
                                                            ? _closeGuide
                                                            : _openGuide,
                                                        icon: Icons
                                                            .menu_book_outlined,
                                                        label: _companionOpen
                                                            ? context
                                                                  .t
                                                                  .desktopCloseGuide
                                                            : context
                                                                  .t
                                                                  .desktopOpenGuide,
                                                      ),
                                                  ],
                                                ),
                                              ),
                                              ?footer,
                                            ],
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                    ),
                    Expanded(
                      child: _DesktopWorkspaceSurface(
                        enabled: widget.paneController != null,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              right: wide ? companionWidth + dividerWidth : 0,
                              child: ExcludeSemantics(
                                excluding: !wide && showCompanion,
                                child: ExcludeFocus(
                                  excluding: !wide && showCompanion,
                                  child: Focus(
                                    onFocusChange: (focused) {
                                      if (focused) _setPaneFocus(false);
                                    },
                                    child: Listener(
                                      onPointerDown: (_) =>
                                          _setPaneFocus(false),
                                      child: Semantics(
                                        container: true,
                                        explicitChildNodes: true,
                                        child: _PaneScope(
                                          child: Navigator(
                                            key: _mainKey,
                                            observers: [_mainRoutes],
                                            onGenerateRoute: (_) =>
                                                MaterialPageRoute<void>(
                                                  builder: widget.mainBuilder,
                                                ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              bottom: 0,
                              width: wide ? companionWidth : workspaceWidth,
                              child: Offstage(
                                offstage: !showCompanion,
                                child: ExcludeFocus(
                                  excluding: !showCompanion,
                                  child: Focus(
                                    focusNode: _guideFocus,
                                    onFocusChange: (focused) {
                                      if (focused) _setPaneFocus(true);
                                    },
                                    child: Listener(
                                      onPointerDown: (_) => _setPaneFocus(true),
                                      child: Semantics(
                                        container: true,
                                        explicitChildNodes: true,
                                        child: _PaneScope(
                                          child: _DesktopDetailSurface(
                                            enabled:
                                                widget.paneController != null,
                                            child: Navigator(
                                              key: _companionKey,
                                              observers: [_companionRoutes],
                                              onGenerateRoute: (_) =>
                                                  MaterialPageRoute<void>(
                                                    builder:
                                                        widget.companionBuilder,
                                                  ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (wide)
                              Positioned(
                                right:
                                    companionWidth -
                                    (widget.paneController == null ? 0 : 10),
                                top: 0,
                                bottom: 0,
                                width: widget.paneController == null ? 8 : 22,
                                child: MouseRegion(
                                  cursor: SystemMouseCursors.resizeColumn,
                                  child: FocusableActionDetector(
                                    focusNode: _dividerFocus,
                                    shortcuts: const {
                                      SingleActivator(
                                        LogicalKeyboardKey.arrowLeft,
                                      ): _ResizeIntent(
                                        20,
                                      ),
                                      SingleActivator(
                                        LogicalKeyboardKey.arrowRight,
                                      ): _ResizeIntent(
                                        -20,
                                      ),
                                      SingleActivator(LogicalKeyboardKey.home):
                                          _ResetIntent(),
                                    },
                                    actions: {
                                      _ResizeIntent:
                                          CallbackAction<_ResizeIntent>(
                                            onInvoke: (intent) {
                                              _resize(
                                                companionWidth + intent.delta,
                                                minCompanion,
                                                maxCompanion,
                                              );
                                              return null;
                                            },
                                          ),
                                      _ResetIntent:
                                          CallbackAction<_ResetIntent>(
                                            onInvoke: (_) {
                                              _resetWidth();
                                              return null;
                                            },
                                          ),
                                    },
                                    child: Semantics(
                                      container: true,
                                      label: context.t.desktopResizePanes,
                                      value: context.t.desktopPixels(
                                        count: companionWidth.round(),
                                      ),
                                      increasedValue: context.t.desktopPixels(
                                        count: (companionWidth + 20)
                                            .clamp(minCompanion, maxCompanion)
                                            .round(),
                                      ),
                                      decreasedValue: context.t.desktopPixels(
                                        count: (companionWidth - 20)
                                            .clamp(minCompanion, maxCompanion)
                                            .round(),
                                      ),
                                      onIncrease: () => _resize(
                                        companionWidth + 20,
                                        minCompanion,
                                        maxCompanion,
                                      ),
                                      onDecrease: () => _resize(
                                        companionWidth - 20,
                                        minCompanion,
                                        maxCompanion,
                                      ),
                                      child: Listener(
                                        onPointerDown: (_) =>
                                            _dividerFocus.requestFocus(),
                                        child: GestureDetector(
                                          key: const ValueKey(
                                            'workspace-divider',
                                          ),
                                          behavior: HitTestBehavior.opaque,
                                          onTapDown: (_) =>
                                              _dividerFocus.requestFocus(),
                                          onHorizontalDragStart: (_) =>
                                              _dividerFocus.requestFocus(),
                                          onHorizontalDragUpdate: (details) =>
                                              _resize(
                                                companionWidth -
                                                    details.delta.dx,
                                                minCompanion,
                                                maxCompanion,
                                              ),
                                          onDoubleTap: () => _resetWidth(),
                                          child: Center(
                                            child: SizedBox(
                                              width:
                                                  widget.paneController == null
                                                  ? 1
                                                  : 2,
                                              child: AnimatedBuilder(
                                                animation: _dividerFocus,
                                                builder: (context, _) => ColoredBox(
                                                  key: const ValueKey(
                                                    'divider-color',
                                                  ),
                                                  color: _dividerFocus.hasFocus
                                                      ? (Theme.of(context)
                                                                    .scaffoldBackgroundColor
                                                                    .computeLuminance() >
                                                                0.179
                                                            ? Colors.black
                                                            : Colors.white)
                                                      : Color.alphaBlend(
                                                          Theme.of(context)
                                                              .colorScheme
                                                              .onSurface
                                                              .withValues(
                                                                alpha: .32,
                                                              ),
                                                          Theme.of(
                                                            context,
                                                          ).scaffoldBackgroundColor,
                                                        ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One inset, rounded surface around both desktop panes.
class _DesktopWorkspaceSurface extends StatelessWidget {
  const _DesktopWorkspaceSurface({required this.enabled, required this.child});
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final theme = Theme.of(context);
    const radius = BorderRadius.all(Radius.circular(35));
    return Padding(
      padding: const EdgeInsets.only(
        top: 20 / 1.5,
        bottom: 20 / 1.5,
        right: 20 / 1.5,
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: theme.dividerColor, width: .5),
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: ColoredBox(
              color: theme.scaffoldBackgroundColor.withValues(
                alpha: theme.brightness == Brightness.dark ? .55 : .75,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Matches the sibling's subtly tinted, opaque detail-pane background.
class _DesktopDetailSurface extends StatelessWidget {
  const _DesktopDetailSurface({required this.enabled, required this.child});
  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    final theme = Theme.of(context);
    final background = Color.alphaBlend(
      theme.colorScheme.onSurface.withValues(alpha: .035),
      theme.scaffoldBackgroundColor,
    );
    return Theme(
      data: theme.copyWith(
        scaffoldBackgroundColor: background,
        appBarTheme: theme.appBarTheme.copyWith(scrolledUnderElevation: 0),
      ),
      child: ColoredBox(color: background, child: child),
    );
  }
}

/// A single named, actionable native accessibility element for an icon button.
class DesktopLabeledIconButton extends StatelessWidget {
  const DesktopLabeledIconButton({
    super.key,
    required this.label,
    required this.icon,
    this.onPressed,
    this.selected,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final rail = context.dependOnInheritedWidgetOfExactType<_RailScope>();
    if (rail != null) {
      final expanded = rail.expanded;
      return Semantics(
        button: true,
        selected: selected,
        enabled: onPressed != null,
        label: label,
        onTap: onPressed,
        child: ExcludeSemantics(
          child: Tooltip(
            message: expanded ? '' : label,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                highlightColor: Colors.transparent,
                splashColor: Colors.transparent,
                onTap: onPressed,
                borderRadius: BorderRadius.circular(expanded ? 20 : 50),
                child: Container(
                  width: expanded ? null : 44,
                  height: expanded ? 44 : 48,
                  margin: const EdgeInsets.symmetric(vertical: 2),
                  padding: EdgeInsets.symmetric(horizontal: expanded ? 12 : 0),
                  decoration: BoxDecoration(
                    color: selected == true
                        ? Theme.of(context).cardColor.withValues(alpha: .9)
                        : Colors.transparent,
                    shape: expanded ? BoxShape.rectangle : BoxShape.circle,
                    borderRadius: expanded ? BorderRadius.circular(20) : null,
                    border: selected == true
                        ? Border.all(
                            color: Theme.of(context).dividerColor,
                            width: .5,
                          )
                        : null,
                  ),
                  child: expanded
                      ? Row(
                          children: [
                            Icon(icon, size: 22),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      fontWeight: selected == true
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                              ),
                            ),
                          ],
                        )
                      : Icon(icon, size: 22),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      selected: selected,
      label: label,
      onTap: onPressed,
      child: ExcludeSemantics(
        child: IconButton(
          tooltip: label,
          icon: Icon(icon),
          isSelected: selected,
          onPressed: onPressed,
        ),
      ),
    );
  }
}

class _RailScope extends InheritedWidget {
  const _RailScope({required this.expanded, required super.child});
  final bool expanded;
  @override
  bool updateShouldNotify(_RailScope oldWidget) =>
      expanded != oldWidget.expanded;
}

/// Existing responsive views must see their pane's dimensions, not the window.
class _PaneScope extends StatelessWidget {
  const _PaneScope({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(size: Size(constraints.maxWidth, constraints.maxHeight)),
      child: ResponsiveBreakpoints.builder(
        breakpoints: kResponsiveBreakpoints,
        child: child,
      ),
    ),
  );
}

class _BackIntent extends Intent {
  const _BackIntent();
}

class _EscapeIntent extends Intent {
  const _EscapeIntent();
}

class _ResizeIntent extends Intent {
  const _ResizeIntent(this.delta);
  final double delta;
}

class _ResetIntent extends Intent {
  const _ResetIntent();
}

/// Tracks the active route so a pane can dismiss a dialog before its page.
class DesktopPaneRouteObserver extends NavigatorObserver {
  DesktopPaneRouteObserver({this.onChanged});
  final VoidCallback? onChanged;
  Route<dynamic>? _top;

  @override
  void didChangeTop(Route<dynamic> topRoute, Route<dynamic>? previousTopRoute) {
    _top = topRoute;
    onChanged?.call();
  }

  Future<bool> dismissTransient() async {
    final route = _top;
    if (route is! PopupRoute<dynamic>) return false;
    // A non-dismissible modal still consumes Back/Escape.
    if (route.barrierDismissible) await navigator?.maybePop();
    return true;
  }
}
