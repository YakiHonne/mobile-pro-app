import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/bot_utils_loading_progress_cubit/bot_utils_loading_progress_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/write_article_cubit/write_article_cubit.dart';
import 'package:yaki_pro/logic/write_note_cubit/write_note_cubit.dart';
import 'package:yaki_pro/models/article_model.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';

import 'desktop_article_editor_integration_test.dart' show FixtureSigner;
import 'desktop_note_draft_workflow_test.dart' show NoteDraftFixture;

final _owner = 'a' * 64;
final _other = 'b' * 64;

class _Signer extends FixtureSigner {
  _Signer(super.key, {this.hold});
  final Completer<void>? hold;
  @override
  bool isGuest() => false;
  @override
  Future<void> sign(Event event) async {
    await hold?.future;
    event.sig = 'synthetic';
  }
}

class _Drafts extends NoteDraftFixture {
  _Drafts(super.owner);
  @override
  void saveArticleDraft({required String article}) =>
      userDrafts!.articleDraft = article;
}

late _Signer _signer;
late _Drafts _drafts;

Future<void> _start(WidgetTester tester, {Completer<void>? hold}) async {
  botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();
  addTearDown(botUtilsLoadingProgressCubit.close);
  _signer = _Signer(_owner, hold: hold);
  _drafts = _Drafts(_owner);
  currentSigner = _signer;
  nostrRepository = _drafts;
  addTearDown(() => currentSigner = null);
  currentUserRelayList = UserRelayList(
    pubkey: _owner,
    relays: {},
    createdAt: 0,
    refreshedTimestamp: 0,
  );
  SharedPreferences.setMockInitialValues({});
  prefs = await SharedPreferences.getInstance();
  localDatabaseRepository = LocalDatabaseRepository();
  themeCubit = ThemeCubit();
  addTearDown(themeCubit.close);
  await tester.pumpWidget(
    BlocProvider.value(
      value: themeCubit,
      child: TranslationProvider(
        child: MaterialApp(
          navigatorKey: YNavigator.navigatorKey,
          builder: BotToastInit(),
          navigatorObservers: [BotToastNavigatorObserver()],
          home: Builder(
            builder: (context) {
              gc = context;
              return const Scaffold(body: Text('fixture'));
            },
          ),
        ),
      ),
    ),
  );
}

Future<void> _finish(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pump(const Duration(seconds: 4));
  await tester.pump(const Duration(seconds: 1));
  BotToast.cleanAll();
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 1));
}

/// The same data and signer change a real switch makes.
_Drafts _switchAccount() {
  _drafts.active = false;
  currentSigner = _Signer(_other);
  return nostrRepository = _Drafts(_other)
    ..userDrafts!.articleDraft = 'other article'
    ..userDrafts!.noteDraft = 'other note';
}

Article _remoteDraft() => Article(
  id: 'old-draft-event',
  identifier: 'draft',
  // A foreign author keeps the version lookup offline.
  pubkey: 'c' * 64,
  title: 'Remote',
  summary: '',
  image: '',
  createdAt: DateTime(2025),
  publishedAt: DateTime(2025),
  client: '',
  content: 'Body',
  hashTags: const [],
  isSensitive: false,
  isDraft: true,
  relays: const {},
  zapsSplits: const [],
  pTags: const [],
  stringifiedEvent: '',
);

