import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/cupertino.dart' show CupertinoDatePicker;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/models/models.dart' show UserRelayList;
import 'package:nostr_core_enhanced/models/user_drafts.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart' show EventKind;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:yaki_pro/desktop/account_draft_coordinator.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/ask_ai_cubit/ask_ai_cubit.dart';
import 'package:yaki_pro/logic/bot_utils_loading_progress_cubit/bot_utils_loading_progress_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/write_article_cubit/write_article_cubit.dart';
import 'package:yaki_pro/logic/write_note_cubit/write_note_cubit.dart';
import 'package:yaki_pro/models/article_model.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/repositories/nostr_data_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/utils/desktop_platform.dart';
import 'package:yaki_pro/views/write_article/article_editor_screen.dart';
import 'package:yaki_pro/views/write_article/widgets/ai_toolbar_section.dart';
import 'package:yaki_pro/views/write_note/note_editor_screen.dart';
import 'package:yaki_pro/views/write_note/widgets/note_app_bar.dart';
import 'package:yaki_pro/views/write_note/widgets/note_toolbar.dart';
import 'package:yaki_pro/views/write_note/widgets/scheduled_chip.dart';

import 'desktop_article_editor_integration_test.dart' show FixtureSigner;
import 'yp44_fakes.dart';

final _me = 'a' * 64;
final _other = 'b' * 64;
const _oldNewArticle =
    '{"content":"Unfinished new","title":"New","description":"",'
    '"isSensitive":false,"tags":[]}';

class _Signer extends FixtureSigner {
  _Signer(super.key);
  @override
  bool isGuest() => false;
  @override
  Future<void> sign(Event event) async => event.sig = 'synthetic';
}

UserDrafts _drafts(String owner) => UserDrafts(
  pubkey: owner,
  replies: {},
  noteDraft: '',
  articleDraft: '',
  smartWidgetsDraft: {},
);

/// What is on the device: it outlives the app.
final _disk = <String, UserDrafts>{};

UserDrafts _copy(UserDrafts d) => UserDrafts(
  pubkey: d.pubkey,
  replies: {...d.replies},
  noteDraft: d.noteDraft,
  articleDraft: d.articleDraft,
  smartWidgetsDraft: {...d.smartWidgetsDraft},
);

Future<void> _startApp(String? account) async {
  currentSigner = account == null ? null : _Signer(account);
  nostrRepository = NostrDataRepository(
    desktopDraftCoordinator: AccountDraftCoordinator(
      load: (key) async => _disk[key] == null ? null : _copy(_disk[key]!),
      save: (d) async => _disk[d.pubkey] = _copy(d),
    ),
  );
  await nostrRepository.setCurrentUserDraft();
}

Future<void> _switchTo(String? account) async {
  currentSigner = account == null ? null : _Signer(account);
  await nostrRepository.setCurrentUserDraft();
}

Article _article({
  bool isDraft = false,
  DateTime? createdAt,
  String content = 'Old body',
  bool isPremium = false,
}) => Article(
  id: 'event',
  identifier: 'old',
  pubkey: _me,
  title: 'Old title',
  summary: '',
  image: '',
  createdAt: createdAt ?? DateTime(2025),
  publishedAt: DateTime(2025),
  client: '',
  content: content,
  hashTags: const [],
  isSensitive: false,
  isDraft: isDraft,
  relays: const {},
  zapsSplits: const [],
  pTags: const [],
  stringifiedEvent: '',
  isPremium: isPremium,
);

