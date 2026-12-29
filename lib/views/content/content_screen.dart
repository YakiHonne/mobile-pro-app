import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../../logic/content_cubit/content_cubit.dart';
import '../../utils/utils.dart';
import '../../utils/desktop_platform.dart';
import '../main/home_screen.dart';
import 'widgets/article_card.dart';
import 'widgets/content_states.dart';
import 'widgets/filter_row.dart';
import 'widgets/note_card.dart';
import 'widgets/scheduled_note_card.dart';

// Not `isDesktopPlatform`: this one can be overridden in widget tests.
bool get _isDesktop => switch (defaultTargetPlatform) {
  TargetPlatform.macOS ||
  TargetPlatform.windows ||
  TargetPlatform.linux => true,
  _ => false,
};

class ContentScreen extends StatelessWidget {
  const ContentScreen({
    super.key,
    this.scrollController,
    this.initialArticles = false,
    this.createCubit,
  });

  final ScrollController? scrollController;
  final bool initialArticles;
  final ContentCubit Function()? createCubit;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => (createCubit?.call() ?? ContentCubit())
        ..initialize(
          initialTab: initialArticles ? ContentTab.articles : ContentTab.notes,
        ),
      child: _ContentView(scrollController: scrollController),
    );
  }
}

class _ContentView extends StatelessWidget {
  const _ContentView({this.scrollController});

  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    final insets = HomeNav.maybeOf(context);

    return BlocBuilder<ContentCubit, ContentState>(
      builder: (context, state) {
        return ReadableColumn(
          maxWidth: isDesktopPlatform ? 1200 : 720,
          child: CustomScrollView(
            controller: scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(height: insets?.topInset ?? 0),
              ),
              if (isDesktopPlatform && state.status == ContentStatus.idle)
                SliverFillRemaining(
                  child: Center(
                    child: Text(context.t.login_chooseSignInMethod),
                  ),
                )
              else ...[
                ContentFilterRow(state: state),
                if (isDesktopPlatform && state.status != ContentStatus.idle)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                      child: Text(context.t.desktopContentMayBeIncomplete),
                    ),
                  ),
                if (_isDesktop && state.status == ContentStatus.error)
                  _ContentErrorRow(
                    onRetry: () => context.read<ContentCubit>().refresh(),
                  ),
                if (state.isLoading &&
                    (state.tab == ContentTab.notes
                        ? state.notes.isEmpty
                        : state.articles.isEmpty))
                  const ContentLoadingSliver()
                else if (_isEmpty(state) && state.status != ContentStatus.error)
                  ContentEmptyState(state: state)
                else if (!_isEmpty(state))
                  _ContentList(state: state),
                // Below the list on phones: that is where a failed "load more"
                // leaves the reader.
                if (!_isDesktop && state.status == ContentStatus.error)
                  _ContentErrorRow(
                    onRetry: () => _canResume(state)
                        ? context.read<ContentCubit>().loadMore()
                        : context.read<ContentCubit>().refresh(),
                  ),
              ],
              SliverToBoxAdapter(
                child: SizedBox(height: insets?.bottomInset ?? 100),
              ),
            ],
          ),
        );
      },
    );
  }

  bool _isEmpty(ContentState state) {
    if (state.isLoading) return false;
    // A filtered view (e.g. premium) can hide every item in the current
    // batch while more remain to page in — keep the load-more row mounted.
    if (state.hasMore) return false;
    if (state.tab == ContentTab.notes) {
      return state.noteFilter == ContentNoteFilter.scheduled
          ? state.visibleScheduledNotes.isEmpty
          : state.visibleNotes.isEmpty;
    }
    return state.visibleArticles.isEmpty;
  }

  /// Whether a retry can page on from the items already shown, which
  /// `refresh` would clear on phones.
  bool _canResume(ContentState state) {
    if (!state.hasMore) return false;
    if (state.tab == ContentTab.articles) return state.articles.isNotEmpty;
    return state.noteFilter != ContentNoteFilter.scheduled &&
        state.notes.isNotEmpty;
  }
}