void main() {
  for (final desktop in [false, true]) {
    final where = desktop ? 'desktop' : 'mobile';
    final noteSent = desktop
        ? t.desktopRelayAccepted
        : t.note_editor_publish_success;
    final noteFailed = desktop
        ? t.desktopSendUnconfirmed
        : t.note_editor_error_sending;
    final articleSent = desktop
        ? t.desktopRelayAccepted
        : t.article_editor_published;
    final articleFailed = desktop
        ? t.desktopSendUnconfirmed
        : t.article_editor_error_sending;

    group('note on $where', () {
      late Completer<bool> result;
      late WriteNoteCubit note;
      late int sent;
      late bool open;

      Future<void> post(WidgetTester tester) {
        result = Completer<bool>();
        sent = 0;
        open = true;
        note = WriteNoteCubit(
          null,
          isMention: false,
          isQuote: false,
          isDesktop: desktop,
          resolveRelays: (_) async => ['wss://example.invalid'],
          sendEvent: (_, _) {
            sent++;
            return result.future;
          },
        );
        return note.postNote(
          content: 'Synthetic note',
          signer: _signer,
          onSuccess: (_) {},
          isCurrent: () => open,
          resetDraft: !desktop,
        );
      }

      void close() {
        open = false;
        unawaited(note.close());
      }

      testWidgets('closed while sending, then success', (tester) async {
        await _start(tester);
        _drafts.userDrafts!.noteDraft = 'Synthetic note';
        final operation = post(tester);
        await tester.pump();
        expect(sent, 1);
        close();
        result.complete(true);
        await operation;
        await tester.pump();
        expect(find.text(noteSent), findsOneWidget);
        expect(sent, 1);
        if (!desktop) expect(_drafts.userDrafts!.noteDraft, isEmpty);
        await _finish(tester);
      });

      testWidgets('closed while sending, then failure', (tester) async {
        await _start(tester);
        _drafts.userDrafts!.noteDraft = 'Synthetic note';
        final operation = post(tester);
        await tester.pump();
        close();
        result.complete(false);
        await operation;
        await tester.pump();
        expect(find.text(noteFailed), findsOneWidget);
        expect(_drafts.userDrafts!.noteDraft, 'Synthetic note');
        expect(sent, 1);
        await _finish(tester);
      });

      testWidgets('closed while signing is still sent once', (tester) async {
        final hold = Completer<void>();
        await _start(tester, hold: hold);
        final operation = post(tester);
        await tester.pump();
        expect(sent, 0);
        close();
        hold.complete();
        await tester.pump();
        result.complete(true);
        await operation;
        await tester.pump();
        expect(sent, 1);
        expect(find.text(noteSent), findsOneWidget);
        await _finish(tester);
      });

      testWidgets('closed while signing, account switched, not sent', (
        tester,
      ) async {
        final hold = Completer<void>();
        await _start(tester, hold: hold);
        final operation = post(tester);
        await tester.pump();
        close();
        final other = _switchAccount();
        hold.complete();
        await tester.pump();
        await operation;
        expect(sent, 0);
        expect(other.userDrafts!.noteDraft, 'other note');
        await _finish(tester);
      });

      testWidgets('a newer draft survives the late success', (tester) async {
        await _start(tester);
        _drafts.userDrafts!.noteDraft = 'Synthetic note';
        final operation = post(tester);
        await tester.pump();
        close();
        _drafts.saveNote(note: 'Newer note');
        result.complete(true);
        await operation;
        await tester.pump();
        expect(find.text(noteSent), findsOneWidget);
        expect(_drafts.userDrafts!.noteDraft, 'Newer note');
        await _finish(tester);
      });

      testWidgets('an account switch leaves both accounts alone', (
        tester,
      ) async {
        await _start(tester);
        _drafts.userDrafts!.noteDraft = 'Synthetic note';
        final operation = post(tester);
        await tester.pump();
        close();
        final other = _switchAccount();
        result.complete(true);
        await operation;
        await tester.pump();
        expect(find.text(noteSent), findsNothing);
        expect(other.userDrafts!.noteDraft, 'other note');
        expect(_drafts.userDrafts!.noteDraft, 'Synthetic note');
        await _finish(tester);
      });
    });

    group('article on $where', () {
      late Completer<bool> result;
      late WriteArticleCubit article;
      late int sent;
      late int callbacks;
      late List<String> deleted;

      WriteArticleCubit create([Article? source]) => WriteArticleCubit(
        article: source,
        isDesktop: desktop,
        deleteDraftEvent: (id) async {
          deleted.add(id);
          return true;
        },
        sendEvent: (_, _) {
          sent++;
          return result.future;
        },
      );

      Future<void> publish({Article? source}) {
        result = Completer<bool>();
        sent = 0;
        callbacks = 0;
        deleted = [];
        article = create(source);
        article.setTitle('Sent title');
        article.setContent('Sent body');
        return article.publish(
          isDraft: false,
          signer: _signer,
          onSuccess: (_) => callbacks++,
        );
      }

      testWidgets('closed while sending, then success', (tester) async {
        await _start(tester);
        final operation = publish(source: _remoteDraft());
        await tester.pump();
        expect(sent, 1);
        expect(_drafts.userDrafts!.articleDraft, contains('Sent title'));
        unawaited(article.close());
        result.complete(true);
        await operation;
        await tester.pump();
        expect(find.text(articleSent), findsOneWidget);
        expect(_drafts.userDrafts!.articleDraft, isEmpty);
        expect(deleted, desktop ? isEmpty : ['old-draft-event']);
        expect(callbacks, 0);
        expect(sent, 1);
        await _finish(tester);
      });

      testWidgets('closed while sending, then failure', (tester) async {
        await _start(tester);
        final operation = publish(source: _remoteDraft());
        await tester.pump();
        unawaited(article.close());
        result.complete(false);
        await operation;
        await tester.pump();
        expect(find.text(articleFailed), findsOneWidget);
        expect(_drafts.userDrafts!.articleDraft, contains('Sent title'));
        expect(deleted, isEmpty);
        expect(sent, 1);
        await _finish(tester);
      });

      testWidgets('closed while sending, then an exception', (tester) async {
        await _start(tester);
        final operation = publish();
        await tester.pump();
        unawaited(article.close());
        result.completeError(StateError('synthetic timeout'));
        await operation;
        await tester.pump();
        expect(find.text(articleFailed), findsOneWidget);
        expect(_drafts.userDrafts!.articleDraft, contains('Sent title'));
        await _finish(tester);
      });

      testWidgets('a reopened editor keeps its newer draft', (tester) async {
        await _start(tester);
        final operation = publish();
        await tester.pump();
        unawaited(article.close());
        final reopened = create();
        addTearDown(reopened.close);
        reopened.setTitle('Newer title');
        result.complete(true);
        await operation;
        await tester.pump();
        expect(find.text(articleSent), findsOneWidget);
        expect(_drafts.userDrafts!.articleDraft, contains('Newer title'));
        expect(reopened.state.title, 'Newer title');
        await _finish(tester);
      });

      testWidgets('closed and reopened while preparing keeps the newer draft', (
        tester,
      ) async {
        await _start(tester);
        final operation = publish();
        unawaited(article.close());
        final reopened = create();
        addTearDown(reopened.close);
        reopened.setTitle('Newer title');
        await tester.pump();
        expect(sent, 1);
        result.complete(true);
        await operation;
        await tester.pump();
        expect(find.text(articleSent), findsOneWidget);
        expect(_drafts.userDrafts!.articleDraft, contains('Newer title'));
        await _finish(tester);
      });

      testWidgets('an account switch leaves both accounts alone', (
        tester,
      ) async {
        await _start(tester);
        final operation = publish(source: _remoteDraft());
        await tester.pump();
        unawaited(article.close());
        final other = _switchAccount();
        result.complete(true);
        await operation;
        await tester.pump();
        expect(find.text(articleSent), findsNothing);
        expect(other.userDrafts!.articleDraft, 'other article');
        expect(_drafts.userDrafts!.articleDraft, contains('Sent title'));
        expect(deleted, isEmpty);
        await _finish(tester);
      });

      testWidgets('an editor left open does not write to the next account', (
        tester,
      ) async {
        await _start(tester);
        article = create();
        addTearDown(article.close);
        final other = _switchAccount();
        article.setContent('Text of the first account');
        expect(other.userDrafts!.articleDraft, 'other article');
        await _finish(tester);
      });
    });
  }
}
