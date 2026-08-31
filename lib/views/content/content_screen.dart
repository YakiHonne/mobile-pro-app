import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../logic/content_cubit/content_cubit.dart';
import '../../utils/utils.dart';
import '../main/home_screen.dart';
import 'widgets/article_card.dart';
import 'widgets/content_states.dart';
import 'widgets/filter_row.dart';
import 'widgets/note_card.dart';
import 'widgets/scheduled_note_card.dart';

class ContentScreen extends StatelessWidget {
  const ContentScreen({super.key, this.scrollController});

  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ContentCubit()..initialize(),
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
          child: CustomScrollView(
            controller: scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: SizedBox(height: insets?.topInset ?? 0),
              ),
              ContentFilterRow(state: state),
              if (state.isLoading &&
                  (state.tab == ContentTab.notes
                      ? state.notes.isEmpty
                      : state.articles.isEmpty))
                const ContentLoadingSliver()
              else if (_isEmpty(state))
                ContentEmptyState(state: state)
              else
                _ContentList(state: state),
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
}

class _ContentList extends StatelessWidget {
  const _ContentList({required this.state});
  final ContentState state;

  @override
  Widget build(BuildContext context) {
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
