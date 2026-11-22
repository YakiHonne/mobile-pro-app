import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../common/functions/queue_manager.dart';
import '../../../utils/utils.dart';
import '../app_icon.dart';
import '../desktop_media_unavailable.dart';
import '../../../utils/desktop_platform.dart';
import '../common_thumbnail.dart';

class VideoThumbnailCard extends HookWidget {
  const VideoThumbnailCard({
    super.key,
    required this.url,
    required this.onTap,
    this.useIcon = true,
    this.radius,
  });

  final String url;
  final bool useIcon;
  final double? radius;
  final Function() onTap;

  @override
  Widget build(BuildContext context) {
    if (isDesktopPlatform) return const DesktopMediaPlaceholder();
    final memThumbnail = useState<String?>(null);

    useMemoized(() {
      VideoThumbnailQueueManager.instance.addRequest(
        QueueRequest(url, (data) {
          if (context.mounted) {
            memThumbnail.value = data;
          }
        }),
      );
    }, [url]);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kDefaultPadding / 2),
          color: kBlack,
          border: Border.all(color: Theme.of(context).dividerColor, width: 0.5),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (memThumbnail.value != null && memThumbnail.value!.isNotEmpty)
              CommonThumbnail(
                image: '',
                memoryUrl: memThumbnail.value,
                radius: radius ?? kDefaultPadding / 2,
                isRound: true,
                fit: BoxFit.contain,
              )
            else
              const Center(
                child: AppIcon(FeatureIcons.videoLink, size: 30, color: kWhite),
              ),
            if (useIcon)
              Positioned(
                top: kDefaultPadding / 2,
                right: kDefaultPadding / 2,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: kWhite.withValues(alpha: 0.2),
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
      ),
    );
  }
}
