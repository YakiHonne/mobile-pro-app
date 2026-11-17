import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../common/responsive.dart';
import '../../i18n/translations/translations.g.dart';

/// An isolated workspace frame. Pane content and navigation are injected so the
/// shell can be tested without accounts, networking or production routing.
class DesktopWorkspaceShell extends StatefulWidget {
  const DesktopWorkspaceShell({
    super.key,
    required this.mainBuilder,
    required this.companionBuilder,
    this.railBuilder,
    this.onMainBack,
    this.onMainDismissTransient,
    this.canHandleMainBack,
  });

  final WidgetBuilder mainBuilder;
  final WidgetBuilder companionBuilder;
  final WidgetBuilder? railBuilder;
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
  double _requestedWidth = 360;
  bool _changedWidth = false;
  SharedPreferences? _preferences;
  final _dividerFocus = FocusNode();
  static const _widthKey = 'desktop_workspace_companion_width';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SharedPreferences.getInstance().then((preferences) {
      _preferences = preferences;
      if (_changedWidth) {
        preferences.setDouble(_widthKey, _requestedWidth);
        return;
      }
      final saved = preferences.get(_widthKey);
      if (mounted && !_changedWidth && saved is double && saved.isFinite) {
        setState(() => _requestedWidth = saved.clamp(320.0, 520.0));
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dividerFocus.dispose();
    _guideFocus.dispose();
    super.dispose();
  }

  void _routesChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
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
      _requestedWidth = 360;
      _changedWidth = true;
    });
    _preferences?.setDouble(_widthKey, 360);
  }

  void _resize(double width, double maximum) {
    final next = width.clamp(320.0, maximum);
    setState(() {
      _requestedWidth = next;
      _changedWidth = true;
    });
    _preferences?.setDouble(_widthKey, next);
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
      _closeGuide();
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
        final railWidth = constraints.maxWidth.clamp(
          0.0,
          compact ? 48.0 : 72.0,
        );
        final wide = constraints.maxWidth - railWidth >= 800;
        _wide = wide;
        final maxCompanion = (constraints.maxWidth - railWidth - 408).clamp(
          320.0,
          520.0,
        );
        final companionWidth = _requestedWidth.clamp(320.0, maxCompanion);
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
                                Builder(builder: widget.railBuilder!),
                            ],
                          ),
                        ),
                      )
                    : null,
                body: Row(
                  children: [
                    SizedBox(
                      width: railWidth,
                      child: ListView(
                        children: [
                          const SizedBox(height: 12),
                          if (compact)
                            DesktopLabeledIconButton(
                              label: context.t.desktopOpenMenu,
                              icon: Icons.menu,
                              onPressed: () =>
                                  _scaffoldKey.currentState?.openDrawer(),
                            )
                          else
                            Icon(
                              Icons.dashboard_customize_outlined,
                              semanticLabel: context.t.desktopWorkspace,
                            ),
                          const SizedBox(height: 20),
                          if (!compact && widget.railBuilder != null)
                            Builder(builder: widget.railBuilder!)
                          else if (!compact)
                            DesktopLabeledIconButton(
                              onPressed: () {},
                              icon: Icons.article_outlined,
                              label: context.t.nav_content,
                              selected: true,
                            ),
                          if (!wide)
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
                      ),
                    ),
                    Expanded(
                      child: Stack(
                        children: [
                          Positioned.fill(
                            right: wide ? companionWidth + 8 : 0,
                            child: ExcludeSemantics(
                              excluding: !wide && showCompanion,
                              child: ExcludeFocus(
                                excluding: !wide && showCompanion,
                                child: Focus(
                                  onFocusChange: (focused) {
                                    if (focused) _setPaneFocus(false);
                                  },
                                  child: Listener(
                                    onPointerDown: (_) => _setPaneFocus(false),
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
                          if (wide)
                            Positioned(
                              right: companionWidth,
                              top: 0,
                              bottom: 0,
                              width: 8,
                              child: MouseRegion(
                                cursor: SystemMouseCursors.resizeColumn,
                                child: FocusableActionDetector(
                                  focusNode: _dividerFocus,
                                  shortcuts: const {
                                    SingleActivator(
                                      LogicalKeyboardKey.arrowLeft,
                                    ): _ResizeIntent(
                                      16,
                                    ),
                                    SingleActivator(
                                      LogicalKeyboardKey.arrowRight,
                                    ): _ResizeIntent(
                                      -16,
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
                                              maxCompanion,
                                            );
                                            return null;
                                          },
                                        ),
                                    _ResetIntent: CallbackAction<_ResetIntent>(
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
                                      count: (companionWidth + 16)
                                          .clamp(320.0, maxCompanion)
                                          .round(),
                                    ),
                                    decreasedValue: context.t.desktopPixels(
                                      count: (companionWidth - 16)
                                          .clamp(320.0, maxCompanion)
                                          .round(),
                                    ),
                                    onIncrease: () => _resize(
                                      companionWidth + 16,
                                      maxCompanion,
                                    ),
                                    onDecrease: () => _resize(
                                      companionWidth - 16,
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
                                              companionWidth - details.delta.dx,
                                              maxCompanion,
                                            ),
                                        onDoubleTap: () => _resetWidth(),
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
                                                : Theme.of(
                                                    context,
                                                  ).dividerColor,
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
                            width: wide
                                ? companionWidth
                                : constraints.maxWidth - railWidth,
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
                        ],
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
  Widget build(BuildContext context) => Semantics(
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
