import 'dart:async';

import 'package:flutter/material.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart' show EventSigner;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../desktop/workspace/desktop_account_scope.dart';
import '../../desktop/workspace/desktop_content_workspace.dart';
import '../../desktop/workspace/desktop_workspace_shell.dart';
import '../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import '../../logic/media_servers_cubit/media_servers_cubit.dart';
import '../../logic/metadata_cubit/metadata_cubit.dart';
import '../../logic/yakipro_auth_cubit/yakipro_auth_cubit.dart';
import '../widgets/profile_picture.dart';
import '../../utils/desktop_platform.dart';
import '../../routes/navigator.dart';
import '../../utils/utils.dart';
import '../analytics/analytics_screen.dart';
import '../communities/widgets/desktop_communities_scope.dart';
import '../communities/widgets/sync/community_sync_host.dart';
import '../content/content_screen.dart';
import '../media/media_screen.dart';
import '../settings/settings_screen.dart';
import '../profile_settings/profile_settings_screen.dart';
import '../yaki_points/yaki_points_screen.dart';
import 'widgets/home_app_bar.dart';
import 'widgets/offline_notice.dart';
import 'widgets/plans_subscribers_screen.dart';
import 'widgets/yaki_drawer.dart';
import 'widgets/yaki_nav_bar.dart';

// Inherited widget so any descendant screen can trigger top-level navigation
// and inset its scrollable content behind the floating glass app bar / nav bar.
class HomeNav extends InheritedWidget {
  const HomeNav({
    super.key,
    required this.goTo,
    required this.topInset,
    required this.bottomInset,
    required this.keyboardInset,
    required this.navBarTopInset,
    required super.child,
  });

  final void Function(int index) goTo;
  final double topInset;
  final double bottomInset;
  final double keyboardInset;

  /// Distance from the screen bottom to the top edge of the bottom nav pill.
  final double navBarTopInset;

  static HomeNav? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HomeNav>();

  @override
  bool updateShouldNotify(HomeNav old) =>
      goTo != old.goTo ||
      topInset != old.topInset ||
      bottomInset != old.bottomInset ||
      keyboardInset != old.keyboardInset ||
      navBarTopInset != old.navBarTopInset;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  /// Tab requested from outside the shell (a pushed screen switching views).
  static final ValueNotifier<int?> requestedTab = ValueNotifier(null);

  /// Pops back to the shell and shows [index]. `HomeNav.goTo` only reaches
  /// widgets below the shell, so pushed screens go through here.
  static void goToTab(BuildContext context, int index) {
    YNavigator.popToRoot(context);
    requestedTab.value = index;
  }

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  final _desktopSelected = ValueNotifier<int>(1);
  // Tabs mount on first visit and stay mounted (IndexedStack keeps their
  // state). Analytics (0) is eager so the shell has content at launch.
  final _visited = <int>{0};
  final _headerKey = GlobalKey();
  final _drawerOpen = ValueNotifier<bool>(false);
  StreamSubscription<EventSigner?>? _signerSubscription;
  EventSigner? _desktopSigner;
  final _communities = isDesktopPlatform ? null : CreatorCommunitiesCubit();

  // Height of the glass app bar (toolbar only — safe area is applied inside
  // GlassAppBar), kept in sync for the top edge fade in GlassScaffold.
  static const _kAppBarHeight = 48.0;

  // Matches Flutter's own drawer slide.
  static const _kDrawerAnimation = Duration(milliseconds: 246);

  // Plans and Subscribers share one home tab.
  static const _kCombinedTabIndex = 3;

  static const _kMediaTabIndex = 2;

  // Measured post-frame so the trial banner's presence doesn't clip content.
  double _headerHeight = kToolbarHeight;

  // One scroll controller per top-level tab so the bottom bar can collapse on
  // scroll. The Plans/Subscribers tab owns its two sub-controllers and reports
  // the active one through [_navScroll].
  final _tabControllers = List.generate(3, (_) => ScrollController());
  final _navScroll = ValueNotifier<ScrollController?>(null);
  ScrollController? _combinedActive;

