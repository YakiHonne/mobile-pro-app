import 'dart:async';
import 'dart:io';

// The disposable test database uses the Drift version supplied by nostr_core_enhanced.
// ignore: depend_on_referenced_packages
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations, QuillController, QuillEditor;
import 'package:nostr_core_enhanced/models/user_drafts.dart';
import 'package:nostr_core_enhanced/db/drift_database.dart';
import 'package:nostr_core_enhanced/db/nostr_cache_manager.dart';
import 'package:yaki_pro/desktop/account_draft_coordinator.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/services/schedule_dvm_service.dart';
import 'package:yaki_pro/desktop/workspace/desktop_content_workspace.dart';
import 'package:yaki_pro/desktop/workspace/desktop_account_scope.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/utils/utils.dart' show FeatureIcons;
import 'package:flutter/services.dart';
import 'package:yaki_pro/logic/content_cubit/content_cubit.dart';
import 'package:yaki_pro/logic/ask_ai_cubit/ask_ai_cubit.dart';
import 'package:yaki_pro/logic/metadata_cubit/metadata_cubit.dart';
import 'package:yaki_pro/models/article_model.dart';
import 'package:yaki_pro/models/detailed_note_model.dart';
import 'package:yaki_pro/views/content/content_screen.dart';
import 'package:yaki_pro/views/content/widgets/content_states.dart';
import 'package:yaki_pro/views/content/widgets/article_card.dart';
import 'package:yaki_pro/views/content/widgets/note_card.dart';
import 'package:yaki_pro/views/content/widgets/scheduled_note_card.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/repositories/nostr_data_repository.dart';
import 'package:yaki_pro/views/write_article/article_editor_screen.dart';
import 'package:yaki_pro/views/write_article/article_publish_sheet.dart';
import 'package:yaki_pro/views/write_article/widgets/article_preview_sheet.dart';

class FixtureSigner implements EventSigner {
  FixtureSigner([this.key = 'synthetic-account']);
  final String key;
  @override
  String getPublicKey() => key;
  @override
  bool canSign() => true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FixtureDraftRepository extends NostrDataRepository {
  FixtureDraftRepository() {
    userDrafts = UserDrafts(
      pubkey: 'synthetic-account',
      articleDraft: '',
      noteDraft: '',
      replies: {},
      smartWidgetsDraft: {},
    );
  }
  @override
  int get draftGeneration => 1;
  @override
  bool ownsDesktopDraft(int generation, String? pubkey) =>
      generation == 1 && pubkey == 'synthetic-account';
  @override
  void saveArticleDraft({required String article}) {
    userDrafts!.articleDraft = article;
  }
}

class FixtureContentCubit extends ContentCubit {
  static int created = 0;
  static int closed = 0;
  int retries = 0;
  void fail() => emit(state.copyWith(status: ContentStatus.error));
  void show(ContentState next) => emit(next);
  @override
  Future<void> refresh() async {
    retries++;
    emit(state.copyWith(status: ContentStatus.loaded));
  }

  FixtureContentCubit() {
    created++;
  }

  @override
  Future<void> initialize({ContentTab initialTab = ContentTab.notes}) async {
    final now = DateTime(2025);
    emit(
      ContentState(
        status: ContentStatus.loaded,
        tab: ContentTab.articles,
        articleFilter: ContentArticleFilter.drafts,
        hasMore: false,
        articles: [
          Article(
            id: 'fixture',
            identifier: 'draft',
            pubkey: 'synthetic-account',
            title: 'Remote fixture draft',
            summary: '',
            image: '',
            createdAt: now,
            publishedAt: now,
            client: '',
            content: 'Fixture body',
            hashTags: const [],
            isSensitive: false,
            isDraft: true,
            relays: const {},
            zapsSplits: const [],
            pTags: const [],
            stringifiedEvent: '',
          ),
        ],
      ),
    );
  }

  @override
  Future<void> close() {
    closed++;
    return super.close();
  }
}

class OfflineMetadataCubit extends MetadataCubit {
  @override
  void requestMetadata(String pubkey) {}
}

Future<void> openArticleEditor(WidgetTester tester) async {
  await tester.tap(find.byTooltip(t.write_picker_title));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t.write_picker_article_title));
  await tester.pumpAndSettle();
}

