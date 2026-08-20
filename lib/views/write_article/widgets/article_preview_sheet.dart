import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../logic/write_article_cubit/write_article_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/dotted_container.dart';
import '../../widgets/mark_down_widget.dart';

class ArticlePreviewSheet extends StatelessWidget {
  const ArticlePreviewSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return BlocBuilder<WriteArticleCubit, WriteArticleState>(
      builder: (_, state) => DraggableScrollableSheet(
        initialChildSize: 1,
        minChildSize: 0.6,
        maxChildSize: 1,
        expand: false,
        builder: (context, scrollController) => Column(
          children: [
            const ModalBottomSheetHandle(),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(
                  kDefaultPadding,
                  kDefaultPadding / 2,
                  kDefaultPadding,
                  kDefaultPadding,
                ),
                children: [
                  if (state.title.isNotEmpty) ...[
                    Text(
                      state.title,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: kDefaultPadding),
                  ],
                  MarkDownWidget(
                    content: state.content,
                    onLinkClicked: (link) => openWebPage(url: link),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