  @override
  void initState() {
    super.initState();
    _navScroll.value = _tabControllers[0];
    if (isDesktopPlatform) {
      _desktopSigner = currentSigner;
      _signerSubscription = nostrRepository.currentSignerStream.listen((
        signer,
      ) {
        if (!identical(_desktopSigner, signer)) {
          _desktopSigner = signer;
          _drawerOpen.value = false;
        }
      });
    }
    HomeScreen.requestedTab.addListener(_onRequestedTab);
  }

  void _onRequestedTab() {
    final requested = HomeScreen.requestedTab.value;
    if (requested == null) return;
    HomeScreen.requestedTab.value = null;
    final firstVisit = !_visited.contains(requested);
    setState(() {
      _index = requested;
      _visited.add(requested);
    });
    _desktopSelected.value = requested;
    _retargetNavScroll(requested, deferred: firstVisit);
  }

  // A tab's scroll controller only has clients once the tab has laid out.
  // Handing the nav bar an unattached controller on first visit crashes its
  // glass pill, so defer the retarget a frame (matching mobile-app's
  // settledGlassIndex).
  void _retargetNavScroll(int i, {required bool deferred}) {
    void apply() {
      if (!mounted) return;
      _navScroll.value = i == _kCombinedTabIndex
          ? _combinedActive
          : _tabControllers[i];
    }

    if (deferred) {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  List<Widget> get _screens => [
    AnalyticsScreen(scrollController: _tabControllers[0]),
    _lazy(1, () => ContentScreen(scrollController: _tabControllers[1])),
    _lazy(2, () => MediaScreen(scrollController: _tabControllers[2])),
    _lazy(
      _kCombinedTabIndex,
      () => PlansSubscribersScreen(
        onActiveControllerChanged: _onCombinedControllerChanged,
        communities: _communities,
      ),
    ),
  ];

  Widget _lazy(int index, Widget Function() build) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
      child: build(),
      builder: (context, opacity, child) =>
          Opacity(opacity: opacity, child: child),
    );
  }

  @override
  void dispose() {
    _signerSubscription?.cancel();
    HomeScreen.requestedTab.removeListener(_onRequestedTab);
    _navScroll.dispose();
    _desktopSelected.dispose();
    for (final controller in _tabControllers) {
      controller.dispose();
    }
    _drawerOpen.dispose();
    _communities?.close();
    super.dispose();
  }

