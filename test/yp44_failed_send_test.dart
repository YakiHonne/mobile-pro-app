import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/core/nostr_core_repository.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/services/schedule_dvm_service.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/bot_utils_loading_progress_cubit/bot_utils_loading_progress_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/unsent_events_cubit/unsent_events_cubit.dart';
import 'package:yaki_pro/logic/write_article_cubit/write_article_cubit.dart';
import 'package:yaki_pro/logic/write_note_cubit/write_note_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/repositories/nostr_functions_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';

import 'desktop_article_editor_integration_test.dart' show FixtureSigner;
import 'desktop_note_draft_workflow_test.dart' show NoteDraftFixture;
import 'yp44_fakes.dart';

const _relay = 'wss://relay.example';
final _me = 'a' * 64;

class _Signer extends FixtureSigner {
  _Signer(super.key);
  @override
  bool isGuest() => false;
  @override
  Future<void> sign(Event event) async => event.sig = 'synthetic';
}

class _Drafts extends NoteDraftFixture {
  _Drafts(super.owner);
  @override
  void saveArticleDraft({required String article}) =>
      userDrafts!.articleDraft = article;
}

/// The editors on a phone, with the real sending code and a silent relay.
void main() {
  late FakeConnectivity connectivity;
  late SilentRelay relay;
  late _Signer signer;
  late _Drafts drafts;

  Future<void> start(WidgetTester tester, {required bool online}) async {
    connectivityService = connectivity = FakeConnectivity()
      ..isConnected = online;
    botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();
    addTearDown(botUtilsLoadingProgressCubit.close);
    currentSigner = signer = _Signer(_me);
    addTearDown(() => currentSigner = null);
    nostrRepository = drafts = _Drafts(_me);
    currentUserRelayList = UserRelayList(
      pubkey: _me,
      relays: {_relay: ReadWriteMarker.readWrite},
      createdAt: 0,
      refreshedTimestamp: 0,
    );
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    unsentEventsCubit = UnsentEventsCubit(replayEnabled: true);
    relay = SilentRelay();
    nc = NostrCore(db: FakeDb(), loadRemoteCache: false);
    nc.webSockets = {_relay: relay};
    nc.connectStatus = {_relay: 1};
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

  /// Until the send has given up.
  Future<void> giveUp(WidgetTester tester) async {
    for (var i = 0; i < 13; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> finish(WidgetTester tester) async {
    expect(unsentEventsCubit.state.events, isEmpty);
    await tester.pump(const Duration(seconds: 20));
    expect(relay.received, hasLength(1));
    expect(tester.takeException(), isNull);
    BotToast.cleanAll();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await unsentEventsCubit.close();
    await nc.dispose();
  }

  for (final online in [true, false]) {
    String expected() => online ? t.send_unconfirmed : t.send_offline;
    final where = online ? 'online' : 'offline';

    testWidgets('a note nobody answers is sent once and kept ($where)', (
      tester,
    ) async {
      await start(tester, online: online);
      final note = WriteNoteCubit(
        null,
        isMention: false,
        isQuote: false,
        isDesktop: false,
      );
      drafts.userDrafts!.noteDraft = 'My note';
      var published = 0;
      final posting = note.postNote(
        content: 'My note',
        signer: signer,
        onSuccess: (_) => published++,
      );
      await giveUp(tester);
      await posting;
      expect(find.text(expected()), findsOneWidget);
      expect(published, 0);
      expect(drafts.userDrafts!.noteDraft, 'My note');
      await finish(tester);
      await note.close();
    });

    for (final isDraft in [false, true]) {
      testWidgets('an article nobody answers is sent once and kept '
          '($where, draft $isDraft)', (tester) async {
        await start(tester, online: online);
        final article = WriteArticleCubit(isDesktop: false)
          ..setTitle('My title')
          ..setContent('My body');
        var published = 0;
        final publishing = article.publish(
          isDraft: isDraft,
          signer: signer,
          onSuccess: (_) => published++,
        );
        await giveUp(tester);
        await publishing;
        expect(find.text(expected()), findsOneWidget);
        expect(published, 0);
        expect(drafts.userDrafts!.articleDraft, contains('My body'));
        await finish(tester);
        await article.close();
      });
    }
  }

  testWidgets('a connection lost while sending is not called "no internet"', (
    tester,
  ) async {
    await start(tester, online: true);
    final note = WriteNoteCubit(
      null,
      isMention: false,
      isQuote: false,
      isDesktop: false,
    );
    final posting = note.postNote(
      content: 'My note',
      signer: signer,
      onSuccess: (_) => fail('not sent'),
    );
    await tester.pump(const Duration(milliseconds: 700));
    connectivity.isConnected = false;
    await giveUp(tester);
    await posting;
    expect(find.text(t.send_unconfirmed), findsOneWidget);
    await finish(tester);
    await note.close();
  });

  testWidgets('a request to schedule a note is never sent again later', (
    tester,
  ) async {
    await start(tester, online: true);
    final request = await Event.genEvent(
      kind: 1059,
      tags: const [],
      content: 'made-up request',
      signer: signer,
    );
    bool? sent;
    NostrFunctionsRepository.scheduleDvm
        .publish(request!, relays: [_relay], background: false)
        .then((value) => sent = value);
    await giveUp(tester);
    expect(sent, isFalse);
    await finish(tester);
  });

  testWidgets('a note the scheduling service never got says it failed', (
    tester,
  ) async {
    await start(tester, online: true);
    final note = WriteNoteCubit(
      null,
      isMention: false,
      isQuote: false,
      isDesktop: false,
      scheduler: (_, _, _) async =>
          const ScheduleDvmResult(ScheduleDvmStatus.unavailable),
    );
    await note.postNote(
      content: 'My note',
      signer: signer,
      onSuccess: (_) => fail('not sent'),
      scheduled: DateTime.now().add(const Duration(days: 1)),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(t.note_editor_error_sending), findsOneWidget);
    expect(find.text(t.send_unconfirmed), findsNothing);
    expect(relay.received, isEmpty);
    await note.close();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
    await unsentEventsCubit.close();
    await nc.dispose();
  });
}
