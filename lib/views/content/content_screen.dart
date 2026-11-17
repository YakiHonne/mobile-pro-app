import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../logic/content_cubit/content_cubit.dart';
import '../../utils/utils.dart';
import '../../utils/desktop_platform.dart';
import '../main/home_screen.dart';
import 'widgets/article_card.dart';
import 'widgets/content_states.dart';
import 'widgets/filter_row.dart';
import 'widgets/note_card.dart';
import 'widgets/scheduled_note_card.dart';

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
                if (isDesktopPlatform && state.status == ContentStatus.error)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(context.t.desktopContentLoadError),
                          ),
                          TextButton(
                            onPressed: () =>
                                context.read<ContentCubit>().refresh(),
                            child: Text(context.t.sub_retry),
                          ),
                        ],
                      ),
                    ),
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
