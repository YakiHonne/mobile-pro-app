import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pull_down_button/pull_down_button.dart';

import '../../../logic/content_cubit/content_cubit.dart';
import '../../../utils/utils.dart';
import '../../widgets/app_icon.dart';

class ContentFilterRow extends StatelessWidget {
  const ContentFilterRow({super.key, required this.state});
  final ContentState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ContentCubit>();
    final theme = Theme.of(context);

    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          kDefaultPadding,
          kDefaultPadding,
          kDefaultPadding,
          kDefaultPadding / 2,
        ),
        child: Row(
          children: [
            _TabChip(
              label: context.t.content_tab_notes,
              selected: state.tab == ContentTab.notes,
              onTap: () => cubit.switchTab(ContentTab.notes),
            ),
            const SizedBox(width: kDefaultPadding / 2 - 2),
            _TabChip(
              label: context.t.content_tab_articles,
              selected: state.tab == ContentTab.articles,
              onTap: () => cubit.switchTab(ContentTab.articles),
            ),
            const Spacer(),
            if (state.tab == ContentTab.notes)
              _NoteFilterChip(state: state)
            else
              _ArticleFilterChip(state: state),
            const SizedBox(width: kDefaultPadding / 2 - 2),
            GestureDetector(
              onTap: () => cubit.refresh(),
              child: AppIcon(
                FeatureIcons.refresh,
                size: 18,
                color: theme.highlightColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TabChip extends StatelessWidget {
  const _TabChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding / 2 + 2,
          vertical: kDefaultPadding / 4,
        ),
        decoration: BoxDecoration(
          color: selected ? theme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(kDefaultPadding),
          border: Border.all(
            color: selected ? theme.primaryColor : theme.dividerColor,
          ),
        ),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: selected ? Colors.white : theme.highlightColor,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _NoteFilterChip extends StatelessWidget {
  const _NoteFilterChip({required this.state});
  final ContentState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<ContentCubit>();
    final isScheduled = state.noteFilter == ContentNoteFilter.scheduled;

    return PullDownButton(
      routeTheme: PullDownMenuRouteTheme(backgroundColor: theme.cardColor),
      itemBuilder: (_) => [
        PullDownMenuItem.selectable(
          title: context.t.content_filter_live,
          selected: !isScheduled,
          onTap: () => cubit.switchNoteFilter(ContentNoteFilter.live),
        ),
        PullDownMenuItem.selectable(
          title: context.t.content_filter_scheduled,
          selected: isScheduled,
          onTap: () => cubit.switchNoteFilter(ContentNoteFilter.scheduled),
        ),
      ],
      buttonBuilder: (_, showMenu) => _FilterButton(
        label: isScheduled
            ? context.t.content_filter_scheduled
            : context.t.content_filter_live,
        onTap: showMenu,
      ),
    );
  }
}

class _ArticleFilterChip extends StatelessWidget {
  const _ArticleFilterChip({required this.state});
  final ContentState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cubit = context.read<ContentCubit>();
    final isDrafts = state.articleFilter == ContentArticleFilter.drafts;

    return PullDownButton(
      routeTheme: PullDownMenuRouteTheme(backgroundColor: theme.cardColor),
      itemBuilder: (_) => [
        PullDownMenuItem.selectable(
          title: context.t.content_filter_published,
          selected: !isDrafts,
          onTap: () =>
              cubit.switchContentArticleFilter(ContentArticleFilter.published),
        ),
        PullDownMenuItem.selectable(
          title: context.t.content_filter_drafts,
          selected: isDrafts,
          onTap: () =>
              cubit.switchContentArticleFilter(ContentArticleFilter.drafts),
        ),
      ],
      buttonBuilder: (_, showMenu) => _FilterButton(
        label: isDrafts
            ? context.t.content_filter_drafts
            : context.t.content_filter_published,
        onTap: showMenu,
      ),
    );
  }
}

class _FilterButton extends StatelessWidget {
  const _FilterButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding / 2,
          vertical: kDefaultPadding / 4,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(kDefaultPadding),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.highlightColor,
              ),
            ),
            const SizedBox(width: kDefaultPadding / 4),
            AppIcon(
              FeatureIcons.arrowDown,
              size: 10,
              color: theme.highlightColor,
            ),
          ],
        ),
      ),
    );
  }
}