  void _measureHeader() {
    final box = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.size.height != _headerHeight) {
      setState(() => _headerHeight = box.size.height);
    }
  }

  void _onTap(int i) {
    HapticFeedback.mediumImpact();
    final firstVisit = !_visited.contains(i);
    setState(() {
      _index = i;
      _visited.add(i);
    });
    _retargetNavScroll(i, deferred: firstVisit);
  }

  void _onCombinedControllerChanged(ScrollController controller) {
    _combinedActive = controller;
    if (_index == _kCombinedTabIndex) {
      _navScroll.value = controller;
    }
  }

  String _titleForIndex(BuildContext context, int index) {
    switch (index) {
      case 0:
        return context.t.nav_analytics;
      case 1:
        return context.t.nav_content;
      case 2:
        return context.t.nav_media;
      case 3:
        return context.t.nav_plans;
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isDesktopPlatform) {
      return DesktopAccountScope(
        signers: nostrRepository.currentSignerStream,
        initialSigner: currentSigner,
        builder: (context) => DesktopCommunitiesScope(
          selected: _desktopSelected,
          plansIndex: _kCombinedTabIndex,
          builder: (context, communities, pane) => DesktopContentWorkspace(
            paneController: pane,
            notice: const OfflineNotice(),
            selected: _desktopSelected,
            accountBuilder: (railContext, expanded) => _DesktopAccountFooter(
              expanded: expanded,
              onTap: () {
                Scaffold.maybeOf(railContext)?.closeDrawer();
                DesktopPaneNavigation.push(
                  railContext,
                  ProfileSettingsScreen.route(),
                );
              },
            ),
            settingsBuilder: (railContext, expanded) => _DesktopSettingsButton(
              expanded: expanded,
              label: context.t.drawer_settings,
              onPressed: () {
                Scaffold.maybeOf(railContext)?.closeDrawer();
                DesktopPaneNavigation.push(railContext, SettingsScreen.route());
              },
            ),
            secondaryBuilder: (railContext) {
              void closeMenu() => Scaffold.maybeOf(railContext)?.closeDrawer();
              return Column(
                children: [
                  DesktopLabeledIconButton(
                    label: context.t.drawer_yaki_points,
                    icon: FeatureIcons.reward,
                    onPressed: () {
                      closeMenu();
                      final user = context.read<YakiProAuthCubit>().state.user;
                      if (user != null) {
                        DesktopPaneNavigation.push(
                          railContext,
                          YakiPointsScreen.route(user),
                        );
                      }
                    },
                  ),
                ],
              );
            },
            screens: [
              AnalyticsScreen(scrollController: _tabControllers[0]),
              ContentScreen(
                scrollController: _tabControllers[1],
                initialArticles: true,
              ),
              MediaScreen(scrollController: _tabControllers[2]),
              PlansSubscribersScreen(
                onActiveControllerChanged: _onCombinedControllerChanged,
                communities: communities,
              ),
            ],
          ),
        ),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureHeader());

    final bottomPad = MediaQuery.of(context).padding.bottom;
    final navBottomOffset = bottomPad / 2 + kDefaultPadding / 4;
    final navPillHeight = kBottomNavigationBarHeight + kDefaultPadding / 2;
    final contentBottomInset =
        navBottomOffset + navPillHeight + kDefaultPadding;
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    final keyboardOpen = keyboardInset > 0;
    // Distance from the bottom to the nav pill's top edge. The glass tab bar
    // pads the bar content with kDefaultPadding on each side, and on Android
    // the pill is pushed up over the system navigation bar.
    final navBarTopInset =
        navPillHeight +
        kDefaultPadding * 2 +
        (Theme.of(context).platform == TargetPlatform.android ? bottomPad : 0);

    final appBar = Column(
      key: _headerKey,
      mainAxisSize: MainAxisSize.min,
      children: [
        BlocBuilder<MediaServersCubit, MediaServersState>(
          bloc: mediaServersCubit,
          buildWhen: (prev, curr) =>
              prev.blossomServers.isEmpty != curr.blossomServers.isEmpty,
          builder: (context, serversState) {
            // Uploading needs the BlossomCubit that MediaScreen only provides
            // once servers exist.
            final canUpload =
                _index == _kMediaTabIndex &&
                serversState.blossomServers.isNotEmpty;
            return HomeAppBar(
              title: _titleForIndex(context, _index),
              onAvatarTap: () => _drawerOpen.value = true,
              actionIcon: canUpload ? FeatureIcons.add : null,
              onActionTap: canUpload
                  ? () => MediaScreen.uploadRequests.value++
                  : null,
            );
          },
        ),
        const OfflineNotice(),
      ],
    );

    final bottomBar = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: YakiProNavBar(
          currentIndex: _index,
          onTabSelected: _onTap,
          scrollController: _navScroll,
        ),
      ),
    );

    final glassBody = GlassScaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      enableBackgroundSampling: false,
      appBar: appBar,
      appBarHeight: _kAppBarHeight,
      bottomBar: keyboardOpen ? null : bottomBar,
      bottomBarHeight: navPillHeight,
      body: HomeNav(
        goTo: _onTap,
        topInset: _headerHeight,
        bottomInset: contentBottomInset,
        keyboardInset: keyboardInset,
        navBarTopInset: navBarTopInset,
        child: IndexedStack(index: _index, children: _screens),
      ),
    );

    // GlassScaffold has no drawer slot, so the drawer is parked behind the
    // body and the body slides right to reveal it (matching mobile-app).
    final home = ValueListenableBuilder<bool>(
      valueListenable: _drawerOpen,
      builder: (context, drawerOpen, _) => PopScope(
        canPop: !drawerOpen,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            _drawerOpen.value = false;
          }
        },
        child: Stack(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: AnimatedSlide(
                duration: _kDrawerAnimation,
                curve: Curves.fastOutSlowIn,
                offset: Offset(drawerOpen ? 0 : -0.15, 0),
                child: AnimatedScale(
                  duration: _kDrawerAnimation,
                  curve: Curves.fastOutSlowIn,
                  alignment: Alignment.centerLeft,
                  scale: drawerOpen ? 1 : 0.92,
                  child: AnimatedOpacity(
                    duration: _kDrawerAnimation,
                    opacity: drawerOpen ? 1 : 0,
                    child: YakiDrawer(open: _drawerOpen),
                  ),
                ),
              ),
            ),
            AnimatedSlide(
              duration: _kDrawerAnimation,
              curve: Curves.fastOutSlowIn,
              offset: Offset(
                drawerOpen
                    ? mainDrawerWidth(context) /
                          MediaQuery.sizeOf(context).width
                    : 0,
                0,
              ),
              child: Stack(
                children: [
                  glassBody,
                  // Scrim: dims (or in dark mode, lifts) the pushed body, and
                  // takes the tap that closes the drawer.
                  Positioned.fill(
                    child: IgnorePointer(
                      ignoring: !drawerOpen,
                      child: AnimatedOpacity(
                        duration: _kDrawerAnimation,
                        curve: Curves.fastOutSlowIn,
                        opacity: drawerOpen ? 1 : 0,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _drawerOpen.value = false,
                          child: ColoredBox(
                            color: Theme.of(
                              context,
                            ).scaffoldBackgroundColor.withValues(alpha: 0.5),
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
    );
    final communities = _communities;
    return communities == null
        ? home
        : CommunitySyncHost(communities: communities, child: home);
  }
}

class _DesktopSettingsButton extends StatelessWidget {
  const _DesktopSettingsButton({
    required this.expanded,
    required this.label,
    required this.onPressed,
  });
  final bool expanded;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final button = Material(
      color: Colors.transparent,
      child: InkWell(
        highlightColor: Colors.transparent,
        splashColor: Colors.transparent,
        onTap: onPressed,
        borderRadius: BorderRadius.circular(expanded ? 20 : 50),
        child: Container(
          width: expanded ? double.infinity : 43,
          height: 43,
          padding: EdgeInsets.symmetric(horizontal: expanded ? 10 : 0),
          decoration: BoxDecoration(
            color: theme.cardColor.withValues(alpha: .55),
            border: Border.all(color: theme.dividerColor, width: .5),
            shape: expanded ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: expanded ? BorderRadius.circular(20) : null,
          ),
          child: expanded
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      FeatureIcons.settings,
                      size: 22,
                      color: theme.primaryColorDark,
                    ),
                    const SizedBox(width: 20 / 1.5),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                  ],
                )
              : Icon(
                  FeatureIcons.settings,
                  size: 22,
                  color: theme.primaryColorDark,
                ),
        ),
      ),
    );
    return Tooltip(
      message: expanded ? '' : label,
      child: expanded ? button : Center(child: button),
    );
  }
}

