// ignore_for_file: use_build_context_synchronously

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_gallery_saver_plus/image_gallery_saver_plus.dart';
import 'package:pull_down_button/pull_down_button.dart';

import '../../../logic/blossom_cubit/blossom_cubit.dart';
import '../../../models/blossom_media.dart';
import '../../../utils/bot_toast_util.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../gallery_view/gallery_view.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/response_snackbar.dart';

class MediaMenu extends StatelessWidget {
  const MediaMenu({super.key, required this.item});
  final BlossomAggregatedMedia item;

  @override
  Widget build(BuildContext context) {
    final cubit = context.watch<BlossomCubit>();
    final servers = cubit.state.servers;
    final canMirror =
        servers.length > 1 && item.serverUrls.length < servers.length;
    final theme = Theme.of(context);

    return PullDownButton(
      routeTheme: PullDownMenuRouteTheme(backgroundColor: theme.cardColor),
      itemBuilder: (context) => [
        PullDownMenuItem(
          title: context.t.media_view,
          onTap: () => openMediaItem(context, item),
          iconWidget: mediaMenuIcon(context, FeatureIcons.visible),
        ),
        PullDownMenuItem(
          title: context.t.media_copy_url,
          onTap: () {
            Clipboard.setData(ClipboardData(text: item.media.url));
            BotToastUtils.showSuccess(context.t.media_url_copied);
          },
          iconWidget: mediaMenuIcon(context, FeatureIcons.copy),
        ),
        PullDownMenuItem(
          title: context.t.media_copy_hash,
          onTap: () {
            Clipboard.setData(ClipboardData(text: item.media.sha256));
            BotToastUtils.showSuccess(context.t.media_hash_copied);
          },
          iconWidget: mediaMenuIcon(context, FeatureIcons.copy),
        ),
        if (!item.media.type.startsWith('video/'))
          PullDownMenuItem(
            title: context.t.media_download,
            onTap: () => downloadMediaFile(context, item.media),
            iconWidget: mediaMenuIcon(context, FeatureIcons.download),
          ),
        if (canMirror)
          PullDownMenuItem(
            title: context.t.media_mirror,
            onTap: () => context.read<BlossomCubit>().mirrorMedia(item),
            iconWidget: mediaMenuIcon(context, FeatureIcons.refresh),
          ),
        PullDownMenuItem(
          title: context.t.media_delete,
          isDestructive: true,
          onTap: () => confirmMediaDelete(context, item.media.sha256),
          iconWidget: mediaMenuIcon(context, FeatureIcons.trash, danger: true),
        ),
      ],
      buttonBuilder: (context, showMenu) => GestureDetector(
        onTap: showMenu,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Center(
            child: AppIcon(
              FeatureIcons.more,
              size: 16,
              color: theme.highlightColor,
            ),
          ),
        ),
      ),
    );
  }
}

Widget mediaMenuIcon(
  BuildContext context,
  IconData icon, {
  bool danger = false,
}) {
  return AppIcon(
    icon,
    size: 16,
    color: danger ? Colors.red : Theme.of(context).primaryColorDark,
  );
}

void openMediaItem(BuildContext context, BlossomAggregatedMedia item) {
  final isVideo = item.media.type.startsWith('video/');
  openGallery(
    source: MapEntry(item.media.url, isVideo ? UrlType.video : UrlType.image),
    index: 0,
    context: context,
  );
}

void confirmMediaDelete(BuildContext context, String hash) {
  showCupertinoDeletionDialogue(
    context: context,
    title: context.t.media_delete_title,
    description: context.t.media_delete_desc,
    buttonText: context.t.media_delete,
    onDelete: () => context.read<BlossomCubit>().deleteMedia(hash),
  );
}

Future<void> downloadMediaFile(BuildContext context, BlossomMedia media) async {
  if (isDesktopPlatform) {
    BotToastUtils.showError(t.desktop_media_files_unavailable);
    return;
  }
  final cancel = BotToastUtils.showLoading();
  try {
    final response = await Dio().get<List<int>>(
      media.url,
      options: Options(responseType: ResponseType.bytes),
    );
    if (response.data == null) {
      cancel();
      return;
    }
    final result = await ImageGallerySaverPlus.saveImage(
      Uint8List.fromList(response.data!),
      name: media.sha256,
    );
    cancel();
    if (result['isSuccess'] == true) {
      BotToastUtils.showSuccess(t.media_download_success);
    } else {
      BotToastUtils.showError(t.media_download_failed);
    }
  } catch (_) {
    cancel();
    BotToastUtils.showError(t.media_download_failed);
  }
}