void main() {
  for (final desktop in [false, true]) {
    group(desktop ? 'desktop' : 'phone', () {
      late List<Event> sent;
      late Completer<bool> answer;

      Future<void> prepare(WidgetTester tester) async {
        debugDesktopPlatform = desktop;
        _disk.clear();
        sent = [];
        answer = Completer<bool>();
        tester.view.physicalSize = const Size(900, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        addTearDown(() => currentSigner = null);
        SharedPreferences.setMockInitialValues({});
        prefs = await SharedPreferences.getInstance();
        localDatabaseRepository = LocalDatabaseRepository();
        connectivityService = FakeConnectivity();
        botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();
        subscriptionCubit = SubscriptionCubit();
        themeCubit = ThemeCubit();
        addTearDown(botUtilsLoadingProgressCubit.close);
        addTearDown(subscriptionCubit.close);
        addTearDown(themeCubit.close);
        currentUserRelayList = UserRelayList(
          pubkey: _me,
          relays: {},
          createdAt: 0,
          refreshedTimestamp: 0,
        );
        await _startApp(_me);
        await tester.pumpWidget(
          BlocProvider.value(
            value: themeCubit,
            child: TranslationProvider(
              child: Sizer(
                builder: (_, _, _) => MaterialApp(
                  navigatorKey: YNavigator.navigatorKey,
                  navigatorObservers: [BotToastNavigatorObserver()],
                  localizationsDelegates: const [
                    FlutterQuillLocalizations.delegate,
                  ],
                  builder: (context, child) =>
                      Material(child: BotToastInit()(context, child)),
                  home: Builder(
                    builder: (context) {
                      gc = context;
                      return const Text('home');
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      }

      Future<void> settle(WidgetTester tester) async {
        for (var i = 0; i < 4; i++) {
          await tester.pump(const Duration(milliseconds: 200));
        }
      }

      Future<void> open(WidgetTester tester, Widget editor) async {
        unawaited(
          YNavigator.navigatorKey.currentState!.push(
            MaterialPageRoute<void>(builder: (_) => editor),
          ),
        );
        await settle(tester);
      }

      Future<void> back(WidgetTester tester) async {
        await tester.binding.handlePopRoute();
        await settle(tester);
        expect(find.text('home'), findsOneWidget);
      }

      Future<void> finish(WidgetTester tester) async {
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 5));
        BotToast.cleanAll();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 1));
        debugDesktopPlatform = null;
      }

      /// Leaves the app without giving any timer a chance, then starts it anew.
      Future<void> killAndRestart(WidgetTester tester) async {
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await tester.pump();
        final onDisk = {for (final e in _disk.entries) e.key: _copy(e.value)};
        await tester.binding.handlePopRoute();
        await settle(tester);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        _disk
          ..clear()
          ..addAll(onDisk);
        await _startApp(_me);
      }

      NoteEditorScreen note({Map<String, dynamic>? reply}) => NoteEditorScreen(
        replyContent: reply,
        checkPremium: () async => true,
        createCubit: () => WriteNoteCubit(
          null,
          isMention: false,
          isQuote: false,
          resolveRelays: (_) async => ['wss://example.invalid'],
          sendEvent: (event, _) {
            sent.add(event);
            return answer.future;
          },
        ),
      );
      Finder field() => find.byType(EditableText).first;
      String text(WidgetTester tester) =>
          tester.widget<EditableText>(field()).controller.text;
      void publish(WidgetTester tester) =>
          tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onPublish();

      testWidgets('a note is back after typing and closing at once', (
        tester,
      ) async {
        await prepare(tester);
        await open(tester, note());
        await tester.enterText(field(), 'My note');
        YNavigator.navigatorKey.currentState!.pop();
        await settle(tester);
        await _startApp(_me);
        await open(tester, note());
        expect(text(tester), 'My note');
        await back(tester);
        await finish(tester);
      });

      testWidgets('a note is back after the app was killed', (tester) async {
        await prepare(tester);
        await open(tester, note());
        await tester.enterText(field(), 'My note');
        await killAndRestart(tester);
        await open(tester, note());
        expect(text(tester), 'My note');
        await back(tester);
        await finish(tester);
      });

      testWidgets('a cleared note stays empty', (tester) async {
        await prepare(tester);
        await open(tester, note());
        await tester.enterText(field(), 'My note');
        await back(tester);
        await open(tester, note());
        await tester.enterText(field(), '');
        await back(tester);
        await _startApp(_me);
        await open(tester, note());
        expect(text(tester), isEmpty);
        await back(tester);
        await finish(tester);
      });

      testWidgets('a published note does not come back', (tester) async {
        await prepare(tester);
        await open(tester, note());
        await tester.enterText(field(), 'My note');
        final controller = tester.widget<EditableText>(field()).controller;
        publish(tester);
        await tester.pump();
        expect(sent, hasLength(1));
        answer.complete(true);
        await tester.pump();
        // Losing focus changes the controller while the editor slides away.
        controller.selection = const TextSelection.collapsed(offset: 0);
        await settle(tester);
        expect(find.text('home'), findsOneWidget);
        expect(_disk[_me]!.noteDraft, isEmpty);
        expect(_disk[_me]!.replies, isEmpty);
        await finish(tester);
      });

      testWidgets('a note that failed to send is kept', (tester) async {
        await prepare(tester);
        await open(tester, note());
        await tester.enterText(field(), 'My note');
        publish(tester);
        await tester.pump();
        answer.complete(false);
        await settle(tester);
        expect(text(tester), 'My note');
        await back(tester);
        await _startApp(_me);
        await open(tester, note());
        expect(text(tester), 'My note');
        await back(tester);
        await finish(tester);
      });

      testWidgets('text typed while a note is sent is kept', (tester) async {
        await prepare(tester);
        await open(tester, note());
        await tester.enterText(field(), 'My note');
        publish(tester);
        await tester.pump();
        await tester.enterText(field(), 'My note and more');
        answer.complete(true);
        await settle(tester);
        expect(_disk[_me]!.noteDraft, 'My note and more');
        await finish(tester);
      });

      for (final ok in [true, false]) {
        testWidgets(
          'a note closed while sending, then ${ok ? 'sent' : 'not sent'}',
          (tester) async {
            await prepare(tester);
            await open(tester, note());
            await tester.enterText(field(), 'My note');
            publish(tester);
            await tester.pump();
            await back(tester);
            answer.complete(ok);
            await settle(tester);
            expect(_disk[_me]!.noteDraft, ok ? isEmpty : 'My note');
            expect(_disk[_me]!.replies, ok ? isEmpty : hasLength(1));
            await finish(tester);
          },
        );
      }

      for (final typed in [false, true]) {
        testWidgets(
          'a note reopened while sending ${typed ? 'keeps new words' : 'is not '
                    'offered twice'}',
          (tester) async {
            await prepare(tester);
            await open(tester, note());
            await tester.enterText(field(), 'My note');
            tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onPremium();
            await tester.pump();
            publish(tester);
            await tester.pump();
            await back(tester);
            await open(tester, note());
            expect(text(tester), 'My note');
            if (typed) await tester.enterText(field(), 'My note and more');
            answer.complete(true);
            await settle(tester);
            expect(text(tester), typed ? 'My note and more' : isEmpty);
            expect(
              tester.widget<NoteToolbar>(find.byType(NoteToolbar)).isPremium,
              typed,
            );
            await back(tester);
            expect(_disk[_me]!.noteDraft, typed ? 'My note and more' : isEmpty);
            await finish(tester);
          },
        );
      }

      testWidgets('a note never shows in another account', (tester) async {
        await prepare(tester);
        await open(tester, note());
        await tester.enterText(field(), 'My note');
        await _switchTo(_other);
        // Still on screen when the account changes.
        await tester.enterText(field(), 'My note, late');
        await back(tester);
        await open(tester, note());
        expect(text(tester), isEmpty);
        await tester.enterText(field(), 'Other note');
        await back(tester);
        await _switchTo(_me);
        await open(tester, note());
        expect(text(tester), 'My note');
        await back(tester);
        expect(_disk[_other]!.noteDraft, 'Other note');
        await finish(tester);
      });

      testWidgets('logging out keeps the last words for that account', (
        tester,
      ) async {
        await prepare(tester);
        nostrRepository.saveNote(note: 'Last words');
        await _switchTo(null);
        expect(nostrRepository.userDrafts, isNull);
        await tester.pump();
        expect(_disk[_me]!.noteDraft, 'Last words');
        await _switchTo(_other);
        expect(nostrRepository.userDrafts!.noteDraft, isEmpty);
        await _switchTo(_me);
        expect(nostrRepository.userDrafts!.noteDraft, 'Last words');
        await finish(tester);
      });

      testWidgets('texts saved by older versions still open', (tester) async {
        await prepare(tester);
        _disk[_me] = _drafts(_me)
          ..noteDraft = 'Older note'
          ..articleDraft = _oldNewArticle;
        await _startApp(_me);
        await open(tester, note());
        expect(text(tester), 'Older note');
        await back(tester);
        final article = WriteArticleCubit(isDesktop: desktop);
        expect(article.state.title, 'New');
        expect(article.state.content, 'Unfinished new');
        await article.close();
        await finish(tester);
      });

      testWidgets('a reply is kept apart from the note', (tester) async {
        await prepare(tester);
        await open(tester, note(reply: {'id': 'reply', 'pubkey': _other}));
        await tester.enterText(field(), 'My reply');
        await back(tester);
        await open(tester, note());
        expect(text(tester), isEmpty);
        await back(tester);
        await open(tester, note(reply: {'id': 'reply', 'pubkey': _other}));
        expect(text(tester), 'My reply');
        await back(tester);
        await finish(tester);
      });

      testWidgets('a paid note comes back as paid', (tester) async {
        await prepare(tester);
        await open(tester, note());
        await tester.enterText(field(), 'Paid note');
        tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onPremium();
        await tester.pump();
        await killAndRestart(tester);
        await open(tester, note());
        expect(text(tester), 'Paid note');
        expect(
          tester.widget<NoteToolbar>(find.byType(NoteToolbar)).isPremium,
          isTrue,
        );
        await back(tester);
        await finish(tester);
      });

      testWidgets('a note whose planned time has passed is not sent', (
        tester,
      ) async {
        await prepare(tester);
        await open(tester, note());
        tester.widget<NoteToolbar>(find.byType(NoteToolbar)).onSchedule();
        await settle(tester);
        tester
            .widget<CupertinoDatePicker>(find.byType(CupertinoDatePicker))
            .onDateTimeChanged(DateTime.now().add(const Duration(hours: 1)));
        await tester.pump();
        YNavigator.navigatorKey.currentState!.pop();
        await settle(tester);
        await tester.enterText(field(), 'Planned note');
        await back(tester);
        final saved = _disk[_me]!.replies;
        final key = saved.keys.single;
        saved[key] = saved[key]!.replaceFirst(
          RegExp('"scheduled":"[^"]+"'),
          '"scheduled":"2020-01-01T00:00:00.000"',
        );
        await _startApp(_me);
        await open(tester, note());
        expect(find.byType(NoteScheduledChip), findsOneWidget);
        publish(tester);
        await settle(tester);
        expect(sent, isEmpty);
        expect(find.byType(CupertinoDatePicker), findsOneWidget);
        await tester.binding.handlePopRoute();
        await settle(tester);
        await back(tester);
        await finish(tester);
      });

      // ── Articles ─────────────────────────────────────────────────────────

      QuillController body(WidgetTester tester) =>
          tester.widget<QuillEditor>(find.byType(QuillEditor)).controller;
      String shown(WidgetTester tester) =>
          body(tester).document.toPlainText().trim();
      void write(WidgetTester tester, String value) {
        final c = body(tester);
        c.replaceText(
          0,
          c.document.length - 1,
          value,
          TextSelection.collapsed(offset: value.length),
        );
      }

      WriteArticleCubit articleCubit([Article? source]) => WriteArticleCubit(
        article: source,
        isDesktop: desktop,
        deleteDraftEvent: (_) async => true,
        sendEvent: (event, _) {
          sent.add(event);
          return answer.future;
        },
      );

      testWidgets('new and existing articles are kept apart', (tester) async {
        await prepare(tester);
        await open(tester, const ArticleEditorScreen());
        write(tester, 'Unfinished new');
        await back(tester);
        await open(tester, ArticleEditorScreen(article: _article()));
        expect(shown(tester), 'Old body');
        write(tester, 'Changed body');
        await back(tester);
        await open(
          tester,
          ArticleEditorScreen(article: _article(isDraft: true)),
        );
        expect(shown(tester), 'Old body');
        write(tester, 'Changed draft');
        await back(tester);

        await _startApp(_me);
        await open(tester, const ArticleEditorScreen());
        expect(shown(tester), 'Unfinished new');
        await back(tester);
        await open(tester, ArticleEditorScreen(article: _article()));
        expect(shown(tester), 'Changed body');
        await back(tester);
        await open(
          tester,
          ArticleEditorScreen(article: _article(isDraft: true)),
        );
        expect(shown(tester), 'Changed draft');
        await back(tester);
        await finish(tester);
      });

      testWidgets('looking at an article saves nothing', (tester) async {
        await prepare(tester);
        nostrRepository.saveArticleDraft(article: _oldNewArticle);
        await open(
          tester,
          // Reads back differently: `*` lists become `-` lists.
          ArticleEditorScreen(article: _article(content: '* one\n* two')),
        );
        tester
            .widget<AiToolbarSection>(find.byType(AiToolbarSection))
            .onPreview();
        await settle(tester);
        YNavigator.navigatorKey.currentState!.pop();
        await settle(tester);
        await back(tester);
        expect(_disk[_me]!.articleDraft, _oldNewArticle);
        expect(_disk[_me]!.replies, isEmpty);
        await finish(tester);
      });

      testWidgets('an article is back after the app was killed', (
        tester,
      ) async {
        await prepare(tester);
        await open(tester, const ArticleEditorScreen());
        write(tester, 'Unfinished new');
        await killAndRestart(tester);
        await open(tester, const ArticleEditorScreen());
        expect(shown(tester), 'Unfinished new');
        await back(tester);
        await open(tester, ArticleEditorScreen(article: _article()));
        write(tester, 'Changed body');
        await killAndRestart(tester);
        await open(tester, ArticleEditorScreen(article: _article()));
        expect(shown(tester), 'Changed body');
        await back(tester);
        await finish(tester);
      });

      testWidgets('text typed after an AI change is saved too', (tester) async {
        await prepare(tester);
        late Future<void> Function(String) aiWrites;
        await open(
          tester,
          ArticleEditorScreen(
            createAskAiCubit: (read, write, isActive) {
              aiWrites = write;
              return AskAiCubit(
                readMarkdown: read,
                writeMarkdown: write,
                isEditorActive: isActive,
              );
            },
          ),
        );
        await aiWrites('Text from AI');
        await tester.pump();
        write(tester, 'Text from AI, then mine');
        await killAndRestart(tester);
        await open(tester, const ArticleEditorScreen());
        expect(shown(tester), 'Text from AI, then mine');
        await back(tester);
        await finish(tester);
      });

      testWidgets('an emptied new article stays empty', (tester) async {
        await prepare(tester);
        nostrRepository.saveArticleDraft(article: _oldNewArticle);
        final article = articleCubit()
          ..setTitle('')
          ..setContent('');
        await article.close();
        expect(nostrRepository.userDrafts!.articleDraft, isEmpty);
        await finish(tester);
      });

      testWidgets('undoing every change leaves nothing saved', (tester) async {
        await prepare(tester);
        final article = articleCubit(_article())..setContent('Changed');
        expect(nostrRepository.userDrafts!.replies, hasLength(1));
        article.setContent('Old body');
        expect(nostrRepository.userDrafts!.replies, isEmpty);
        await article.close();
        await finish(tester);
      });

      for (final ok in [true, false]) {
        testWidgets(
          'an existing article ${ok ? 'published' : 'not sent'} leaves the new '
          'one alone',
          (tester) async {
            await prepare(tester);
            nostrRepository.saveArticleDraft(article: _oldNewArticle);
            final article = articleCubit(_article())..setContent('Changed');
            answer.complete(ok);
            final done = article.publish(
              isDraft: true,
              signer: currentSigner!,
              onSuccess: (_) {},
            );
            await tester.pump();
            await done;
            expect(sent.single.content, 'Changed');
            article.setContent('Changed');
            await article.close();
            await tester.pump(const Duration(seconds: 1));
            expect(_disk[_me]!.articleDraft, _oldNewArticle);
            expect(_disk[_me]!.replies, ok ? isEmpty : hasLength(1));
            await finish(tester);
          },
        );
      }

      testWidgets('a new article published leaves the changes of an old one', (
        tester,
      ) async {
        await prepare(tester);
        final old = articleCubit(_article())..setContent('Changed');
        await old.close();
        final article = articleCubit()
          ..setTitle('New')
          ..setContent('Body');
        answer.complete(true);
        final done = article.publish(
          isDraft: false,
          signer: currentSigner!,
          onSuccess: (_) {},
        );
        await tester.pump();
        await done;
        await article.close();
        await tester.pump();
        // On disk at once: killing the app now must not bring it back.
        expect(_disk[_me]!.articleDraft, isEmpty);
        expect(_disk[_me]!.replies, hasLength(1));
        await finish(tester);
      });

      for (final typed in [false, true]) {
        testWidgets(
          'an article reopened while sending ${typed ? 'keeps new words' : 'is '
                    'not offered twice'}',
          (tester) async {
            await prepare(tester);
            final first = articleCubit()
              ..setTitle('New')
              ..setContent('Body')
              ..togglePremium();
            // Only paid relays take a paid article; a draft goes anywhere.
            final done = first.publish(
              isDraft: true,
              signer: currentSigner!,
              onSuccess: (_) {},
            );
            await tester.pump();
            await first.close();
            await open(tester, const ArticleEditorScreen());
            expect(shown(tester), 'Body');
            if (typed) write(tester, 'Body and more');
            await tester.pump();
            answer.complete(true);
            await tester.pump();
            await done;
            await settle(tester);
            expect(shown(tester), typed ? 'Body and more' : isEmpty);
            await back(tester);
            final again = articleCubit();
            expect(again.state.content, typed ? 'Body and more' : isEmpty);
            expect(again.state.title, typed ? 'New' : isEmpty);
            expect(again.state.isPremium, typed);
            await again.close();
            await finish(tester);
          },
        );
      }

      testWidgets('words typed while an old article is sent come back', (
        tester,
      ) async {
        await prepare(tester);
        final edit = articleCubit(_article())..setContent('Changed');
        final done = edit.publish(
          isDraft: true,
          signer: currentSigner!,
          onSuccess: (_) {},
        );
        await tester.pump();
        edit.setContent('Changed and more');
        answer.complete(true);
        await tester.pump();
        await done;
        edit.setContent('Changed and even more');
        await edit.close();
        final now = articleCubit(
          _article(
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              sent.single.createdAt * 1000,
            ),
            content: 'Changed',
          ),
        );
        expect(now.state.content, 'Changed and even more');
        await now.close();
        await finish(tester);
      });

      testWidgets('words typed while sending survive a slow clock', (
        tester,
      ) async {
        await prepare(tester);
        final ahead = DateTime.now().add(const Duration(hours: 1));
        final edit = articleCubit(_article(createdAt: ahead))
          ..setContent('Changed');
        final done = edit.publish(
          isDraft: true,
          signer: currentSigner!,
          onSuccess: (_) {},
        );
        await tester.pump();
        edit.setContent('Changed and more');
        answer.complete(true);
        await tester.pump();
        await done;
        await edit.close();
        final now = articleCubit(
          _article(
            createdAt: DateTime.fromMillisecondsSinceEpoch(
              sent.single.createdAt * 1000,
            ),
          ),
        );
        expect(now.state.content, 'Changed and more');
        await now.close();
        await finish(tester);
      });

      testWidgets('older changes keep an article paid', (tester) async {
        await prepare(tester);
        final edit = articleCubit(_article())..setContent('Changed');
        await edit.close();
        final paid = articleCubit(_article(isPremium: true));
        expect(paid.state.content, 'Changed');
        expect(paid.state.isPremium, isTrue);
        await paid.close();
        await finish(tester);
      });

      testWidgets('a paid article comes back as paid', (tester) async {
        await prepare(tester);
        final article = articleCubit()
          ..setTitle('New')
          ..setContent('Body')
          ..togglePremium();
        await article.close();
        nostrRepository.flushUserDraft();
        await tester.pump();
        await _startApp(_me);
        final again = articleCubit();
        expect(again.state.isPremium, isTrue);
        again.deleteDraft();
        await settle(tester);
        expect(again.state.isPremium, isFalse);
        await again.close();
        await finish(tester);
      });

      testWidgets('a version saved elsewhere later wins', (tester) async {
        await prepare(tester);
        final edit = articleCubit(_article())..setContent('Changed');
        await edit.close();
        final newer = articleCubit(
          _article(
            createdAt: DateTime.now().add(const Duration(hours: 1)),
            content: 'From the website',
          ),
        );
        expect(newer.state.content, 'From the website');
        await newer.close();
        // A relay can still answer with an older copy.
        final older = articleCubit(_article(createdAt: DateTime(2024)));
        expect(older.state.content, 'Changed');
        await older.close();
        await finish(tester);
      });

      testWidgets('unreadable saved changes do not block an article', (
        tester,
      ) async {
        await prepare(tester);
        nostrRepository.saveNoteReply(
          note: '{"version":"x"}',
          replyId: 'yaki.article.edit.v1:${EventKind.LONG_FORM}:old',
        );
        final article = articleCubit(_article());
        expect(article.state.content, 'Old body');
        await article.close();
        await finish(tester);
      });

      testWidgets('deleting the changes brings the saved article back', (
        tester,
      ) async {
        await prepare(tester);
        nostrRepository.saveArticleDraft(article: _oldNewArticle);
        await open(tester, ArticleEditorScreen(article: _article()));
        write(tester, 'Changed body');
        tester
            .widget<AiToolbarSection>(find.byType(AiToolbarSection))
            .onDeleteDraft();
        await settle(tester);
        expect(
          find.text(t.article_editor_discard_changes_desc),
          findsOneWidget,
        );
        await tester.tap(find.text(t.content_delete_draft));
        await settle(tester);
        expect(shown(tester), 'Old body');
        if (!desktop) expect(find.text('Old title'), findsOneWidget);
        await back(tester);
        expect(_disk[_me]!.articleDraft, _oldNewArticle);
        expect(_disk[_me]!.replies, isEmpty);
        await finish(tester);
      });

      testWidgets('article changes never reach another account', (
        tester,
      ) async {
        await prepare(tester);
        final article = articleCubit(_article())..setContent('Changed');
        await _switchTo(_other);
        article.setContent('Changed late');
        await article.close();
        expect(nostrRepository.userDrafts!.replies, isEmpty);
        expect(nostrRepository.userDrafts!.articleDraft, isEmpty);
        await _switchTo(_me);
        final again = articleCubit(_article());
        expect(again.state.content, 'Changed');
        await again.close();
        await finish(tester);
      });
    });
  }
}