class _ContentErrorRow extends StatelessWidget {
  const _ContentErrorRow({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(child: Text(context.t.desktopContentLoadError)),
            TextButton(onPressed: onRetry, child: Text(context.t.sub_retry)),
          ],
        ),
      ),
    );
  }
}

class _ContentList extends StatelessWidget {
  const _ContentList({required this.state});
  final ContentState state;

  @override
  Widget build(BuildContext context) {
    if (isDesktopPlatform) return _DesktopContentGrid(state: state);
    if (state.tab == ContentTab.notes) {
      if (state.noteFilter == ContentNoteFilter.scheduled) {
        final items = state.visibleScheduledNotes;
        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) => Padding(
              padding: EdgeInsets.fromLTRB(
                kDefaultPadding,
                index == 0 ? kDefaultPadding / 2 : 0,
                kDefaultPadding,
                kDefaultPadding / 2,
              ),
              child: ScheduledNoteCard(item: items[index]),
            ),
            childCount: items.length,
          ),
        );
      }
      final items = state.visibleNotes;
      return SliverList(
        delegate: SliverChildBuilderDelegate((context, index) {
          if (index < items.length) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                kDefaultPadding,
                index == 0 ? kDefaultPadding / 2 : 0,
                kDefaultPadding,
                kDefaultPadding / 2,
              ),
              child: NoteCard(note: items[index]),
            );
          }
          return ContentLoadMoreRow(state: state);
        }, childCount: items.length + 1),
      );
    }

    final items = state.visibleArticles;
    return SliverList(
      delegate: SliverChildBuilderDelegate((context, index) {
        if (index < items.length) {
          return Padding(
            padding: EdgeInsets.fromLTRB(
              kDefaultPadding,
              index == 0 ? kDefaultPadding / 2 : 0,
              kDefaultPadding,
              kDefaultPadding / 2,
            ),
            child: ArticleCard(article: items[index]),
          );
        }
        return ContentLoadMoreRow(state: state);
      }, childCount: items.length + 1),
    );
  }
}

/// Uses the sibling desktop dashboard's pane-width and text-scale grid rule.
class _DesktopContentGrid extends StatelessWidget {
  const _DesktopContentGrid({required this.state});
  final ContentState state;

  @override
  Widget build(BuildContext context) {
    final scheduled =
        state.tab == ContentTab.notes &&
        state.noteFilter == ContentNoteFilter.scheduled;
    final itemCount = state.tab == ContentTab.articles
        ? state.visibleArticles.length
        : scheduled
        ? state.visibleScheduledNotes.length
        : state.visibleNotes.length;
    return SliverMainAxisGroup(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            kDefaultPadding,
            kDefaultPadding / 2,
            kDefaultPadding,
            0,
          ),
          sliver: SliverLayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(
                context,
              ).scale(1).clamp(1.0, 2.0);
              final columns =
                  ((constraints.crossAxisExtent + 10) / (360 * scale + 10))
                      .floor()
                      .clamp(1, 2);
              return SliverMasonryGrid.count(
                crossAxisCount: columns,
                crossAxisSpacing: kDefaultPadding / 2,
                mainAxisSpacing: kDefaultPadding / 2,
                childCount: itemCount,
                itemBuilder: (context, index) {
                  if (state.tab == ContentTab.articles) {
                    return ArticleCard(article: state.visibleArticles[index]);
                  }
                  if (scheduled) {
                    return ScheduledNoteCard(
                      item: state.visibleScheduledNotes[index],
                    );
                  }
                  return NoteCard(note: state.visibleNotes[index]);
                },
              );
            },
          ),
        ),
        if (!scheduled)
          SliverToBoxAdapter(child: ContentLoadMoreRow(state: state)),
      ],
    );
  }
}
