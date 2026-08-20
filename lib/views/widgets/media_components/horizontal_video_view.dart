import 'package:flutter/material.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../../models/video_model.dart';
import '../../../utils/utils.dart';
import '../app_icon.dart';
import '../buttons_containers_widgets.dart';
import '../common_thumbnail.dart';
import '../data_providers.dart';
import '../glass/yaki_glass_nav_app_bar.dart';
import '../glass/yaki_glass_scaffold.dart';
import '../link_previewer.dart';
import '../profile_picture.dart';

class HorizontalVideoView extends StatelessWidget {
  const HorizontalVideoView({super.key, required this.video});

  final VideoModel video;

  @override
  Widget build(BuildContext context) {
    return YakiGlassScaffold(
      appBar: YakiGlassNavAppBar(title: t.video),
      body: CustomScrollView(
        physics: const ClampingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.only(
                top: kDefaultPadding + yakiGlassScaffoldTopInset(context),
              ),
              child: CustomVideoPlayer(
                link: video.url,
                removeBorders: true,
                removePadding: true,
                fallbackUrls: video.fallbackUrls,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(kDefaultPadding / 2),
              child: MetadataProvider(
                pubkey: video.pubkey,
                search: false,
                child: (metadata, isNip05Valid) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title + date
                    Text(
                      video.title.trim(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: kDefaultPadding / 4),
                    Row(
                      children: [
                        Text(
                          StringUtil.formatTimeDifference(video.createdAt),
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                    const SizedBox(height: kDefaultPadding / 2),
                    // Author row
                    Row(
                      children: [
                        ProfilePicture2(
                          size: 30,
                          image: metadata.picture,
                          pubkey: metadata.pubkey,
                          padding: 0,
                          strokeWidth: 0,
                          strokeColor: kTransparent,
                          onClicked: () {},
                        ),
                        const SizedBox(width: kDefaultPadding / 2),
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  metadata.getName(),
                                  style: Theme.of(
                                    context,
                                  ).textTheme.labelMedium,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (isNip05Valid) ...[
                                const SizedBox(width: kDefaultPadding / 4),
                                AppIcon(
                                  FeatureIcons.verified,
                                  size: 15,
                                  color: Theme.of(context).primaryColor,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: kDefaultPadding)),
        ],
      ),
    );
  }
}

// ── Horizontal video card (used in lists/feeds) ───────────────────────────────

class HorizontalVideoContainer extends StatelessWidget {
  const HorizontalVideoContainer({
    super.key,
    required this.video,
    required this.onClicked,
  });

  final VideoModel video;
  final VoidCallback onClicked;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: onClicked,
      child: Padding(
        key: ValueKey(video.id),
        padding: const EdgeInsets.symmetric(vertical: kDefaultPadding / 2),
        child: Column(
          children: [
            _thumbnail(context),
            const SizedBox(height: kDefaultPadding / 2),
            _metadata(context),
          ],
        ),
      ),
    );
  }

  Widget _thumbnail(BuildContext context) {
    return Stack(
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(kDefaultPadding / 2),
            child: CommonThumbnail(
              image: video.thumbnail,
              height: 0,
              radius: kDefaultPadding / 2,
              useDefaultNoMedia: true,
              compressImage: true,
            ),
          ),
        ),
        Positioned(
          bottom: kDefaultPadding / 2,
          right: kDefaultPadding / 2,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(300),
              color: kBlack,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: kDefaultPadding / 2,
              vertical: kDefaultPadding / 6,
            ),
            child: Text(
              formattedTime(timeInSecond: video.duration.toInt()),
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: kWhite),
            ),
          ),
        ),
      ],
    );
  }

  Widget _metadata(BuildContext context) {
    return MetadataProvider(
      pubkey: video.pubkey,
      search: false,
      child: (metadata, isNip05Valid) => Row(
        children: [
          ProfilePicture2(
            size: 40,
            image: metadata.picture,
            pubkey: metadata.pubkey,
            padding: 0,
            strokeWidth: 0,
            strokeColor: kTransparent,
            onClicked: () {},
          ),
          const SizedBox(width: kDefaultPadding / 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  video.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: kDefaultPadding / 8),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        metadata.getName(),
                        style: Theme.of(context).textTheme.labelSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    DotContainer(
                      color: Theme.of(context).highlightColor,
                      size: 3,
                    ),
                    Text(
                      StringUtil.formatTimeDifference(video.createdAt),
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
