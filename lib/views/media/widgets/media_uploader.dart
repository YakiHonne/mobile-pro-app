// ignore_for_file: use_build_context_synchronously

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:path_drawing/path_drawing.dart';

import '../../../common/media_handler/media_handler.dart';
import '../../../logic/blossom_cubit/blossom_cubit.dart';
import '../../../utils/utils.dart';
import '../../../utils/desktop_platform.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/modal_sheet_container.dart';

class MediaUploader extends HookWidget {
  const MediaUploader({super.key});

  @override
  Widget build(BuildContext context) {
    final selectedFile = useState<File?>(null);
    final selectedServers = useState<List<String>>([]);
    final cubit = context.read<BlossomCubit>();
    final servers = cubit.blossomServers;

    useEffect(() {
      selectedServers.value = List.from(servers);
      return null;
    }, [servers]);

    return ModalSheetContainer(
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: kDefaultPadding),
            _DropZone(selectedFile: selectedFile),
            const SizedBox(height: kDefaultPadding),
            _ServersList(servers: servers, selectedServers: selectedServers),
            const SizedBox(height: kDefaultPadding),
            _UploadButton(
              file: selectedFile.value,
              selectedServers: selectedServers.value,
            ),
            const SizedBox(height: kDefaultPadding),
          ],
        ),
      ),
    );
  }
}

class _DropZone extends StatelessWidget {
  const _DropZone({required this.selectedFile});
  final ValueNotifier<File?> selectedFile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      child: GestureDetector(
        onTap: () => _pickFile(context, selectedFile),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            CustomPaint(
              painter: _DashedBorderPainter(color: theme.dividerColor),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(kDefaultPadding * 1.5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(kDefaultPadding),
                ),
                child: selectedFile.value != null
                    ? _FilePreview(file: selectedFile.value!)
                    : _EmptyDropZone(),
              ),
            ),
            if (selectedFile.value != null)
              Positioned(
                top: -10,
                right: -10,
                child: GestureDetector(
                  onTap: () => selectedFile.value = null,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                    child: AppIcon(
                      FeatureIcons.closeRaw,
                      size: 16,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickFile(
    BuildContext context,
    ValueNotifier<File?> file,
  ) async {
    if (isDesktopPlatform) {
      try {
        final result = await FilePicker.platform.pickFiles(
          type: FileType.media,
        );
        final path = result?.files.single.path;
        if (context.mounted && path != null) file.value = File(path);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.t.errorSelectingMedia)),
          );
        }
      }
      return;
    }
    final picked = await MediaHandler.selectMedia(MediaType.gallery);
    if (picked != null) file.value = picked;
  }
}

class _EmptyDropZone extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(kDefaultPadding / 2),
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: AppIcon(
            FeatureIcons.media,
            size: 40,
            color: theme.primaryColorDark,
          ),
        ),
        const SizedBox(height: kDefaultPadding),
        Text(
          context.t.media_upload_title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          context.t.media_pick_file,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.highlightColor,
          ),
        ),
      ],
    );
  }
}

class _FilePreview extends StatelessWidget {
  const _FilePreview({required this.file});
  final File file;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ext = file.path.split('.').last.toLowerCase();
    final isVideo = ['mp4', 'mov', 'avi', 'mkv', 'webm'].contains(ext);

    return Column(
      children: [
        Container(
          width: double.infinity,
          height: 150,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: theme.cardColor,
          ),
          clipBehavior: Clip.antiAlias,
          child: isVideo
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppIcon(
                        FeatureIcons.video,
                        size: 40,
                        color: theme.highlightColor,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        context.t.media_video_selected,
                        style: theme.textTheme.labelSmall,
                      ),
                    ],
                  ),
                )
              : Image.file(file, fit: BoxFit.cover),
        ),
        const SizedBox(height: kDefaultPadding),
        Text(
          file.path.split('/').last,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _ServersList extends StatelessWidget {
  const _ServersList({required this.servers, required this.selectedServers});
  final List<String> servers;
  final ValueNotifier<List<String>> selectedServers;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.t.media_servers_label,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: theme.highlightColor,
            ),
          ),
          const SizedBox(height: kDefaultPadding / 2),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 250),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: servers.length,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final server = servers[i];
                final isSelected = selectedServers.value.contains(server);
                return InkWell(
                  highlightColor: Colors.transparent,
                  splashColor: Colors.transparent,
                  onTap: () {
                    final list = List<String>.from(selectedServers.value);
                    isSelected ? list.remove(server) : list.add(server);
                    selectedServers.value = list;
                  },
                  splashFactory: NoSplash.splashFactory,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: kDefaultPadding,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: theme.dividerColor, width: 0.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 20,
                          height: 20,
                          child: Checkbox(
                            value: isSelected,
                            onChanged: (val) {
                              final list = List<String>.from(
                                selectedServers.value,
                              );
                              (val ?? false)
                                  ? list.add(server)
                                  : list.remove(server);
                              selectedServers.value = list;
                            },
                            activeColor: theme.primaryColor,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                            side: BorderSide(
                              color: theme.dividerColor,
                              width: 1.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            server,
                            style: theme.textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _UploadButton extends StatelessWidget {
  const _UploadButton({required this.file, required this.selectedServers});
  final File? file;
  final List<String> selectedServers;

  @override
  Widget build(BuildContext context) {
    final canUpload = file != null && selectedServers.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: TextButton(
          onPressed: canUpload
              ? () async {
                  try {
                    final bytes = await file!.readAsBytes();
                    final mimeType = _mimeType(file!.path);
                    if (!context.mounted) return;
                    await context.read<BlossomCubit>().uploadMedia(
                      fileBytes: bytes,
                      filePath: file!.path,
                      mimeType: mimeType,
                      targetServers: selectedServers,
                    );
                    if (context.mounted) Navigator.pop(context);
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(context.t.media_upload_failed)),
                      );
                    }
                  }
                }
              : null,
          child: Text(
            context.t.media_upload.toUpperCase(),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}

String _mimeType(String path) {
  switch (path.split('.').last.toLowerCase()) {
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'gif':
      return 'image/gif';
    case 'webp':
      return 'image/webp';
    case 'mp4':
      return 'video/mp4';
    case 'mov':
      return 'video/quicktime';
    default:
      return 'application/octet-stream';
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, 0, size.width, size.height),
          const Radius.circular(kDefaultPadding),
        ),
      );

    canvas.drawPath(
      dashPath(path, dashArray: CircularIntervalList<double>([5, 5])),
      paint,
    );
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) => color != old.color;
}
