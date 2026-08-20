import 'package:flutter/material.dart';

import '../../../models/video_model.dart';
import '../../../utils/utils.dart';
import '../app_icon.dart';
import '../data_providers.dart';
import '../glass/yaki_glass_nav_app_bar.dart';
import '../glass/yaki_glass_scaffold.dart';
import '../link_previewer.dart';
import '../profile_picture.dart';

class VerticalVideoView extends StatelessWidget {
  const VerticalVideoView({super.key, required this.video});

  final VideoModel video;

  @override
  Widget build(BuildContext context) {
    return YakiGlassScaffold(
      backgroundColor: kBlack,
      appBar: YakiGlassNavAppBar(
        title: t.video,
        iconColor: kWhite,
        titleStyle: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: kWhite,
          fontWeight: FontWeight.w700,
        ),
      ),
      body: Stack(
        children: [
          _videoPlayer(),
          _gradient(),
          Positioned(
            bottom: kDefaultPadding + MediaQuery.of(context).padding.bottom,
            left: kDefaultPadding / 2,
            right: kDefaultPadding / 2,
            child: _MediaInfoColumn(
              pubkey: video.pubkey,
              title: video.title,
              content: video.summary,
              createdAt: video.createdAt,
            ),
          ),
        ],
      ),
    );
  }

  Widget _videoPlayer() {
    return LayoutBuilder(
      builder: (context, constraints) => CustomVideoPlayer(
        link: video.url,
        ratio: constraints.maxWidth / constraints.maxHeight,
        removePadding: true,
        removeBorders: true,
        removeControls: true,
        fallbackUrls: video.fallbackUrls,
      ),
    );
  }

  Widget _gradient() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                kBlack,
                kBlack.withValues(alpha: 0.1),
                kTransparent,
                kBlack.withValues(alpha: 0.1),
                kBlack,
              ],
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
            ),
          ),
        ),
      ),
    );
  }
}

// ── Info overlay (author + title + date) ──────────────────────────────────────

class _MediaInfoColumn extends StatelessWidget {
  const _MediaInfoColumn({
    required this.pubkey,
    required this.title,
    required this.content,
    required this.createdAt,
  });

  final String pubkey;
  final String title;
  final String content;
  final DateTime createdAt;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MetadataProvider(
          pubkey: pubkey,
          child: (metadata, isNip05Valid) => Row(
            children: [
              ProfilePicture3(
                size: 30,
                image: metadata.picture,
                pubkey: metadata.pubkey,
                padding: 0,
                strokeWidth: 0,
                strokeColor: kTransparent,
                onClicked: () {},
              ),
              const SizedBox(width: kDefaultPadding / 2),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            metadata.getName(),
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: kWhite,
                                  fontWeight: FontWeight.w600,
                                  shadows: const [Shadow(blurRadius: 5)],
                                ),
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
                    Text(
                      dateFormat2.format(createdAt),
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: kWhite,
                        shadows: const [Shadow(blurRadius: 5)],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (title.isNotEmpty) ...[
          const SizedBox(height: kDefaultPadding / 4),
          Text(
            title.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: kWhite,
              fontWeight: FontWeight.w600,
              shadows: const [Shadow(blurRadius: 5)],
            ),
          ),
        ],
        if (content.isNotEmpty) ...[
          const SizedBox(height: kDefaultPadding / 4),
          Text(
            content.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: kWhite.withValues(alpha: 0.8),
              shadows: const [Shadow(blurRadius: 5)],
            ),
          ),
        ],
      ],
    );
  }
}
