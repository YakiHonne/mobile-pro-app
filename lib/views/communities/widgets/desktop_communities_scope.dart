import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../../desktop/workspace/desktop_workspace_shell.dart';
import '../../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import 'sync/community_sync_host.dart';

/// Owns the communities of the signed-in account in the desktop workspace, and
/// opens the sync by itself like the phone's home screen does.
class DesktopCommunitiesScope extends StatefulWidget {
  const DesktopCommunitiesScope({
    super.key,
    required this.selected,
    required this.plansIndex,
    required this.builder,
    this.createCubit = CreatorCommunitiesCubit.new,
  });

  final ValueListenable<int> selected;

  /// The workspace mounts every screen at once, so the Plans screen can't tell
  /// by itself when it is opened.
  final int plansIndex;
  final Widget Function(
    BuildContext context,
    CreatorCommunitiesCubit communities,
    DesktopPaneController pane,
  )
  builder;
  final CreatorCommunitiesCubit Function() createCubit;

  @override
  State<DesktopCommunitiesScope> createState() =>
      _DesktopCommunitiesScopeState();
}

class _DesktopCommunitiesScopeState extends State<DesktopCommunitiesScope> {
  late final _communities = widget.createCubit();
  final _pane = DesktopPaneController();
  bool _arePlansOpened = false;

  @override
  void initState() {
    super.initState();
    widget.selected.addListener(_loadForPlans);
    _loadForPlans();
  }

  @override
  void dispose() {
    widget.selected.removeListener(_loadForPlans);
    unawaited(_communities.close());
    super.dispose();
  }

  void _loadForPlans() {
    if (_arePlansOpened || widget.selected.value != widget.plansIndex) return;
    _arePlansOpened = true;
    unawaited(_communities.loadForPlans());
  }

  @override
  Widget build(BuildContext context) => CommunitySyncHost(
    communities: _communities,
    canOpen: () => !_pane.isInUse,
    child: widget.builder(context, _communities, _pane),
  );
}
