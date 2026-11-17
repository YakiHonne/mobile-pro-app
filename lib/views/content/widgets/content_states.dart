import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../../logic/content_cubit/content_cubit.dart';
import '../../../utils/desktop_platform.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class ContentLoadingSliver extends StatelessWidget {
  const ContentLoadingSliver({super.key});

  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      child: Center(
        child: SpinKitCircle(color: Theme.of(context).primaryColor, size: 32),
      ),
    );
  }
}

class ContentEmptyState extends StatelessWidget {
  const ContentEmptyState({super.key, required this.state});
  final ContentState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = state.tab == ContentTab.notes
        ? context.t.content_empty_notes
        : state.articleFilter == ContentArticleFilter.published
        ? context.t.content_empty_articles
        : context.t.content_empty_drafts;

    return SliverFillRemaining(
      hasScrollBody: !isDesktopPlatform,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              FeatureIcons.selfArticles,
              size: 40,
              color: isDesktopPlatform
                  ? theme.primaryColorDark
                  : theme.highlightColor,
            ),
            const SizedBox(height: kDefaultPadding / 2 + 2),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: isDesktopPlatform
                    ? theme.primaryColorDark
                    : theme.highlightColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ContentLoadMoreRow extends StatefulWidget {
  const ContentLoadMoreRow({super.key, required this.state});
  final ContentState state;

  @override
  State<ContentLoadMoreRow> createState() => _ContentLoadMoreRowState();
}

class _ContentLoadMoreRowState extends State<ContentLoadMoreRow> {
  @override
  void initState() {
    super.initState();
    if (widget.state.hasMore &&
        !widget.state.isLoading &&
        widget.state.status != ContentStatus.error) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.read<ContentCubit>().loadMore();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (widget.state.isLoading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: kDefaultPadding),
        child: Center(
          child: SpinKitCircle(color: theme.primaryColor, size: 24),
        ),
      );
    }
    if (!widget.state.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: kDefaultPadding),
        child: Center(
          child: Text(
            context.t.content_all_loaded,
            style: theme.textTheme.bodySmall?.copyWith(
              color: isDesktopPlatform
                  ? theme.primaryColorDark
                  : theme.highlightColor,
            ),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}
