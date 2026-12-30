import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:bot_toast/bot_toast.dart';
// The disposable database uses the Drift dependency of nostr_core_enhanced.
// ignore: depend_on_referenced_packages
import 'package:drift/native.dart';
import 'package:nostr_core_enhanced/db/drift_database.dart';
import 'package:nostr_core_enhanced/db/nostr_cache_manager.dart';
import 'package:yaki_pro/desktop/account_draft_coordinator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/write_note_cubit/write_note_cubit.dart';
import 'package:yaki_pro/logic/bot_utils_loading_progress_cubit/bot_utils_loading_progress_cubit.dart';
import 'package:yaki_pro/views/write_note/widgets/note_app_bar.dart';
import 'package:yaki_pro/views/write_note/widgets/quoted_note_chip.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/models/models.dart' show UserRelayList;
import 'package:yaki_pro/models/base_model.dart';
import 'package:yaki_pro/views/write_note/widgets/note_toolbar.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/views/widgets/parsed_content_display.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/models/user_drafts.dart';
import 'package:sizer/sizer.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/repositories/nostr_data_repository.dart';
import 'package:yaki_pro/views/write_note/note_editor_screen.dart';
import 'package:yaki_pro/views/write_note/widgets/scheduled_chip.dart';
import 'package:yaki_pro/views/write_note/widgets/media_preview_row.dart';
import 'desktop_article_editor_integration_test.dart' show FixtureSigner;

class NoteDraftFixture extends NostrDataRepository {
  NoteDraftFixture([this.owner = 'synthetic-account']) {
    userDrafts = UserDrafts(
      pubkey: owner,
      articleDraft: '',
      noteDraft: '',
      replies: {},
      smartWidgetsDraft: {},
    );
  }
  final String owner;
  bool active = true;
  @override
  int get draftGeneration => 1;
  @override
  bool ownsDesktopDraft(int generation, String? pubkey) =>
      active && generation == 1 && pubkey == owner;
  @override
  void saveNote({required String note}) => userDrafts!.noteDraft = note;
  @override
  void saveNoteReply({required String note, required String replyId}) =>
      userDrafts!.replies[replyId] = note;
  @override
  void deleteNoteDraft() => userDrafts!.noteDraft = '';
  @override
  void deleteNoteReplyDraft({required String id}) =>
      userDrafts!.replies.remove(id);
}

class FixtureQuotedNote extends BaseEventModel {
  FixtureQuotedNote()
    : super(createdAt: DateTime.utc(2020), pubkey: 'author', id: 'quoted-id');
  @override
  String getScheme() => 'note1synthetic';
  @override
  Future<String> getSchemeWithRelays() async => getScheme();
}

class FixtureNoteSigner extends FixtureSigner {
  FixtureNoteSigner() : super('a' * 64);
  @override
  bool isGuest() => false;
  @override
  Future<void> sign(Event event) async => event.sig = 'synthetic';
}

