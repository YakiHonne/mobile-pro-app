import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../logic/write_article_cubit/write_article_cubit.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../widgets/glass/yaki_glass_icon_button.dart';
import '../../widgets/glass/yaki_glass_text_button.dart';

class ArticleEditorHeader extends StatelessWidget {
  const ArticleEditorHeader({
    super.key,
    required this.onClose,
    required this.onNext,
    required this.onPreview,
  });

  final VoidCallback onClose;
  final VoidCallback onNext;
  final VoidCallback onPreview;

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
                      BlocBuilder<WriteArticleCubit, WriteArticleState>(
                        buildWhen: (p, c) => p.content != c.content,
                        builder: (_, state) => TextButton(
                          onPressed: state.content.trim().isNotEmpty
                              ? onNext
                              : null,
                          style: TextButton.styleFrom(
                            foregroundColor: theme.primaryColorDark,
                            disabledForegroundColor: theme.highlightColor,
                            backgroundColor: theme.scaffoldBackgroundColor,
                            disabledBackgroundColor:
                                theme.scaffoldBackgroundColor,
                            minimumSize: const Size(90, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            shape: const StadiumBorder(),
                            side: BorderSide(
                              color: theme.dividerColor,
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            t.article_editor_next,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: state.content.trim().isNotEmpty
                                  ? theme.primaryColorDark
                                  : theme.highlightColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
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
          children: [
            YakiGlassIconButton(
              icon: FeatureIcons.closeRaw,
              iconSize: 18,
              size: 36,
              onTap: onClose,
            ),
            const Spacer(),
            YakiGlassTextButton(
              label: t.note_editor_preview,
              height: 36,
              textColor: theme.highlightColor,
              onTap: onPreview,
            ),
            const SizedBox(width: kDefaultPadding / 4),
            BlocBuilder<WriteArticleCubit, WriteArticleState>(
              buildWhen: (p, c) => p.title != c.title || p.content != c.content,
              builder: (_, state) {
                final enabled =
                    state.title.isNotEmpty && state.content.isNotEmpty;
                return YakiGlassTextButton(
                  label: t.article_editor_next,
                  height: 36,
                  prominent: true,
                  enabled: enabled,
                  onTap: onNext,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
