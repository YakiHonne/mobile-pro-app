import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/services/schedule_dvm_service.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../../models/article_model.dart';
import '../../models/detailed_note_model.dart';
import '../../repositories/nostr_functions_repository.dart';
import '../../utils/utils.dart';
import '../../utils/desktop_platform.dart';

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

  /// Bumped by every fetch. A response that finishes under an older value, or
  /// for another account, is dropped.
  int _requestId = 0;

  bool _requestCurrent(int request, String owner) =>
      !isClosed &&
      request == _requestId &&
      owner == _pubkey &&
      owner == _signerPubkey();

  @override
  Future<void> close() {
    _requestId++;
    return super.close();
  }

  Future<void> initialize({ContentTab initialTab = ContentTab.notes}) async {
    _pubkey = _signerPubkey();
    if (_pubkey == null || _pubkey!.isEmpty) {
      _requestId++;
      emit(ContentState(tab: initialTab));
      return;
    }
    _notesCursor = null;
    _articlesCursor = null;
    emit(ContentState(status: ContentStatus.loading, tab: initialTab));
    await _fetchCurrentTab();
  }

  Future<void> switchTab(ContentTab tab) async {
    if (state.tab == tab && state.status != ContentStatus.idle) return;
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

    emit(
      state.copyWith(
        noteFilter: filter,
        status: ContentStatus.loading,
        hasMore: !isScheduled,
        notes: [],
      ),
    );

    if (isScheduled) {
      await _fetchCurrentTab();
    } else {
      _notesCursor = null;
      await _fetchCurrentTab();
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

    _articlesCursor = null;
    emit(
      state.copyWith(
        articleFilter: filter,
        articles: [],
        status: ContentStatus.loading,
        hasMore: true,
      ),
    );
    await _fetchCurrentTab(reset: true);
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
    final previousOwner = _pubkey;
    _pubkey = _signerPubkey();
    if (_pubkey == null || _pubkey!.isEmpty) {
      if (isDesktopPlatform) {
        _requestId++;
        emit(ContentState(tab: state.tab));
      }
      return;
    }
    final retain = isDesktopPlatform && previousOwner == _pubkey;
    _notesCursor = null;
    _articlesCursor = null;
    emit(
      state.copyWith(
        status: ContentStatus.loading,
        notes: retain ? state.notes : [],
        scheduledNotes: retain ? state.scheduledNotes : [],
        articles: retain ? state.articles : [],
        hasMore: true,
        deletedIds: {},
      ),
    );
    await _fetchCurrentTab(reset: isDesktopPlatform);
  }

  void markDeleted(String id) {
    emit(state.copyWith(deletedIds: {...state.deletedIds, id}));
  }

  Future<void> _fetchCurrentTab({bool reset = false}) async {
    final request = ++_requestId;
    final owner = _pubkey;
    if (owner == null) return;
    try {
      if (state.tab == ContentTab.notes) {
        if (state.noteFilter == ContentNoteFilter.scheduled) {
          await _fetchScheduledNotes(request, owner);
        } else {
          await _fetchNotes(request, owner, reset: reset);
        }
      } else {
        await _fetchArticles(request, owner, reset: reset);
      }
    } catch (e) {
      lg.i('ContentCubit fetch failed: $e');
      if (_requestCurrent(request, owner)) {
        emit(state.copyWith(status: ContentStatus.error));
      }
    }
  }

  Future<void> _fetchNotes(
    int request,
    String owner, {
    bool reset = false,
  }) async {
    final events = await _fetchEvents(
      pubkey: owner,
      kind: EventKind.TEXT_NOTE,
      limit: _kBatchSize,
      until: _notesCursor,
    );
    if (!_requestCurrent(request, owner)) return;
    final sorted = [...events]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (sorted.isNotEmpty) _notesCursor = sorted.last.createdAt - 1;
    final mapped = sorted.map(DetailedNoteModel.fromEvent).toList();
    emit(
      state.copyWith(
        status: ContentStatus.loaded,
        notes: [...(reset ? <DetailedNoteModel>[] : state.notes), ...mapped],
        hasMore: sorted.length >= _kBatchSize,
      ),
    );
  }

  Future<void> _fetchScheduledNotes(int request, String owner) async {
    final items = await _fetchScheduled();
    if (!_requestCurrent(request, owner)) return;
    emit(
      state.copyWith(
        status: ContentStatus.loaded,
        scheduledNotes: items,
        hasMore: false,
      ),
    );
  }

  Future<void> _fetchArticles(
    int request,
    String owner, {
    bool reset = false,
  }) async {
    final isDraft = state.articleFilter == ContentArticleFilter.drafts;
    final kind = isDraft ? EventKind.LONG_FORM_DRAFT : EventKind.LONG_FORM;
    final events = await _fetchEvents(
      pubkey: owner,
      kind: kind,
      limit: _kBatchSize,
      until: _articlesCursor,
    );
    if (!_requestCurrent(request, owner)) return;
    final sorted = [...events]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (sorted.isNotEmpty) _articlesCursor = sorted.last.createdAt - 1;
    final mapped = sorted
        .map((e) => Article.fromEvent(e, isDraft: isDraft))
        .toList();
    final existing = reset ? <Article>[] : state.articles;
    emit(
      state.copyWith(
        status: ContentStatus.loaded,
        articles: [...existing, ...mapped],
        hasMore: sorted.length >= _kBatchSize,
      ),
    );
  }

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
