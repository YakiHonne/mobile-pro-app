import 'package:flutter/material.dart';

import '../../../logic/blossom_cubit/blossom_state.dart';
import '../../../models/blossom_media.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/common_thumbnail.dart';
import 'media_format.dart';
import 'media_item_actions.dart';
import 'server_dots.dart';

class MediaListView extends StatelessWidget {
  const MediaListView({super.key, required this.state, this.bottomInset});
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
      sliver: SliverList.separated(
        itemCount: state.filteredMedia.length,
        separatorBuilder: (_, _) => const SizedBox(height: kDefaultPadding / 4),
        itemBuilder: (context, i) => MediaListItem(
          item: state.filteredMedia[i],
          allServers: state.servers,
        ),
      ),
    );
  }
}

class MediaListItem extends StatelessWidget {
  const MediaListItem({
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
        padding: const EdgeInsets.all(kDefaultPadding / 2 - 2),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
        ),
        child: Row(
          children: [
            Stack(
              children: [
                CommonThumbnail(
                  image: item.media.url,
                  width: 52,
                  height: 52,
                  radius: kDefaultPadding / 4,
                ),
                if (isVideo)
                  Positioned.fill(
                    child: Center(
                      child: AppIcon(
                        FeatureIcons.video,
                        size: 20,
                        color: Colors.white70,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: kDefaultPadding / 2 + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        item.media.type,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.primaryColor,
                        ),
                      ),
                      Text(
                        formatMediaDate(item.media.uploaded),
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                  Text(
                    item.media.sha256.substring(0, 12),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        formatMediaBytes(item.media.size),
                        style: theme.textTheme.labelSmall,
                      ),
                      ServerDots(
                        serverUrls: item.serverUrls,
                        allServers: allServers,
                        size: 8,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: kDefaultPadding / 2 - 2),
            MediaMenu(item: item),
          ],
        ),
      ),
    );
  }
}
