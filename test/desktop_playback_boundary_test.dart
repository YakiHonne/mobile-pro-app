import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/common/functions/queue_manager.dart';
import 'package:yaki_pro/common/markdown/iframe.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/utils/video_utils.dart';
import 'package:yaki_pro/views/widgets/desktop_media_unavailable.dart';
import 'package:yaki_pro/views/widgets/link_previewer.dart';
import 'package:yaki_pro/views/widgets/media_components/video_thumbnail.dart';
import 'package:yaki_pro/views/widgets/parsed_media_container.dart';

void main() {
  testWidgets(
    'desktop playback, embeds and thumbnails stay unavailable through replacement and disposal',
    (tester) async {
      Widget fixture(String url) => TranslationProvider(
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Column(
                children: [
                  AudioDisplayer(url: url),
                  CustomVideoPlayer(
                    link: url,
                    fallbackUrls: const ['synthetic-fallback'],
                  ),
                  RegularVideoPlayer(link: url),
                  VideoThumbnailCard(
                    url: url,
                    onTap: () => fail('thumbnail activated'),
                  ),
                  YoutubeVideoContainer(url: url),
                  YoutubeVideoPlayer(url: url),
                  XWebView(html: url),
                  Text.rich(IframeNode(url).build()),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(fixture('synthetic-invalid-codec'));
      expect(find.byType(DesktopMediaPlaceholder), findsNWidgets(8));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pumpWidget(fixture('replacement'));
      expect(find.byType(DesktopMediaPlaceholder), findsNWidgets(8));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'desktop thumbnail cache and queue do not generate or reuse data',
    (tester) async {
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
      VideoUtils.putVideoThumbnailImageToMem(
        videoURL: 'synthetic',
        memUrl: 'old-account',
      );
      expect(
        await VideoUtils.getVideoThumbnailImage(
          videoURL: 'synthetic',
          context: context,
        ),
        isNull,
      );
      expect(
        await VideoUtils.getVideoThumbnailImage(
          videoURL: 'missing',
          context: context,
          onlyFromCache: true,
        ),
        isNull,
      );
      var calls = 0;
      VideoThumbnailQueueManager.instance.addRequest(
        QueueRequest('synthetic', (value) {
          calls++;
          expect(value, isNull);
        }),
      );
      expect(calls, 1);
      VideoUtils.putVideoThumbnailImageToMem(videoURL: 'synthetic');
    },
  );
}
