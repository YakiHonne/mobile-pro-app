import 'package:flutter/material.dart';

import '../../../logic/blossom_cubit/blossom_state.dart';
import '../../../models/blossom_media.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common_thumbnail.dart';
import '../../widgets/media_components/video_thumbnail.dart';
import 'media_format.dart';
import 'media_item_actions.dart';
import 'server_dots.dart';

class MediaGridView extends StatelessWidget {
  const MediaGridView({super.key, required this.state, this.bottomInset});
  final BlossomState state;
  final double? bottomInset;

  @override
  Widget build(BuildContext context) {
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        kDefaultPadding / 2,
        kDefaultPadding / 2,
        kDefaultPadding / 2,
        bottomInset ?? kDefaultPadding / 2,
      ),
      sliver: SliverGrid(
        // Extent-based so the grid gains columns on tablets instead of
        // stretching two giant thumbnails across the screen.
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 220,
          crossAxisSpacing: kDefaultPadding / 4,
          mainAxisSpacing: kDefaultPadding / 4,
          childAspectRatio: 0.85,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, i) => MediaGridItem(
            item: state.filteredMedia[i],
            allServers: state.servers,
          ),
          childCount: state.filteredMedia.length,
        ),
      ),
    );
  }
}

class MediaGridItem extends StatelessWidget {
  const MediaGridItem({
    super.key,
    required this.item,
    required this.allServers,
  });

  final BlossomAggregatedMedia item;
  final List<String> allServers;

  @override
  Widget build(BuildContext context) {
    final isVideo = item.media.type.startsWith('video/');
    final theme = Theme.of(context);

    return GestureDetector(
      onTap: () => openMediaItem(context, item),
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          border: Border.all(color: theme.dividerColor, width: 0.5),
        ),
        // ponytail: hardEdge, not antiAlias — an antialiased clip costs a
        // saveLayer per tile, and the children already paint their own
        // antialiased rounded corners inside this rect.
        clipBehavior: Clip.hardEdge,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (isVideo)
                    VideoThumbnailCard(
                      url: item.media.url,
                      onTap: () {},
                      useIcon: false,
                    )
                  else
                    CommonThumbnail(
                      image: item.media.url,
                      radius: kDefaultPadding / 2,
                    ),
                  if (isVideo)
                    Positioned(
                      top: kDefaultPadding / 2 - 2,
                      left: kDefaultPadding / 2 - 2,
                      child: AppIcon(
                        FeatureIcons.video,
                        size: 20,
                        color: Colors.white,
                      ),
                    ),
                  Positioned(
                    left: kDefaultPadding / 4,
                    right: kDefaultPadding / 4,
                    bottom: kDefaultPadding / 4,
                    // ponytail: solid pill, not FluidContainer — a
                    // BackdropFilter per tile is the grid's dominant scroll
                    // cost, and at this height a sigma-16 blur is invisible.
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: kDefaultPadding / 2 - 2,
                        vertical: kDefaultPadding / 4 - 1,
                      ),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor.withValues(
                          alpha: theme.brightness == Brightness.dark
                              ? 0.75
                              : 0.85,
                        ),
                        borderRadius: BorderRadius.circular(300),
                        border: Border.all(
                          color: theme.dividerColor,
                          width: 0.5,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              formatMediaDate(item.media.uploaded),
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Theme.of(context).primaryColorDark,
                                fontSize: 9,
                              ),
                            ),
                          ),
                          const SizedBox(width: kDefaultPadding / 4),
                          Flexible(
                            child: Text(
                              formatMediaBytes(item.media.size),
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: Theme.of(context).primaryColorDark,
                                fontWeight: FontWeight.w700,
                                fontSize: 9,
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
            Padding(
              padding: const EdgeInsets.fromLTRB(
                kDefaultPadding / 2 - 2,
                kDefaultPadding / 4,
                kDefaultPadding / 4,
                kDefaultPadding / 4,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.media.sha256.substring(0, 8),
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.primaryColorDark,
                            fontWeight: FontWeight.w700,
                            fontSize: 9,
                          ),
                        ),
                        const SizedBox(height: kDefaultPadding / 4 - 3),
                        ServerDots(
                          serverUrls: item.serverUrls,
                          allServers: allServers,
                        ),
                      ],
                    ),
                  ),
                  MediaMenu(item: item),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
