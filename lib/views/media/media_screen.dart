import '../widgets/adaptive_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../logic/blossom_cubit/blossom_cubit.dart';
import '../../logic/blossom_cubit/blossom_state.dart';
import '../../logic/media_servers_cubit/media_servers_cubit.dart';
import '../../repositories/blossom_repository.dart';
import '../../utils/utils.dart';
import '../../utils/desktop_platform.dart';
import '../main/home_screen.dart';
import 'widgets/media_empty_states.dart';
import 'widgets/media_grid_view.dart';
import 'widgets/media_list_view.dart';
import 'widgets/media_summary_header.dart';
import 'widgets/media_uploader.dart';
import 'widgets/server_filter_row.dart';
import 'widgets/yakipro_server_banner.dart';

class MediaScreen extends StatelessWidget {
  const MediaScreen({super.key, this.scrollController});

  /// Bumped by the home app bar's upload button — the uploader needs the
  /// [BlossomCubit] this screen provides, which the app bar sits above.
  static final uploadRequests = ValueNotifier<int>(0);

  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<MediaServersCubit, MediaServersState>(
      bloc: mediaServersCubit,
      buildWhen: (prev, curr) => prev.blossomServers != curr.blossomServers,
      builder: (context, serversState) {
        final servers = serversState.blossomServers;

        if (servers.isEmpty) {
          return const MediaNoServersState();
        }

        return BlocProvider(
          key: ValueKey(servers.join(',')),
          create: (_) => BlossomCubit(
            repository: BlossomRepository(),
            blossomServers: servers,
            pubkey: currentSigner!.getPublicKey(),
          ),
          child: _MediaContent(scrollController: scrollController),
        );
      },
    );
  }
}

class _MediaContent extends StatefulWidget {
  const _MediaContent({this.scrollController});

  final ScrollController? scrollController;

  @override
  State<_MediaContent> createState() => _MediaContentState();
}

class _MediaContentState extends State<_MediaContent> {
  @override
  void initState() {
    super.initState();
    MediaScreen.uploadRequests.addListener(_showUploader);
  }

  @override
  void dispose() {
    MediaScreen.uploadRequests.removeListener(_showUploader);
    super.dispose();
  }

  void _showUploader() {
    showAdaptiveModal(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => BlocProvider.value(
        value: context.read<BlossomCubit>(),
        child: const MediaUploader(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final insets = HomeNav.maybeOf(context);

    return BlocBuilder<BlossomCubit, BlossomState>(
      builder: (context, state) {
        return CustomScrollView(
          controller: widget.scrollController,
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: (insets?.topInset ?? 0) + kDefaultPadding / 2,
              ),
            ),
            SliverToBoxAdapter(child: ServerFilterRow(state: state)),

            SliverToBoxAdapter(child: YakiBlossomBanner(state: state)),
            SliverToBoxAdapter(
              child: MediaSummaryHeader(
                state: state,
                onUpload: isDesktopPlatform ? _showUploader : null,
              ),
            ),
            if (state.isLoading)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: SpinKitCircle(
                    size: 32,
                    color: Theme.of(context).primaryColor,
                  ),
                ),
              )
            else if (state.filteredMedia.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: MediaEmptyState(),
              )
            else if (state.isGridView)
              MediaGridView(state: state, bottomInset: insets?.bottomInset)
            else
              MediaListView(state: state, bottomInset: insets?.bottomInset),
          ],
        );
      },
    );
  }
}
