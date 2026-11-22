import '../adaptive_modal.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../logic/giphy_cubit/giphy_cubit.dart';
import '../../../utils/utils.dart';
import '../dotted_container.dart';
import '../fluid_glass_tab_bar.dart';
import '../modal_sheet_container.dart';

Future<String?> showGiphyPicker(BuildContext context) {
  return showAdaptiveModal<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) =>
        BlocProvider(create: (_) => GiphyCubit(), child: const _GiphySheet()),
  );
}

class _GiphySheet extends HookWidget {
  const _GiphySheet();

  @override
  Widget build(BuildContext context) {
    final textController = useTextEditingController();
    final tabController = useTabController(initialLength: 2);
    useListenable(tabController);

    return ModalSheetContainer(
      child: DraggableScrollableSheet(
        initialChildSize: DesktopModalSurface.contains(context) ? 1 : 0.9,
        minChildSize: DesktopModalSurface.contains(context) ? 1 : 0.5,
        maxChildSize: DesktopModalSurface.contains(context) ? 1 : 0.95,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            const ModalBottomSheetHandle(),
            // ── Giphy logo search bar ──────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: kDefaultPadding / 2,
                vertical: kDefaultPadding / 4,
              ),
              child: TextFormField(
                controller: textController,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (search) {
                  context.read<GiphyCubit>().startSearch(
                    giphyType: tabController.index == 0
                        ? GiphyType.gifs
                        : GiphyType.stickers,
                    text: search,
                  );
                },
                decoration: InputDecoration(
                  hintText: t.giphy_search_placeholder,
                  prefixIcon: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: SvgPicture.asset(FeatureIcons.giphy),
                  ),
                  prefixIconConstraints: const BoxConstraints(maxHeight: 22),
                ),
              ),
            ),
            // ── GIF / Stickers tab bar ─────────────────────────────────
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
              child: FluidGlassTabBar(
                tabs: [
                  GlassTab(label: t.giphy_gifs),
                  GlassTab(label: t.giphy_stickers),
                ],
                controller: tabController,
                onTap: (i) {
                  // re-trigger search on tab switch with current query
                  context.read<GiphyCubit>().startSearch(
                    giphyType: i == 0 ? GiphyType.gifs : GiphyType.stickers,
                    text: textController.text,
                  );
                },
              ),
            ),
            // ── Grid ───────────────────────────────────────────────────
            Expanded(
              child: TabBarView(
                controller: tabController,
                children: [
                  _GifGrid(
                    gifType: GiphyType.gifs,
                    scrollController: scrollController,
                  ),
                  _GifGrid(
                    gifType: GiphyType.stickers,
                    scrollController: scrollController,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GifGrid extends StatefulWidget {
  const _GifGrid({required this.gifType, required this.scrollController});

  final GiphyType gifType;
  final ScrollController scrollController;

  @override
  State<_GifGrid> createState() => _GifGridState();
}

class _GifGridState extends State<_GifGrid> {
  @override
  void initState() {
    super.initState();
    widget.scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    widget.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll() {
    if (widget.scrollController.position.pixels >=
        widget.scrollController.position.maxScrollExtent - 200) {
      context.read<GiphyCubit>().loadMore(widget.gifType);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<GiphyCubit, GiphyState>(
      builder: (context, state) {
        final isGifs = widget.gifType == GiphyType.gifs;
        final updatingState = isGifs
            ? state.gifsUpdatingState
            : state.stickersUpdatingState;
        final items = isGifs ? state.gifs : state.stickers;
        final isLoadingMore = isGifs
            ? state.isLoadingMoreGifs
            : state.isLoadingMoreStickers;
        final noMoreData = isGifs
            ? state.gifsNoMoreData
            : state.stickersNoMoreData;

        if (updatingState == UpdatingState.progress && items.isEmpty) {
          return Center(
            child: SpinKitCircle(color: theme.primaryColor, size: 32),
          );
        }

        if (updatingState == UpdatingState.failure && items.isEmpty) {
          return Center(
            child: Text(
              t.giphy_empty,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.highlightColor,
              ),
            ),
          );
        }

        return Column(
          children: [
            Expanded(
              child: GridView.builder(
                controller: widget.scrollController,
                padding: const EdgeInsets.fromLTRB(
                  kDefaultPadding / 2,
                  kDefaultPadding / 2,
                  kDefaultPadding / 2,
                  kDefaultPadding / 2,
                ),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 6,
                  mainAxisSpacing: 6,
                  childAspectRatio: 1.4,
                ),
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final gif = items[i];
                  final url =
                      gif?.images?.fixedWidth?.webp ??
                      gif?.images?.fixedWidth?.url ??
                      gif?.images?.downsized?.url;

                  if (url == null) return const SizedBox.shrink();

                  return GestureDetector(
                    onTap: () =>
                        Navigator.of(context).pop(url.split('?').first),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(kDefaultPadding / 2),
                      child: ExtendedImage.network(
                        url,
                        fit: BoxFit.cover,
                        cache: true,
                        gaplessPlayback: true,
                        headers: const {'accept': 'image/*'},
                        loadStateChanged: (state) {
                          if (state.extendedImageLoadState ==
                              LoadState.loading) {
                            return ColoredBox(
                              color: theme.cardColor,
                              child: Center(
                                child: SpinKitChasingDots(
                                  color: theme.primaryColorDark,
                                  size: 20,
                                ),
                              ),
                            );
                          }
                          if (state.extendedImageLoadState ==
                              LoadState.failed) {
                            return ColoredBox(color: theme.cardColor);
                          }
                          return null;
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
            if (isLoadingMore)
              Padding(
                padding: const EdgeInsets.all(kDefaultPadding / 2),
                child: SpinKitThreeBounce(color: theme.primaryColor, size: 16),
              )
            else if (noMoreData && items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.all(kDefaultPadding / 2),
                child: Text(
                  t.giphy_empty,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.highlightColor,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
