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
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';

import 'desktop_note_draft_workflow_test.dart'
    show FixtureNoteSigner, NoteDraftFixture;
import 'yp44_fakes.dart';

class _Drafts extends NoteDraftFixture {
  _Drafts(super.owner);
  @override
  void saveArticleDraft({required String article}) =>
      userDrafts!.articleDraft = article;
}

void main() {
  late _Drafts drafts;
  late EventSigner signer;

  Future<void> start(WidgetTester tester) async {
    signer = FixtureNoteSigner();
    drafts = _Drafts(signer.getPublicKey());
    currentSigner = signer;
    nostrRepository = drafts;
    currentUserRelayList = UserRelayList(
      pubkey: signer.getPublicKey(),
      relays: {},
      createdAt: 0,
      refreshedTimestamp: 0,
    );
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    connectivityService = FakeConnectivity();
    botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();
    themeCubit = ThemeCubit();
    addTearDown(() => currentSigner = null);
    addTearDown(botUtilsLoadingProgressCubit.close);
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

  Future<void> finish(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    await tester.pump(const Duration(seconds: 1));
    BotToast.cleanAll();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  }

  for (final desktop in [false, true]) {
    final where = desktop ? 'desktop' : 'phone';

    testWidgets('a published article does not come back as a draft on $where', (
      tester,
    ) async {
      await start(tester);
      final article = WriteArticleCubit(
        isDesktop: desktop,
        sendEvent: (_, _) async => true,
      );
      addTearDown(article.close);
      article
        ..setTitle('Title')
        ..setContent('Body');
      expect(drafts.userDrafts!.articleDraft, isNotEmpty);
      await article.publish(isDraft: false, signer: signer, onSuccess: (_) {});
      expect(drafts.userDrafts!.articleDraft, isEmpty);

      // What the editor does while it leaves the screen.
      article.setContent('Body');
      expect(drafts.userDrafts!.articleDraft, isEmpty);

      article.setContent('Body and more');
      expect(drafts.userDrafts!.articleDraft, contains('Body and more'));
      article.setContent('Body');
      expect(drafts.userDrafts!.articleDraft, isNot(contains('and more')));
      await finish(tester);
    });
  }

  testWidgets('a phone note whose send throws shows the failure', (
    tester,
  ) async {
    await start(tester);
    final note = WriteNoteCubit(
      null,
      isMention: false,
      isQuote: false,
      isDesktop: false,
      resolveRelays: (_) async => ['wss://example.invalid'],
      sendEvent: (_, _) async => throw StateError('synthetic'),
    );
    addTearDown(note.close);
    Object? error;
    unawaited(
      note
          .postNote(content: 'Note', signer: signer, onSuccess: (_) {})
          .catchError((Object e) => error = e),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(error, isStateError);
    expect(find.text(t.send_unconfirmed), findsOneWidget);
    await finish(tester);
  });
}
