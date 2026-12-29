import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../logic/community_sync_cubit/community_sync_cubit.dart';
import '../../../../logic/creator_communities_cubit/creator_communities_cubit.dart';
import 'community_sync_sheet.dart';

/// Opens the sync by itself, once each time the app is opened, when someone is
/// waiting or has to be removed.
class CommunitySyncHost extends StatefulWidget {
  const CommunitySyncHost({
    super.key,
    required this.communities,
    required this.child,
    this.canOpen,
  });

  final CreatorCommunitiesCubit communities;
  final Widget child;

  /// For what the route can't tell, such as a page in a desktop pane.
  final bool Function()? canOpen;

  @override
  State<CommunitySyncHost> createState() => _CommunitySyncHostState();
}

class _CommunitySyncHostState extends State<CommunitySyncHost> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.communities.checkPeople());
  }

  void _open(BuildContext context, CreatorCommunitiesState state) {
    final community = state.toOpen;
    // Not over what the user is doing on another page.
    if (community == null ||
        !(ModalRoute.of(context)?.isCurrent ?? false) ||
        !(widget.canOpen?.call() ?? true)) {
      return;
    }
    unawaited(
      showCommunitySyncSheet(
        context,
        widget.communities,
        community,
        CommunityTask.sync,
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      BlocListener<CreatorCommunitiesCubit, CreatorCommunitiesState>(
        bloc: widget.communities,
        listener: _open,
        child: widget.child,
      );
}
