import '../../../utils/theme/no_hover_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pull_down_button/pull_down_button.dart';

import '../../../logic/content_cubit/content_cubit.dart';
import '../../../utils/utils.dart';
import '../../../utils/desktop_platform.dart';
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
        child: isDesktopPlatform
            ? Wrap(
                spacing: kDefaultPadding / 2 - 2,
                runSpacing: kDefaultPadding / 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: _controls(context, cubit, theme, desktop: true),
              )
            : Row(children: _controls(context, cubit, theme)),
      ),
    );
  }

  List<Widget> _controls(
    BuildContext context,
    ContentCubit cubit,
    ThemeData theme, {
    bool desktop = false,
  }) => [
    _TabChip(
      label: context.t.content_tab_notes,
      selected: state.tab == ContentTab.notes,
      onTap: () => cubit.switchTab(ContentTab.notes),
    ),
    if (!desktop) const SizedBox(width: kDefaultPadding / 2 - 2),
    _TabChip(
      label: context.t.content_tab_articles,
      selected: state.tab == ContentTab.articles,
      onTap: () => cubit.switchTab(ContentTab.articles),
    ),
    if (!desktop) const Spacer(),
    if (state.tab == ContentTab.notes)
      _NoteFilterChip(state: state)
    else
      _ArticleFilterChip(state: state),
    if (!desktop) const SizedBox(width: kDefaultPadding / 2 - 2),
    if (desktop)
      Semantics(
        container: true,
        button: true,
        label: context.t.desktopRefreshContent,
        onTap: () => cubit.refresh(),
        child: ExcludeSemantics(
          child: IconButton(
            tooltip: context.t.desktopRefreshContent,
            onPressed: () => cubit.refresh(),
            icon: AppIcon(
              FeatureIcons.refresh,
              size: 18,
              color: theme.primaryColorDark,
            ),
          ),
        ),
      )
    else
      GestureDetector(
        onTap: () => cubit.refresh(),
        child: Container(
          height: 32,
          width: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(kDefaultPadding),
            border: Border.all(color: theme.dividerColor),
          ),
          child: AppIcon(
            FeatureIcons.refresh,
            size: 18,
            color: theme.highlightColor,
          ),
        ),
      ),
  ];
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
    if (isDesktopPlatform) {
      final foreground = theme.primaryColorDark;
      return Semantics(
        selected: selected,
        child: TextButton(
          onPressed: onTap,
          style:
              TextButton.styleFrom(
                    foregroundColor: foreground,
                    backgroundColor: selected
                        ? theme.cardColor
                        : theme.scaffoldBackgroundColor,
                    side: BorderSide(color: theme.dividerColor),
                    minimumSize: const Size(0, 44),
                    visualDensity: VisualDensity.standard,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: theme.textTheme.labelLarge,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  )
                  .copyWith(
                    overlayColor: noHoverOverlay(
                      Theme.of(context).colorScheme.onSurface,
                    ),
                  )
                  .copyWith(
                    backgroundBuilder: (context, states, child) => DecoratedBox(
                      decoration: BoxDecoration(
                        color: selected
                            ? theme.cardColor
                            : theme.scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: states.contains(WidgetState.focused)
                              ? theme.primaryColorDark
                              : theme.dividerColor,
                          width: states.contains(WidgetState.focused) ? 2 : .5,
                        ),
                      ),
                      child: child,
                    ),
                  ),
          child: Text(label),
        ),
      );
    }
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: 32,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: kDefaultPadding / 2 + 2,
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
    final filter = state.noteFilter;

    return PullDownButton(
      routeTheme: PullDownMenuRouteTheme(backgroundColor: theme.cardColor),
      itemBuilder: (_) => [
        PullDownMenuItem.selectable(
          title: context.t.content_filter_live,
          selected: filter == ContentNoteFilter.live,
          onTap: () => cubit.switchNoteFilter(ContentNoteFilter.live),
        ),
        PullDownMenuItem.selectable(
          title: context.t.content_filter_scheduled,
          selected: filter == ContentNoteFilter.scheduled,
          onTap: () => cubit.switchNoteFilter(ContentNoteFilter.scheduled),
        ),
        PullDownMenuItem.selectable(
          title: context.t.content_filter_premium,
          selected: filter == ContentNoteFilter.premium,
          onTap: () => cubit.switchNoteFilter(ContentNoteFilter.premium),
        ),
      ],
      buttonBuilder: (_, showMenu) => _FilterButton(
        label: switch (filter) {
          ContentNoteFilter.scheduled => context.t.content_filter_scheduled,
          ContentNoteFilter.premium => context.t.content_filter_premium,
          ContentNoteFilter.live => context.t.content_filter_live,
        },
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
    final filter = state.articleFilter;

    return PullDownButton(
      routeTheme: PullDownMenuRouteTheme(backgroundColor: theme.cardColor),
      itemBuilder: (_) => [
        PullDownMenuItem.selectable(
          title: context.t.content_filter_published,
          selected: filter == ContentArticleFilter.published,
          onTap: () =>
              cubit.switchContentArticleFilter(ContentArticleFilter.published),
        ),
        PullDownMenuItem.selectable(
          title: context.t.content_filter_drafts,
          selected: filter == ContentArticleFilter.drafts,
          onTap: () =>
              cubit.switchContentArticleFilter(ContentArticleFilter.drafts),
        ),
        PullDownMenuItem.selectable(
          title: context.t.content_filter_premium,
          selected: filter == ContentArticleFilter.premium,
          onTap: () =>
              cubit.switchContentArticleFilter(ContentArticleFilter.premium),
        ),
      ],
      buttonBuilder: (_, showMenu) => _FilterButton(
        label: switch (filter) {
          ContentArticleFilter.drafts => context.t.content_filter_drafts,
          ContentArticleFilter.premium => context.t.content_filter_premium,
          ContentArticleFilter.published => context.t.content_filter_published,
        },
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
    if (isDesktopPlatform) {
      return OutlinedButton(
        onPressed: onTap,
        style:
            OutlinedButton.styleFrom(
                  foregroundColor: theme.primaryColorDark,
                  side: BorderSide(color: theme.primaryColorDark),
                  minimumSize: const Size(0, 44),
                  visualDensity: VisualDensity.standard,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: theme.textTheme.labelLarge,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                )
                .copyWith(
                  overlayColor: noHoverOverlay(
                    Theme.of(context).colorScheme.onSurface,
                  ),
                )
                .copyWith(
                  side: WidgetStateProperty.resolveWith(
                    (states) => BorderSide(
                      color: theme.primaryColorDark,
                      width: states.contains(WidgetState.focused) ? 3 : 1,
                    ),
                  ),
                ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(child: Text(label, softWrap: true)),
            const SizedBox(width: kDefaultPadding / 4),
            AppIcon(
              FeatureIcons.arrowDown,
              size: 10,
              color: theme.primaryColorDark,
            ),
          ],
        ),
      );
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 32,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: kDefaultPadding / 2),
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