/// The title is asked for in the publish sheet, once there is a text.
Future<void> enterArticleTitle(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(t.article_editor_next));
  await tester.pumpAndSettle();
  await tester.tap(find.text(t.article_editor_next));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).first, title);
  await tester.pump();
  await tester.sendKeyEvent(LogicalKeyboardKey.escape);
  await tester.pumpAndSettle();
  expect(find.byType(ArticlePublishSheet), findsNothing);
}

QuillController articleController(WidgetTester tester) =>
    tester.widget<QuillEditor>(find.byType(QuillEditor)).controller;

void main() {
  setUp(() => metadataCubit = OfflineMetadataCubit());
  testWidgets('desktop article body opens without a title field', (
    tester,
  ) async {
    currentSigner = FixtureSigner();
    nostrRepository = FixtureDraftRepository();
    addTearDown(() => currentSigner = null);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: const ArticleEditorScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(QuillEditor), findsOneWidget);
    expect(
      tester.getTopLeft(find.byTooltip(t.energy_mapper_close)).dx,
      lessThan(20),
    );
    expect(
      tester.getTopLeft(find.text(t.article_editor_next)).dx,
      greaterThan(500),
    );
    expect(find.byTooltip(t.article_editor_tag_user), findsNothing);
    await tester.tap(find.byTooltip('More'));
    await tester.pump();
    expect(find.byTooltip(t.article_editor_tag_user), findsOneWidget);
    await tester.tap(find.byTooltip('Less'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    tester
        .widget<QuillEditor>(find.byType(QuillEditor))
        .controller
        .replaceText(
          0,
          0,
          'Synthetic body',
          const TextSelection.collapsed(offset: 14),
        );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text(t.article_editor_next));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsWidgets);
    expect(find.text(t.article_editor_title_placeholder), findsWidgets);
    await tester.enterText(find.byType(TextField).first, 'Synthetic title');
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  testWidgets('Ask AI is invalidated by editor identity and disposal', (
    tester,
  ) async {
    final originalSigner = FixtureSigner();
    currentSigner = originalSigner;
    nostrRepository = FixtureDraftRepository();
    addTearDown(() => currentSigner = null);
    final responses = <Completer<Map<String, dynamic>?>>[];
    late AskAiCubit ai;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: ArticleEditorScreen(
            createAskAiCubit: (read, write, active) => ai = AskAiCubit(
              readMarkdown: read,
              writeMarkdown: write,
              isEditorActive: active,
              request: (_, _) {
                final response = Completer<Map<String, dynamic>?>();
                responses.add(response);
                return response.future;
              },
              checkLimit: () async => null,
              refreshUsage: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final first = ai.send('change');
    expect(ai.state.isLoading, isTrue);
    currentSigner = FixtureSigner('different-account');
    responses[0].complete({'content': 'Must not apply'});
    await first;
    expect(ai.state.hunks, isEmpty);
    expect(ai.state.isLoading, isFalse);
    currentSigner = originalSigner;
    final second = ai.send('again');
    expect(responses, hasLength(2));
    await tester.pumpWidget(const SizedBox());
    responses[1].complete({'content': 'Late after disposal'});
    await second;
    await tester.pumpAndSettle();
    expect(ai.isClosed, isTrue);
    expect(tester.takeException(), isNull);
  });
  testWidgets('notes and scheduled content survive window resizing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentSigner = FixtureSigner();
    nostrRepository = FixtureDraftRepository();
    addTearDown(() => currentSigner = null);
    final selected = ValueNotifier<int>(1);
    addTearDown(selected.dispose);
    final cubit = FixtureContentCubit();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: DesktopContentWorkspace(
            selected: selected,
            screens: [
              const SizedBox(),
              ContentScreen(initialArticles: true, createCubit: () => cubit),
              const SizedBox(),
              const SizedBox(),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    final note = DetailedNoteModel(
      id: 'a' * 64,
      pubkey: 'b' * 64,
      content: 'A long synthetic note with multiple sentences. ' * 8,
      createdAt: DateTime(2025),
      isRoot: true,
      isQuote: false,
      replyTo: '',
      stringifiedEvent: '',
      pTags: const [],
      isPaid: true,
      kind: 1,
    );
    cubit.show(
      ContentState(status: ContentStatus.loaded, notes: [note], hasMore: false),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(NoteCard), findsOneWidget);
    for (final size in [const Size(360, 240), const Size(1200, 800)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    final scheduled = DvmPendingItem(
      jobType: 'note',
      jobId: 'fixture',
      status: 'pending',
      scheduledAt: 1735689600,
      noteId: 'fixture',
      relays: const [],
      notePreview: DvmNotePreview(content: note.content, tags: const []),
    );
    cubit.show(
      ContentState(
        status: ContentStatus.loaded,
        noteFilter: ContentNoteFilter.scheduled,
        scheduledNotes: [scheduled],
        hasMore: false,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(find.byType(ScheduledNoteCard), findsOneWidget);
    tester.view.physicalSize = const Size(360, 240);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final now = DateTime(2025);
    final published = Article(
      id: 'c' * 64,
      identifier: 'published-fixture',
      pubkey: 'b' * 64,
      title: 'A synthetic published article with premium and sensitive labels',
      summary: 'A longer summary to exercise wrapping in a narrow window.',
      image: '',
      createdAt: now,
      publishedAt: now,
      client: '',
      content: 'Synthetic article content.',
      hashTags: const [],
      isSensitive: true,
      isPremium: true,
      isDraft: false,
      relays: const {},
      zapsSplits: const [],
      pTags: const [],
      stringifiedEvent: '',
    );
    cubit.show(
      ContentState(
        status: ContentStatus.loaded,
        tab: ContentTab.articles,
        articles: [published],
        hasMore: false,
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byType(ArticleCard),
      120,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.byType(ArticleCard), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final size in [
    const Size(360, 240),
    const Size(390, 844),
    const Size(700, 500),
    const Size(768, 1024),
    const Size(1200, 800),
  ]) {
    testWidgets('Content states and long draft fit at $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      currentSigner = FixtureSigner();
      nostrRepository = FixtureDraftRepository();
      addTearDown(() => currentSigner = null);
      final selected = ValueNotifier<int>(1);
      addTearDown(selected.dispose);
      final cubit = FixtureContentCubit();
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: DesktopContentWorkspace(
              selected: selected,
              screens: [
                const SizedBox(),
                ContentScreen(initialArticles: true, createCubit: () => cubit),
                const SizedBox(),
                const SizedBox(),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final initial = cubit.state;
      final now = DateTime(2025);
      final article = Article(
        id: 'long',
        identifier: 'long',
        pubkey: 'synthetic-account',
        title:
            'A long synthetic article title that should remain legible in a narrow pane',
        summary:
            'A representative long summary with details that should fit inside the article card.',
        image: '',
        createdAt: now,
        publishedAt: now,
        client: '',
        content: 'A synthetic draft body.',
        hashTags: const [],
        isSensitive: false,
        isDraft: true,
        relays: const {},
        zapsSplits: const [],
        pTags: const [],
        stringifiedEvent: '',
      );
      cubit.show(initial.copyWith(articles: [article]));
      await tester.pump();
      await tester.scrollUntilVisible(
        find.text(article.title),
        120,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text(article.title), findsOneWidget);
      expect(tester.takeException(), isNull);
      cubit.show(initial.copyWith(status: ContentStatus.error, articles: []));
      await tester.pump();
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, 800),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Could not load content.'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Could not load content.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      cubit.show(initial.copyWith(status: ContentStatus.loaded, articles: []));
      await tester.pump();
      await tester.pump();
      expect(find.byType(ContentEmptyState), findsOneWidget);
      expect(tester.takeException(), isNull);
      cubit.show(initial.copyWith(status: ContentStatus.loading, articles: []));
      await tester.pump();
      await tester.pump();
      expect(find.byType(ContentLoadingSliver), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, 1000),
      );
      await tester.pump(const Duration(milliseconds: 300));
      cubit.show(initial.copyWith(status: ContentStatus.idle, articles: []));
      await tester.pump();
      await tester.pump();
      expect(find.text(t.login_chooseSignInMethod), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets(
    'real article editor stays open beside other screens and keeps its draft',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      currentSigner = FixtureSigner();
      nostrRepository = FixtureDraftRepository();
      addTearDown(() {
        currentSigner = null;
      });
      final selected = ValueNotifier<int>(1);
      addTearDown(selected.dispose);
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            localizationsDelegates: const [FlutterQuillLocalizations.delegate],
            home: DesktopContentWorkspace(
              selected: selected,
              screens: const [
                Text('analytics'),
                Text('content'),
                Text('media'),
                Text('plans'),
              ],
            ),
          ),
        ),
      );
      await openArticleEditor(tester);
      expect(find.byType(ArticleEditorScreen), findsOneWidget);
      articleController(tester).replaceText(
        0,
        0,
        'Synthetic article body',
        const TextSelection.collapsed(offset: 22),
      );
      await tester.pump();
      await enterArticleTitle(tester, 'Synthetic article title');
      await tester.tap(find.byTooltip(t.nav_analytics));
      await tester.pumpAndSettle();
      expect(find.text('analytics'), findsOneWidget);
      expect(find.byType(ArticleEditorScreen), findsOneWidget);
      await tester.tap(find.byTooltip(t.nav_content));
      await tester.pumpAndSettle();
      expect(
        nostrRepository.userDrafts!.articleDraft,
        allOf(
          contains('Synthetic article title'),
          contains('Synthetic article body'),
        ),
      );
      final editorContext = tester.element(find.byType(ArticleEditorScreen));
      Navigator.of(editorContext).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ArticleEditorScreen), findsNothing);
      await openArticleEditor(tester);
      expect(
        articleController(tester).document.toPlainText(),
        contains('Synthetic article body'),
      );
      await tester.tap(find.text(t.article_editor_next));
      await tester.pumpAndSettle();
      expect(find.text('Synthetic article title'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
  testWidgets('real Content draft opens the real editor and owns one cubit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentSigner = FixtureSigner();
    nostrRepository = FixtureDraftRepository();
    addTearDown(() {
      currentSigner = null;
    });
    FixtureContentCubit.created = 0;
    FixtureContentCubit.closed = 0;
    final selected = ValueNotifier<int>(1);
    addTearDown(selected.dispose);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          localizationsDelegates: const [FlutterQuillLocalizations.delegate],
          home: DesktopContentWorkspace(
            selected: selected,
            screens: [
              const Text('analytics'),
              ContentScreen(
                initialArticles: true,
                createCubit: FixtureContentCubit.new,
              ),
              const Text('media'),
              const Text('plans'),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Remote fixture draft'), findsOneWidget);
    expect(FixtureContentCubit.created, 1);
    final cubit =
        tester.element(find.text('Remote fixture draft')).read<ContentCubit>()
            as FixtureContentCubit;
    cubit.fail();
    await tester.pumpAndSettle();
    expect(find.text('Remote fixture draft'), findsOneWidget);
    expect(find.text(t.desktopContentMayBeIncomplete), findsOneWidget);
    Focus.of(tester.element(find.text(t.sub_retry))).requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(cubit.retries, 1);
    await tester.tap(find.text('Remote fixture draft'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleEditorScreen), findsOneWidget);
    expect(
      articleController(tester).document.toPlainText(),
      contains('Fixture body'),
    );
    expect(FixtureContentCubit.created, 1);
    final editorContext = tester.element(find.byType(ArticleEditorScreen));
    Navigator.of(editorContext).pop();
    await tester.pumpAndSettle();
    expect(find.text('Remote fixture draft'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(FixtureContentCubit.closed, 1);
  });
  testWidgets(
    'real editor persists and reopens a draft through the database repository',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final directory = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('yaki_s02_draft_'),
      ))!;
      final path = File('${directory.path}/fixture.sqlite');
      var database = NostrDatabase.forTesting(NativeDatabase(path));
      var db = NostrDB()..setDatabaseForTesting(database);
      final coordinator = AccountDraftCoordinator(
        load: db.loadUserDrafts,
        save: db.saveUserDrafts,
      );
      currentSigner = FixtureSigner();
      nostrRepository = NostrDataRepository(
        desktopDraftCoordinator: coordinator,
      );
      addTearDown(() {
        currentSigner = null;
      });
      await tester.runAsync(() => nostrRepository.setCurrentUserDraft());
      final selected = ValueNotifier<int>(1);
      addTearDown(selected.dispose);
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            localizationsDelegates: const [FlutterQuillLocalizations.delegate],
            home: DesktopContentWorkspace(
              selected: selected,
              screens: const [
                Text('analytics'),
                Text('content'),
                Text('media'),
                Text('plans'),
              ],
            ),
          ),
        ),
      );
      await openArticleEditor(tester);
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.replaceText(
        0,
        0,
        'Database fixture body',
        const TextSelection.collapsed(offset: 21),
      );
      await tester.pump();
      await enterArticleTitle(tester, 'Database fixture title');
      await tester.runAsync(() => coordinator.flush());
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => database.close());
      database = NostrDatabase.forTesting(NativeDatabase(path));
      db = NostrDB()..setDatabaseForTesting(database);
      final restarted = AccountDraftCoordinator(
        load: db.loadUserDrafts,
        save: db.saveUserDrafts,
      );
      nostrRepository = NostrDataRepository(desktopDraftCoordinator: restarted);
      await tester.runAsync(() => nostrRepository.setCurrentUserDraft());
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            localizationsDelegates: const [FlutterQuillLocalizations.delegate],
            home: DesktopContentWorkspace(
              selected: selected,
              screens: const [
                Text('analytics'),
                Text('content'),
                Text('media'),
                Text('plans'),
              ],
            ),
          ),
        ),
      );
      await openArticleEditor(tester);
      expect(
        tester
            .widget<QuillEditor>(find.byType(QuillEditor))
            .controller
            .document
            .toPlainText(),
        contains('Database fixture body'),
      );
      await tester.tap(find.text(t.article_editor_next));
      await tester.pumpAndSettle();
      expect(find.text('Database fixture title'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await restarted.flush();
        await database.close();
        await directory.delete(recursive: true);
      });
    },
  );
  testWidgets(
    'same signer refresh retains pane; replacement discards old pane',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      localDatabaseRepository = LocalDatabaseRepository();
      themeCubit = ThemeCubit();
      addTearDown(themeCubit.close);
      final signers = StreamController<EventSigner?>.broadcast();
      addTearDown(signers.close);
      final selected = ValueNotifier<int>(1);
      addTearDown(selected.dispose);
      currentSigner = FixtureSigner();
      nostrRepository = FixtureDraftRepository();
      addTearDown(() {
        currentSigner = null;
      });
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            localizationsDelegates: const [FlutterQuillLocalizations.delegate],
            home: DesktopAccountScope(
              signers: signers.stream,
              initialSigner: currentSigner,
              builder: (_) => DesktopContentWorkspace(
                selected: selected,
                screens: const [
                  Text('analytics'),
                  Text('content'),
                  Text('media'),
                  Text('plans'),
                ],
              ),
            ),
          ),
        ),
      );
      await openArticleEditor(tester);
      final editor = tester.widget<QuillEditor>(find.byType(QuillEditor));
      editor.controller.replaceText(
        0,
        0,
        'Old account body',
        const TextSelection.collapsed(offset: 16),
      );
      await tester.pump();
      await enterArticleTitle(tester, 'Old account draft');
      signers.add(currentSigner);
      await tester.pumpAndSettle();
      expect(find.byType(ArticleEditorScreen), findsOneWidget);
      expect(
        articleController(tester).document.toPlainText(),
        contains('Old account body'),
      );
      await tester.tap(find.byTooltip(t.note_editor_preview));
      await tester.pumpAndSettle();
      expect(find.byType(ArticlePreviewSheet), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(FeatureIcons.trash));
      await tester.pumpAndSettle();
      expect(find.text(t.content_delete_draft_title), findsOneWidget);
      currentSigner = FixtureSigner();
      signers.add(currentSigner);
      await tester.pumpAndSettle();
      expect(find.byType(ArticleEditorScreen), findsNothing);
      expect(find.byType(ArticlePreviewSheet), findsNothing);
      expect(find.text(t.content_delete_draft_title), findsNothing);
      expect(find.text('Old account draft'), findsNothing);
      expect(
        nostrRepository.userDrafts!.articleDraft,
        contains('Old account draft'),
      );
      expect(
        nostrRepository.userDrafts!.articleDraft,
        contains('Old account body'),
      );
      await tester.tap(find.byTooltip(t.write_picker_title));
      await tester.pumpAndSettle();
      expect(find.text(t.write_picker_article_title), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );
}
