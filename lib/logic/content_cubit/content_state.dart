part of 'content_cubit.dart';

enum ContentTab { notes, articles }

enum ContentNoteFilter { live, scheduled, premium }

enum ContentArticleFilter { published, drafts, premium }

enum ContentStatus { idle, loading, loaded, error }

class ContentState extends Equatable {
  const ContentState({
    this.status = ContentStatus.idle,
    this.tab = ContentTab.notes,
    this.noteFilter = ContentNoteFilter.live,
    this.articleFilter = ContentArticleFilter.published,
    this.notes = const [],
    this.scheduledNotes = const [],
    this.articles = const [],
    this.hasMore = true,
    this.deletedIds = const {},
  });

  final ContentStatus status;
  final ContentTab tab;
  final ContentNoteFilter noteFilter;
  final ContentArticleFilter articleFilter;
  final List<DetailedNoteModel> notes;
  final List<DvmPendingItem> scheduledNotes;
  final List<Article> articles;
  final bool hasMore;
  final Set<String> deletedIds;

  bool get isLoading => status == ContentStatus.loading;

  List<DetailedNoteModel> get visibleNotes => notes
      .where((e) => !deletedIds.contains(e.id))
      .where((e) => noteFilter != ContentNoteFilter.premium || e.isPaid)
      .toList();

  List<DvmPendingItem> get visibleScheduledNotes =>
      scheduledNotes.where((e) => !deletedIds.contains(e.noteId)).toList();

  List<Article> get visibleArticles => articles
      .where((e) => !deletedIds.contains(e.id))
      .where((e) => articleFilter != ContentArticleFilter.premium || e.isPremium)
      .toList();

  ContentState copyWith({
    ContentStatus? status,
    ContentTab? tab,
    ContentNoteFilter? noteFilter,
    ContentArticleFilter? articleFilter,
    List<DetailedNoteModel>? notes,
    List<DvmPendingItem>? scheduledNotes,
    List<Article>? articles,
    bool? hasMore,
    Set<String>? deletedIds,
  }) {
    return ContentState(
      status: status ?? this.status,
      tab: tab ?? this.tab,
      noteFilter: noteFilter ?? this.noteFilter,
      articleFilter: articleFilter ?? this.articleFilter,
      notes: notes ?? this.notes,
      scheduledNotes: scheduledNotes ?? this.scheduledNotes,
      articles: articles ?? this.articles,
      hasMore: hasMore ?? this.hasMore,
      deletedIds: deletedIds ?? this.deletedIds,
    );
  }

  @override
  List<Object?> get props => [
    status,
    tab,
    noteFilter,
    articleFilter,
    notes,
    scheduledNotes,
    articles,
    hasMore,
    deletedIds,
  ];
}
