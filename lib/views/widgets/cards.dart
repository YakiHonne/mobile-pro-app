import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:yaki_pro/views/widgets/common_thumbnail.dart';

import '../../common/functions/queue_manager.dart';
import '../../models/video_model.dart';
import '../../utils/utils.dart';
import 'app_icon.dart';
import 'desktop_media_unavailable.dart';
import '../../utils/desktop_platform.dart';

class VideoCard extends HookWidget {
  const VideoCard({super.key, required this.video, this.isMediaFeed = false});

  final VideoModel video;
  final bool isMediaFeed;

  @override
  Widget build(BuildContext context) {
    if (isDesktopPlatform) return const DesktopMediaPlaceholder();
    final videoThumbnail = video.thumbnail;
    final memThumbnail = useState<String?>(null);

    useMemoized(() {
      if (videoThumbnail.isEmpty) {
        VideoThumbnailQueueManager.instance.addRequest(
          QueueRequest(video.url, (data) {
            if (context.mounted) {
              memThumbnail.value = data;
            }
          }),
        );
      }
    });

    return GestureDetector(
      onTap: () {},
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (videoThumbnail.isNotEmpty ||
              (memThumbnail.value != null && memThumbnail.value!.isNotEmpty))
            CommonThumbnail(
              image: videoThumbnail,
              memoryUrl: memThumbnail.value,
              radius: isMediaFeed ? kDefaultPadding / 2 : 0,
              isRound: isMediaFeed,
              fit: BoxFit.cover,
            )
          else
            Center(
              child: SpinKitCircle(
                size: 20,
                color: Theme.of(context).primaryColorDark,
              ),
            ),
          if (!isMediaFeed)
            Positioned(
              top: 4,
              right: 4,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const AppIcon(
                  LucideIcons.play,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
