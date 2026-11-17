import 'package:flutter/material.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../widgets/glass/yaki_glass_icon_button.dart';
import '../../widgets/glass/yaki_glass_text_button.dart';

class NoteAppBar extends StatelessWidget {
  const NoteAppBar({
    super.key,
    required this.scheduled,
    required this.isPosting,
    required this.onClose,
    required this.onPreview,
    required this.onPublish,
  });

  final DateTime? scheduled;
  final bool isPosting;
  final VoidCallback onClose;
  final VoidCallback onPreview;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (isDesktopPlatform) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding / 4),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: t.energy_mapper_close,
                icon: const Icon(Icons.close),
                onPressed: onClose,
              ),
              if (isPosting)
                Padding(
                  padding: const EdgeInsets.all(kDefaultPadding / 2),
                  child: SpinKitCircle(color: theme.primaryColor, size: 24),
                )
              else ...[
                TextButton(
                  onPressed: onPreview,
                  child: Text(t.note_editor_preview),
                ),
                TextButton(
                  onPressed: onPublish,
                  child: Text(
                    scheduled != null
                        ? t.note_editor_schedule
                        : t.note_editor_publish,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: kToolbarHeight,
      child: Padding(
        padding: const EdgeInsets.only(
          left: kDefaultPadding / 4,
          right: kDefaultPadding / 2,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            YakiGlassIconButton(
              icon: FeatureIcons.closeRaw,
              iconSize: 18,
              size: 36,
              onTap: onClose,
            ),
            if (isPosting)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: kDefaultPadding / 2 - 2,
                ),
                child: SpinKitCircle(color: theme.primaryColor, size: 24),
              )
            else
              Row(
                children: [
                  YakiGlassTextButton(
                    label: t.note_editor_preview,
                    height: 36,
                    textColor: theme.primaryColorDark,
                    onTap: onPreview,
                  ),
                  const SizedBox(width: kDefaultPadding / 4),
                  YakiGlassTextButton(
                    label: scheduled != null
                        ? t.note_editor_schedule
                        : t.note_editor_publish,
                    height: 36,
                    textColor: theme.primaryColorDark,
                    onTap: onPublish,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
