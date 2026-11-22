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
      return LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: constraints.maxWidth),
            child: IntrinsicWidth(
              child: SizedBox(
                height: kToolbarHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: kDefaultPadding / 2,
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: t.energy_mapper_close,
                        onPressed: onClose,
                        icon: const Icon(Icons.close, size: 25),
                        style: IconButton.styleFrom(
                          fixedSize: const Size(44, 44),
                          backgroundColor: theme.cardColor,
                          foregroundColor: theme.primaryColorDark,
                          side: BorderSide(
                            color: theme.dividerColor,
                            width: 0.5,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (isPosting)
                        Padding(
                          padding: const EdgeInsets.all(kDefaultPadding / 2),
                          child: SpinKitCircle(
                            color: theme.primaryColor,
                            size: 24,
                          ),
                        )
                      else ...[
                        _desktopAction(
                          context,
                          t.note_editor_preview,
                          onPreview,
                        ),
                        const SizedBox(width: 5),
                        _desktopAction(
                          context,
                          scheduled != null
                              ? t.note_editor_schedule
                              : t.note_editor_publish,
                          onPublish,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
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

  Widget _desktopAction(
    BuildContext context,
    String label,
    VoidCallback action,
  ) {
    final theme = Theme.of(context);
    return TextButton(
      onPressed: action,
      style: TextButton.styleFrom(
        foregroundColor: theme.primaryColorDark,
        backgroundColor: theme.scaffoldBackgroundColor,
        minimumSize: const Size(108, 44),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        side: BorderSide(color: theme.dividerColor, width: 0.5),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: theme.primaryColorDark,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