void main() {
  testWidgets(
    'note and reply drafts reopen without crossing account ownership',
    (tester) async {
      tester.view.physicalSize = const Size(700, 500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      currentSigner = FixtureSigner();
      final drafts = NoteDraftFixture();
      nostrRepository = drafts;
      subscriptionCubit = SubscriptionCubit();
      addTearDown(subscriptionCubit.close);
      addTearDown(() => currentSigner = null);
      Widget app({Map<String, dynamic>? reply}) => TranslationProvider(
        child: MaterialApp(
          home: Sizer(
            builder: (_, _, _) =>
                Scaffold(body: NoteEditorScreen(replyContent: reply)),
          ),
        ),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(EditableText).first,
        'Synthetic unsent note',
      );
      await tester.pump();
      expect(drafts.userDrafts!.noteDraft, 'Synthetic unsent note');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('Synthetic unsent note'), findsOneWidget);
      currentSigner = FixtureSigner();
      await tester.enterText(
        find.byType(EditableText).first,
        'Stale same-key edit',
      );
      await tester.pump();
      expect(drafts.userDrafts!.noteDraft, 'Synthetic unsent note');
      drafts.active = false;
      currentSigner = FixtureSigner('other-account');
      await tester.enterText(find.byType(EditableText).first, 'Stale edit');
      await tester.pump();
      expect(drafts.userDrafts!.noteDraft, 'Synthetic unsent note');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      drafts.active = true;
      currentSigner = FixtureSigner();
      await tester.pumpWidget(app(reply: {'id': 'reply-fixture'}));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(EditableText).first,
        'Synthetic unsent reply',
      );
      await tester.pump();
      expect(
        drafts.userDrafts!.replies['reply-fixture'],
        'Synthetic unsent reply',
      );
      expect(drafts.userDrafts!.noteDraft, 'Synthetic unsent note');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      await tester.pumpWidget(app(reply: {'id': 'reply-fixture'}));
      await tester.pumpAndSettle();
      expect(find.text('Synthetic unsent reply'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
  testWidgets('note preview and scheduling controls fit a short pane', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    currentSigner = FixtureSigner();
    nostrRepository = NoteDraftFixture();
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    addTearDown(() => currentSigner = null);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    themeCubit = ThemeCubit();
    addTearDown(themeCubit.close);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Sizer(
            builder: (_, _, _) => const Scaffold(body: NoteEditorScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(EditableText).first,
      'Synthetic note preview',
    );
    await tester.pump();
    await tester.tap(find.text(t.note_editor_preview));
    await tester.pumpAndSettle();
    expect(find.byType(ParsedContentDisplay), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip(t.note_editor_schedule));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(t.note_editor_schedule));
    await tester.pumpAndSettle();
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    expect(tester.takeException(), isNull);
    tester
        .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
        .onDateTimeChanged(DateTime.now().add(const Duration(days: 2)));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(NoteScheduledChip), findsOneWidget);
    expect(nostrRepository.userDrafts!.noteDraft, 'Synthetic note preview');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
  });
  testWidgets('late media result cannot alter a stale note editor', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final draft = NoteDraftFixture();
    nostrRepository = draft;
    currentSigner = FixtureSigner();
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    addTearDown(() => currentSigner = null);
    final result = Completer<Map<String, String>?>();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Sizer(
            builder: (_, _, _) => Scaffold(
              body: NoteEditorScreen(pickAndUploadMedia: () => result.future),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'Unsent');
    await tester.ensureVisible(find.byTooltip(t.note_editor_media));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(t.note_editor_media));
    await tester.pump();
    draft.active = false;
    currentSigner = FixtureSigner('other-account');
    result.complete({'url': 'https://example.invalid/synthetic.png'});
    await tester.pumpAndSettle();
    expect(draft.userDrafts!.noteDraft, 'Unsent');
    expect(find.byType(NoteMediaPreviewRow), findsNothing);
    expect(find.textContaining('synthetic.png'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  testWidgets('note draft survives reopening a disposable database', (
    tester,
  ) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('yaki_w01_note_'),
    ))!;
    final path = File('${directory.path}/fixture.sqlite');
    var database = NostrDatabase.forTesting(NativeDatabase(path));
    var db = NostrDB()..setDatabaseForTesting(database);
    final coordinator = AccountDraftCoordinator(
      load: db.loadUserDrafts,
      save: db.saveUserDrafts,
    );
    currentSigner = FixtureSigner();
    nostrRepository = NostrDataRepository(desktopDraftCoordinator: coordinator);
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    addTearDown(() => currentSigner = null);
    await tester.runAsync(() => nostrRepository.setCurrentUserDraft());
    Widget app() => TranslationProvider(
      child: MaterialApp(
        home: Sizer(
          builder: (_, _, _) => const Scaffold(body: NoteEditorScreen()),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(EditableText).first,
      'Durable synthetic note',
    );
    await tester.pump();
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
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Durable synthetic note'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await restarted.flush();
      await database.close();
      await directory.delete(recursive: true);
    });
  });
  testWidgets('synthetic note attachment URL survives close and reopen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final draft = NoteDraftFixture();
    nostrRepository = draft;
    currentSigner = FixtureSigner();
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    addTearDown(() => currentSigner = null);
    Widget app() => TranslationProvider(
      child: MaterialApp(
        home: Sizer(
          builder: (_, _, _) => Scaffold(
            body: NoteEditorScreen(
              pickAndUploadMedia: () async => {
                'url': 'https://example.invalid/note.png',
                'm': 'image/png',
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(EditableText).first,
      'Synthetic attachment',
    );
    await tester.ensureVisible(find.byTooltip(t.note_editor_media));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(t.note_editor_media));
    await tester.pump();
    expect(find.byType(NoteMediaPreviewRow), findsOneWidget);
    expect(
      draft.userDrafts!.noteDraft,
      contains('https://example.invalid/note.png'),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(NoteMediaPreviewRow), findsOneWidget);
    final field = tester.widget<EditableText>(find.byType(EditableText).first);
    expect(field.controller.text, contains('https://example.invalid/note.png'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  testWidgets('context, metadata, schedule and premium recover independently', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(700, 500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final draft = NoteDraftFixture();
    draft.userDrafts!.noteDraft = 'Existing ordinary draft';
    nostrRepository = draft;
    currentSigner = FixtureSigner();
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    addTearDown(() => currentSigner = null);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    themeCubit = ThemeCubit();
    addTearDown(themeCubit.close);
    final quote = FixtureQuotedNote();
    Widget app() => TranslationProvider(
      child: MaterialApp(
        home: Sizer(
          builder: (_, _, _) => Scaffold(
            body: NoteEditorScreen(
              quotedNote: quote,
              isQuote: true,
              checkPremium: () async => true,
              pickAndUploadMedia: () async => {
                'url': 'https://example.invalid/q.png',
                'm': 'image/png',
                'x': 'synthetic-hash',
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'Quote draft');
    tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onPremium();
    await tester.pump();
    tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onSchedule();
    await tester.pumpAndSettle();
    final when = DateTime.now().add(const Duration(days: 2));
    tester
        .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
        .onDateTimeChanged(when);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onMedia();
    await tester.pump();
    expect(draft.userDrafts!.noteDraft, 'Existing ordinary draft');
    final saved =
        jsonDecode(draft.userDrafts!.replies.values.single)
            as Map<String, dynamic>;
    expect(saved['premium'], true);
    expect(saved['media'][0]['x'], 'synthetic-hash');
    expect(DateTime.parse(saved['scheduled'] as String), when);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Quote draft'), findsOneWidget);
    expect(find.byType(NoteMediaPreviewRow), findsOneWidget);
    expect(find.byType(NoteScheduledChip), findsOneWidget);
    expect(
      tester.widget<NoteToolbar>(find.byType(NoteToolbar)).isPremium,
      true,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('legacy edits and unknown records are preserved', (tester) async {
    final draft = NoteDraftFixture();
    nostrRepository = draft;
    currentSigner = FixtureSigner();
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    addTearDown(() => currentSigner = null);
    Widget app() => TranslationProvider(
      child: MaterialApp(
        home: Sizer(
          builder: (_, _, _) => const Scaffold(body: NoteEditorScreen()),
        ),
      ),
    );
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'Desktop text');
    await tester.pump();
    final key = draft.userDrafts!.replies.keys.single;
    final old = draft.userDrafts!.replies[key];
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    draft.userDrafts!.noteDraft = 'Edited by older client';
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Edited by older client'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).first, 'New text');
    await tester.pump();
    expect(draft.userDrafts!.replies[key], old);
    final alternate = draft.userDrafts!.replies.keys.singleWhere(
      (entry) => entry != key,
    );
    expect(draft.userDrafts!.replies[alternate], contains('New text'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    draft.userDrafts!.replies[key] = 'unknown future format';
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'More text');
    await tester.pump();
    expect(draft.userDrafts!.replies[key], 'unknown future format');
    expect(draft.userDrafts!.replies[alternate], contains('More text'));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  testWidgets('canceled and failed attachment preserve unsent text', (
    tester,
  ) async {
    final draft = NoteDraftFixture();
    nostrRepository = draft;
    currentSigner = FixtureSigner();
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    addTearDown(() => currentSigner = null);
    var calls = 0;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: BotToastInit(),
          navigatorObservers: [BotToastNavigatorObserver()],
          home: Sizer(
            builder: (_, _, _) => Scaffold(
              body: NoteEditorScreen(
                pickAndUploadMedia: () async {
                  calls++;
                  if (calls == 1) return null;
                  throw StateError('synthetic upload failure');
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(EditableText).first, 'Keep this unsent');
    tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onMedia();
    await tester.pump();
    tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onMedia();
    await tester.pump();
    expect(draft.userDrafts!.noteDraft, 'Keep this unsent');
    expect(find.byType(NoteMediaPreviewRow), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  testWidgets(
    'structured quote recovery survives database reopen and account switch',
    (tester) async {
      final dir = (await tester.runAsync(
        () => Directory.systemTemp.createTemp('yaki_note_recovery_'),
      ))!;
      final file = File('${dir.path}/draft.sqlite');
      var database = NostrDatabase.forTesting(NativeDatabase(file));
      var db = NostrDB()..setDatabaseForTesting(database);
      var coordinator = AccountDraftCoordinator(
        load: db.loadUserDrafts,
        save: db.saveUserDrafts,
      );
      currentSigner = FixtureSigner();
      nostrRepository = NostrDataRepository(
        desktopDraftCoordinator: coordinator,
      );
      subscriptionCubit = SubscriptionCubit();
      addTearDown(subscriptionCubit.close);
      addTearDown(() => currentSigner = null);
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
      localDatabaseRepository = LocalDatabaseRepository();
      themeCubit = ThemeCubit();
      addTearDown(themeCubit.close);
      await tester.runAsync(() => nostrRepository.setCurrentUserDraft());
      final quote = FixtureQuotedNote();
      Widget app() => TranslationProvider(
        child: MaterialApp(
          home: Sizer(
            builder: (_, _, _) => Scaffold(
              body: NoteEditorScreen(
                quotedNote: quote,
                isMention: true,
                mediaPreviewBuilder: (medias) =>
                    Text('fixture media: ${medias.length}'),
                checkPremium: () async => true,
                pickAndUploadMedia: () async => {
                  'url': 'https://example.invalid/durable.png',
                  'x': 'hash',
                  'm': 'image/png',
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(EditableText).first,
        'Durable mention context',
      );
      tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onPremium();
      await tester.pump();
      tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onSchedule();
      await tester.pumpAndSettle();
      final when = DateTime.now().add(const Duration(days: 3));
      tester
          .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
          .onDateTimeChanged(when);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onMedia();
      await tester.pump();
      tester.widget<QuotedNoteChip>(find.byType(QuotedNoteChip)).onRemove();
      await tester.pump();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(() => coordinator.flush());
      currentSigner = FixtureSigner('other-account');
      await tester.runAsync(() => nostrRepository.setCurrentUserDraft());
      expect(nostrRepository.userDrafts!.replies, isEmpty);
      await tester.runAsync(() => database.close());
      database = NostrDatabase.forTesting(NativeDatabase(file));
      db = NostrDB()..setDatabaseForTesting(database);
      coordinator = AccountDraftCoordinator(
        load: db.loadUserDrafts,
        save: db.saveUserDrafts,
      );
      nostrRepository = NostrDataRepository(
        desktopDraftCoordinator: coordinator,
      );
      currentSigner = FixtureSigner();
      await tester.runAsync(() => nostrRepository.setCurrentUserDraft());
      await tester.pumpWidget(app());
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('Durable mention context'), findsOneWidget);
      expect(find.text('fixture media: 1'), findsOneWidget);
      expect(find.byType(QuotedNoteChip), findsNothing);
      expect(
        tester.widget<NoteToolbar>(find.byType(NoteToolbar)).isPremium,
        true,
      );
      final record =
          jsonDecode(nostrRepository.userDrafts!.replies.values.single)
              as Map<String, dynamic>;
      expect(record['media'][0]['x'], 'hash');
      expect(DateTime.parse(record['scheduled'] as String), when);
      expect(find.byType(NoteScheduledChip), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(() async {
        await coordinator.flush();
        await database.close();
        await dir.delete(recursive: true);
      });
    },
  );

  testWidgets(
    'failed, successful and delayed note sends preserve the right drafts',
    (tester) async {
      final signer = FixtureNoteSigner();
      final drafts = NoteDraftFixture(signer.getPublicKey());
      currentSigner = signer;
      nostrRepository = drafts;
      subscriptionCubit = SubscriptionCubit();
      botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();
      currentUserRelayList = UserRelayList(
        pubkey: signer.getPublicKey(),
        relays: {},
        createdAt: 0,
        refreshedTimestamp: 0,
      );
      addTearDown(subscriptionCubit.close);
      addTearDown(botUtilsLoadingProgressCubit.close);
      addTearDown(() => currentSigner = null);
      var sends = 0;
      final delayed = Completer<bool>();
      final stale = Completer<bool>();
      Widget app() => TranslationProvider(
        child: MaterialApp(
          builder: BotToastInit(),
          navigatorObservers: [BotToastNavigatorObserver()],
          home: Builder(
            builder: (context) {
              gc = context;
              return Sizer(
                builder: (_, _, _) => Scaffold(
                  body: NoteEditorScreen(
                    createCubit: () => WriteNoteCubit(
                      null,
                      isMention: false,
                      isQuote: false,
                      resolveRelays: (_) async => ['wss://example.invalid'],
                      sendEvent: (event, relays) {
                        sends++;
                        if (sends == 1) return Future.value(false);
                        if (sends == 2) return delayed.future;
                        if (sends == 3) return Future.value(true);
                        if (sends == 4) throw StateError('synthetic timeout');
                        return stale.future;
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(EditableText).first,
        'Failed send retained',
      );
      tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onPublish();
      await tester.pumpAndSettle();
      expect(sends, 1);
      expect(drafts.userDrafts!.noteDraft, 'Failed send retained');
      tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onPublish();
      await tester.pump();
      expect(sends, 2);
      await tester.enterText(
        find.byType(EditableText).first,
        'Edited during send',
      );
      await tester.pump();
      delayed.complete(true);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(drafts.userDrafts!.noteDraft, 'Edited during send');
      expect(
        drafts.userDrafts!.replies.values.single,
        contains('Edited during send'),
      );
      BotToast.cleanAll();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text('Edited during send'), findsOneWidget);
      tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onPublish();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(sends, 3);
      expect(drafts.userDrafts!.noteDraft, isEmpty);
      expect(drafts.userDrafts!.replies, isEmpty);
      BotToast.cleanAll();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(EditableText).first,
        'Old account in flight',
      );
      tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onPublish();
      await tester.pump();
      expect(sends, 4);
      await tester.pump(const Duration(milliseconds: 100));
      expect(drafts.userDrafts!.noteDraft, 'Old account in flight');
      tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onPublish();
      await tester.pump();
      expect(sends, 5);
      drafts.active = false;
      currentSigner = FixtureSigner('other-account');
      stale.complete(true);
      await tester.pump();
      expect(drafts.userDrafts!.noteDraft, 'Old account in flight');
      expect(
        drafts.userDrafts!.replies.values.single,
        contains('Old account in flight'),
      );
      BotToast.cleanAll();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 1));
    },
  );
  testWidgets('scheduled sends use a fake and retain drafts on failure', (
    tester,
  ) async {
    final signer = FixtureNoteSigner();
    currentSigner = signer;
    nostrRepository = NoteDraftFixture(signer.getPublicKey());
    botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();
    addTearDown(botUtilsLoadingProgressCubit.close);
    addTearDown(() => currentSigner = null);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: BotToastInit(),
          navigatorObservers: [BotToastNavigatorObserver()],
          home: Builder(
            builder: (context) {
              gc = context;
              return const Scaffold();
            },
          ),
        ),
      ),
    );
    var calls = 0;
    var successes = 0;
    Event? captured;
    final note = WriteNoteCubit(
      null,
      isMention: false,
      isQuote: false,
      resolveRelays: (_) async => ['wss://example.invalid'],
      scheduleEvent: (event, relays, actualSigner) async {
        expect(identical(actualSigner, signer), isTrue);
        captured = event;
        calls++;
        return calls == 2;
      },
    );
    addTearDown(note.close);
    note.addMedia([
      {
        'url': 'https://example.invalid/x.png',
        'm': 'image/png',
        'x': 'synthetic',
      },
    ]);
    final when = DateTime.now().add(const Duration(days: 1));
    Future<void> send() => note.postNote(
      content: 'Synthetic https://example.invalid/x.png',
      signer: signer,
      scheduled: when,
      isPremium: true,
      resetDraft: false,
      onSuccess: (_) => successes++,
    );
    await send();
    expect(successes, 0);
    expect(note.state.imetas.single['x'], 'synthetic');
    await send();
    expect(
      successes,
      0,
    ); // A relay acknowledgement is not schedule confirmation.
    expect(captured!.tags.any((tag) => tag.contains('x synthetic')), isTrue);
    expect(captured!.tags.any((tag) => tag.first == 'nip63'), isTrue);
    expect(captured!.createdAt, when.millisecondsSinceEpoch ~/ 1000);
    BotToast.cleanAll();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
  testWidgets('past schedules require reselection and clear is persisted', (
    tester,
  ) async {
    final signer = FixtureNoteSigner();
    final drafts = NoteDraftFixture(signer.getPublicKey());
    currentSigner = signer;
    nostrRepository = drafts;
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    addTearDown(() => currentSigner = null);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    themeCubit = ThemeCubit();
    addTearDown(themeCubit.close);
    var sends = 0;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          builder: BotToastInit(),
          navigatorObservers: [BotToastNavigatorObserver()],
          home: Builder(
            builder: (context) {
              gc = context;
              return Sizer(
                builder: (_, _, _) => Scaffold(
                  body: NoteEditorScreen(
                    createCubit: () => WriteNoteCubit(
                      null,
                      isMention: false,
                      isQuote: false,
                      resolveRelays: (_) async => ['wss://example.invalid'],
                      scheduleEvent: (_, _, _) async {
                        sends++;
                        return true;
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(
      find.byType(EditableText).first,
      'Keep expired schedule',
    );
    tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onSchedule();
    await tester.pump(const Duration(milliseconds: 500));
    tester
        .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
        .onDateTimeChanged(DateTime.now().subtract(const Duration(days: 1)));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 500));
    tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onPublish();
    await tester.pump(const Duration(milliseconds: 500));
    expect(sends, 0);
    expect(find.byType(CupertinoDatePicker), findsOneWidget);
    expect(drafts.userDrafts!.noteDraft, 'Keep expired schedule');
    await tester.ensureVisible(find.text(t.clear).last);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(t.clear).last);
    await tester.pump(const Duration(milliseconds: 500));
    final record =
        jsonDecode(drafts.userDrafts!.replies.values.single)
            as Map<String, dynamic>;
    expect(record['scheduled'], isNull);
    expect(find.byType(NoteScheduledChip), findsNothing);
    BotToast.cleanAll();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
  testWidgets('failed draft write warns and retry saves latest account draft', (
    tester,
  ) async {
    var fail = true;
    UserDrafts? saved;
    final coordinator = AccountDraftCoordinator(
      delay: Duration.zero,
      load: (_) async => null,
      save: (draft) async {
        if (fail) throw StateError('synthetic storage failure');
        saved = draft;
      },
    );
    currentSigner = FixtureSigner();
    nostrRepository = NostrDataRepository(desktopDraftCoordinator: coordinator);
    subscriptionCubit = SubscriptionCubit();
    addTearDown(subscriptionCubit.close);
    addTearDown(() => currentSigner = null);
    await tester.runAsync(() => nostrRepository.setCurrentUserDraft());
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          home: Sizer(
            builder: (_, _, _) => const Scaffold(body: NoteEditorScreen()),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(
      find.byType(EditableText).first,
      'Unsaved first edit',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text(t.desktopNoteDraftSaveFailed), findsOneWidget);
    await tester.enterText(
      find.byType(EditableText).first,
      'Latest unsent edit',
    );
    await tester.pump();
    fail = false;
    await tester.tap(find.text(t.sub_retry));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(saved!.pubkey, 'synthetic-account');
    expect(saved!.noteDraft, 'Latest unsent edit');
    expect(saved!.replies.values.single, contains('Latest unsent edit'));
    expect(find.text(t.desktopNoteDraftSaveFailed), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
  testWidgets(
    'newer attachment supersedes a late result and disposal is safe',
    (tester) async {
      final draft = NoteDraftFixture();
      nostrRepository = draft;
      currentSigner = FixtureSigner();
      subscriptionCubit = SubscriptionCubit();
      addTearDown(subscriptionCubit.close);
      addTearDown(() => currentSigner = null);
      final first = Completer<Map<String, String>?>();
      final second = Completer<Map<String, String>?>();
      final third = Completer<Map<String, String>?>();
      var calls = 0;
      await tester.pumpWidget(
        TranslationProvider(
          child: MaterialApp(
            home: Sizer(
              builder: (_, _, _) => Scaffold(
                body: NoteEditorScreen(
                  pickAndUploadMedia: () =>
                      [first, second, third][calls++].future,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(find.byType(EditableText).first, 'Unsent');
      final toolbar = tester.widget<NoteToolbar>(find.byType(NoteToolbar));
      toolbar.onMedia();
      toolbar.onMedia();
      second.complete({'url': 'https://example.invalid/new.png'});
      await tester.pump();
      first.complete({'url': 'https://example.invalid/old.png'});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(draft.userDrafts!.noteDraft, contains('new.png'));
      expect(draft.userDrafts!.noteDraft, isNot(contains('old.png')));
      toolbar.onMedia();
      await tester.pumpWidget(const SizedBox.shrink());
      third.complete({'url': 'https://example.invalid/disposed.png'});
      await tester.pump(const Duration(milliseconds: 500));
      expect(draft.userDrafts!.noteDraft, isNot(contains('disposed.png')));
      expect(tester.takeException(), isNull);
    },
  );
}
