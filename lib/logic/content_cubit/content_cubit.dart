import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../models/article_model.dart';
import '../../models/detailed_note_model.dart';
import '../../models/dvm_pending_pages_result.dart';
import '../../repositories/nostr_functions_repository.dart';
import '../../utils/utils.dart';

part 'content_state.dart';

const _kBatchSize = 50;

typedef ContentEventsFetcher =
    Future<List<Event>> Function({
      required String pubkey,
      required int kind,
      required int limit,
      int? until,
    });

class ContentCubit extends Cubit<ContentState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  ContentCubit({
    ContentEventsFetcher? fetchEvents,
    Future<List<DvmPendingItem>> Function()? fetchScheduledNotes,
    String? Function()? pubkey,
  }) : _fetchEvents = fetchEvents ?? _defaultFetchEvents,
       _fetchScheduled =
           fetchScheduledNotes ?? NostrFunctionsRepository.getScheduledNotes,
       _signerPubkey = pubkey ?? (() => currentSigner?.getPublicKey()),
       super(const ContentState());

  final ContentEventsFetcher _fetchEvents;
  final Future<List<DvmPendingItem>> Function() _fetchScheduled;
  final String? Function() _signerPubkey;

  static Future<List<Event>> _defaultFetchEvents({
    required String pubkey,
    required int kind,
    required int limit,
    int? until,
  }) => NostrFunctionsRepository.getEventsAsync(
    pubkeys: [pubkey],
    kinds: [kind],
    limit: limit,
    until: until,
  );

  String? _pubkey;
  int? _notesCursor;
  int? _articlesCursor;

  /// Bumped whenever the visible list is cleared or retargeted (tab, filter,
  /// refresh). A fetch that finishes under an older value answers a question
  /// nobody is asking any more and is dropped.
  int _requestId = 0;

  Future<void> initialize() async {
    _pubkey = _signerPubkey();
    if (_pubkey == null || _pubkey!.isEmpty) return;
    _requestId++;
    _notesCursor = null;
    _articlesCursor = null;
    emit(const ContentState(status: ContentStatus.loading));
    await _fetchCurrentTab();
  }

  Future<void> switchTab(ContentTab tab) async {
    if (state.tab == tab && state.status != ContentStatus.idle) return;
    _requestId++;
    emit(
      state.copyWith(tab: tab, status: ContentStatus.loading, hasMore: true),
    );
    await _fetchCurrentTab();
  }

  Future<void> switchNoteFilter(ContentNoteFilter filter) async {
    if (state.noteFilter == filter) return;

    final wasScheduled = state.noteFilter == ContentNoteFilter.scheduled;
    final isScheduled = filter == ContentNoteFilter.scheduled;

    // live <-> premium read the same underlying notes list; just swap the
    // client-side view instead of discarding paged-in data.
    if (!wasScheduled && !isScheduled) {
      emit(state.copyWith(noteFilter: filter));
      return;
    }

    _requestId++;
    emit(
      state.copyWith(
        noteFilter: filter,
        status: ContentStatus.loading,
        hasMore: !isScheduled,
        notes: [],
      ),
    );

    if (isScheduled) {
      await _fetchScheduledNotes();
    } else {
      _notesCursor = null;
      await _fetchNotes();
    }
  }

  Future<void> switchContentArticleFilter(ContentArticleFilter filter) async {
    if (state.articleFilter == filter) return;

    final wasDraft = state.articleFilter == ContentArticleFilter.drafts;
    final isDraft = filter == ContentArticleFilter.drafts;

    // published <-> premium both read published (non-draft) articles; just
    // swap the client-side view instead of discarding paged-in data.
    if (wasDraft == isDraft) {
      emit(state.copyWith(articleFilter: filter));
      return;
    }

    _requestId++;
    _articlesCursor = null;
    emit(
      state.copyWith(
        articleFilter: filter,
        articles: [],
        status: ContentStatus.loading,
        hasMore: true,
      ),
    );
    await _fetchArticles(reset: true);
  }

  Future<void> loadMore() async {
    if (state.isLoading || !state.hasMore) return;
    if (state.tab == ContentTab.notes &&
        state.noteFilter == ContentNoteFilter.scheduled) {
      return;
    }
    emit(state.copyWith(status: ContentStatus.loading));
    await _fetchCurrentTab();
  }

  Future<void> refresh() async {
    _pubkey = _signerPubkey();
    if (_pubkey == null || _pubkey!.isEmpty) return;
    _requestId++;
    _notesCursor = null;
    _articlesCursor = null;
    emit(
      state.copyWith(
        status: ContentStatus.loading,
        notes: [],
        scheduledNotes: [],
        articles: [],
        hasMore: true,
        deletedIds: {},
      ),
    );
    await _fetchCurrentTab();
  }

  void markDeleted(String id) {
    emit(state.copyWith(deletedIds: {...state.deletedIds, id}));
  }

  Future<void> _fetchCurrentTab() async {
    if (state.tab == ContentTab.notes) {
      if (state.noteFilter == ContentNoteFilter.scheduled) {
        await _fetchScheduledNotes();
      } else {
        await _fetchNotes();
      }
    } else {
      await _fetchArticles();
    }
  }

  /// Runs a fetch for the current request. A throw becomes the error state —
  /// unless the request was superseded, in which case the failure is moot.
  Future<void> _guarded(Future<void> Function(int requestId) body) async {
    final requestId = _requestId;
    try {
      await body(requestId);
    } catch (e) {
      lg.i('ContentCubit fetch failed: $e');
      if (requestId == _requestId) {
        emit(state.copyWith(status: ContentStatus.error));
      }
    }
  }

  Future<void> _fetchNotes() => _guarded((requestId) async {
    if (_pubkey == null) return;

    final events = await _fetchEvents(
      pubkey: _pubkey!,
      kind: EventKind.TEXT_NOTE,
      limit: _kBatchSize,
      until: _notesCursor,
    );
    if (requestId != _requestId) return;

    final sorted = [...events]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    if (sorted.isNotEmpty) {
      _notesCursor = sorted.last.createdAt - 1;
    }

    final mapped = sorted.map(DetailedNoteModel.fromEvent).toList();
    final merged = [...state.notes, ...mapped];
    emit(
      state.copyWith(
        status: ContentStatus.loaded,
        notes: merged,
        hasMore: sorted.length >= _kBatchSize,
      ),
    );
  });

  Future<void> _fetchScheduledNotes() => _guarded((requestId) async {
    final items = await _fetchScheduled();
    if (requestId != _requestId) return;
    emit(
      state.copyWith(
        status: ContentStatus.loaded,
        scheduledNotes: items,
        hasMore: false,
      ),
    );
  });

  Future<void> _fetchArticles({bool reset = false}) =>
      _guarded((requestId) async {
        if (_pubkey == null) return;

        final isDraft = state.articleFilter == ContentArticleFilter.drafts;
        final kind = isDraft ? EventKind.LONG_FORM_DRAFT : EventKind.LONG_FORM;

        final events = await _fetchEvents(
          pubkey: _pubkey!,
          kind: kind,
          limit: _kBatchSize,
          until: _articlesCursor,
        );
        if (requestId != _requestId) return;

        final sorted = [...events]
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

        if (sorted.isNotEmpty) {
          _articlesCursor = sorted.last.createdAt - 1;
        }

        final mapped = sorted
            .map((e) => Article.fromEvent(e, isDraft: isDraft))
            .toList();
        final existing = reset ? <Article>[] : state.articles;
        final merged = [...existing, ...mapped];

        emit(
          state.copyWith(
            status: ContentStatus.loaded,
            articles: merged,
            hasMore: sorted.length >= _kBatchSize,
          ),
        );
      });


  Future<bool> deleteNote(DetailedNoteModel note) async {
    final ok = await NostrFunctionsRepository.deleteEvent(
      eventId: note.id,
      relyOnUnsentEvents: false,
    );
    if (ok) markDeleted(note.id);
    return ok;
  }

  Future<bool> deleteArticle(Article article) async {
    final kind = article.isDraft
        ? EventKind.LONG_FORM_DRAFT
        : EventKind.LONG_FORM;
    final aTag = '$kind:${article.pubkey}:${article.identifier}';
    final ok = await NostrFunctionsRepository.deleteEvent(
      eventId: article.id,
      aTag: aTag,
      relyOnUnsentEvents: false,
    );
    if (ok) markDeleted(article.id);
    return ok;
  }
}