/// Account identity remains visible below the desktop destinations.
class _DesktopAccountFooter extends StatelessWidget {
  const _DesktopAccountFooter({required this.expanded, required this.onTap});
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pubkey = currentSigner?.getPublicKey() ?? '';
    return BlocBuilder<MetadataCubit, MetadataState>(
      buildWhen: (previous, current) =>
          previous.metadataCache[pubkey] != current.metadataCache[pubkey],
      builder: (context, state) {
        final metadata = state.metadataCache[pubkey];
        final displayName = metadata?.displayName.isNotEmpty == true
            ? metadata!.displayName
            : (metadata?.name ?? '');
        final label = context.t.desktopAccountSettings;
        return Semantics(
          button: true,
          label: context.t.editProfile,
          onTap: onTap,
          child: ExcludeSemantics(
            child: InkWell(
              highlightColor: Colors.transparent,
              splashColor: Colors.transparent,
              onTap: onTap,
              borderRadius: BorderRadius.circular(kDefaultPadding),
              child: Padding(
                padding: EdgeInsets.all(expanded ? kDefaultPadding / 2 : 0),
                child: Row(
                  mainAxisAlignment: expanded
                      ? MainAxisAlignment.start
                      : MainAxisAlignment.center,
                  children: [
                    IgnorePointer(
                      child: ProfilePicture2(
                        size: expanded ? 36 : 43,
                        image: metadata?.picture ?? '',
                        pubkey: pubkey,
                        padding: 0,
                        strokeWidth: 0,
                        strokeColor: Colors.transparent,
                        onClicked: onTap,
                      ),
                    ),
                    if (expanded) ...[
                      const SizedBox(width: kDefaultPadding / 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              displayName.isEmpty ? label : displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.labelMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            if (metadata?.nip05.isNotEmpty == true)
                              Text(
                                metadata!.nip05,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context).highlightColor,
                                    ),
                              ),
                          ],
                        ),
                      ),
                    ],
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
