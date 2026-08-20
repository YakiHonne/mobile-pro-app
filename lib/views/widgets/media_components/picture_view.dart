import 'package:flutter/material.dart';

import '../../../models/picture_model.dart';
import '../../../utils/utils.dart';
import '../app_icon.dart';
import '../data_providers.dart';
import '../../gallery_view/gallery_view.dart';
import '../glass/yaki_glass_scaffold.dart';
import '../profile_picture.dart';

class PictureView extends StatelessWidget {
  const PictureView({super.key, required this.picture});

  final PictureModel picture;

  @override
  Widget build(BuildContext context) {
    final entry = MapEntry(picture.getUrl(), UrlType.image);

    return YakiGlassScaffold(
      backgroundColor: kBlack,
      body: Stack(
        children: [
          const SizedBox.expand(),
          Positioned.fill(
            child: OpenGalleryWidget(
              media: [entry],
              index: 0,
              entry: entry,
              isGallery: false,
              isRound: false,
              addBlackLayer: true,
            ),
          ),
          Positioned(
            bottom: kDefaultPadding + MediaQuery.of(context).padding.bottom,
            left: kDefaultPadding / 2,
            right: kDefaultPadding / 2,
            child: _PictureInfoOverlay(picture: picture),
          ),
        ],
      ),
    );
  }
}

class _PictureInfoOverlay extends StatelessWidget {
  const _PictureInfoOverlay({required this.picture});

  final PictureModel picture;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        MetadataProvider(
          pubkey: picture.pubkey,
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
                      dateFormat2.format(picture.createdAt),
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
        if (picture.title.isNotEmpty) ...[
          const SizedBox(height: kDefaultPadding / 4),
          Text(
            picture.title.trim(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              shadows: const [Shadow(blurRadius: 5)],
            ),
          ),
        ],
        if (picture.content.isNotEmpty) ...[
          const SizedBox(height: kDefaultPadding / 4),

          Text(
            picture.content.trim(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: kWhite.withValues(alpha: 0.85),
              shadows: const [Shadow(blurRadius: 5)],
            ),
          ),
        ],
      ],
    );
  }
}
