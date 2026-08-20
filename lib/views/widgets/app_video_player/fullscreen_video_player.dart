import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:yaki_pro/views/gallery_view/gallery_view.dart';

import '../glass/yaki_glass_scaffold.dart';
import 'dismissible_page.dart';

class FullScreenVideoPlayer extends StatefulWidget {
  const FullScreenVideoPlayer({
    super.key,
    required this.url,
    required this.provider,
  });

  final String url;
  final ChewieControllerProvider provider;

  @override
  State<FullScreenVideoPlayer> createState() => _FullScreenVideoPlayerState();
}

class _FullScreenVideoPlayerState extends State<FullScreenVideoPlayer> {
  @override
  void initState() {
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DisplayGesture(
      child: YakiGlassScaffold(
        backgroundColor: Colors.transparent,
        body: DismissiblePage(
          onDismissed: () => Navigator.of(context).pop(),
          child: widget.provider,
        ),
      ),
    );
  }
}
