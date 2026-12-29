import 'dart:async';

import 'package:bot_toast/bot_toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/models/models.dart' show UserRelayList;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/bot_utils_loading_progress_cubit/bot_utils_loading_progress_cubit.dart';
import 'package:yaki_pro/logic/subscription_cubit/subscription_cubit.dart';
import 'package:yaki_pro/logic/theme_cubit/theme_cubit.dart';
import 'package:yaki_pro/logic/write_note_cubit/write_note_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/routes/navigator.dart';
import 'package:yaki_pro/views/write_note/note_editor_screen.dart';
import 'package:yaki_pro/views/write_note/widgets/note_app_bar.dart';

import 'desktop_note_draft_workflow_test.dart'
    show FixtureNoteSigner, NoteDraftFixture;

void main() {
  late NoteDraftFixture drafts;
  late Completer<bool> result;
  late int sent;

  Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(
    BlocProvider.value(
      value: themeCubit,
      child: TranslationProvider(
        child: MaterialApp(
          navigatorKey: YNavigator.navigatorKey,
          builder: BotToastInit(),
          navigatorObservers: [BotToastNavigatorObserver()],
          home: Sizer(
            builder: (_, _, _) => Builder(
              builder: (context) {
                gc = context;
                return Scaffold(body: child);
              },
            ),
          ),
        ),
      ),
    ),
  );

  Future<void> sendAndClose(
    WidgetTester tester, {
    Map<String, dynamic>? reply,
  }) async {
    final signer = FixtureNoteSigner();
    drafts = NoteDraftFixture(signer.getPublicKey());
    result = Completer<bool>();
    sent = 0;
    currentSigner = signer;
    nostrRepository = drafts;
    currentUserRelayList = UserRelayList(
      pubkey: signer.getPublicKey(),
      relays: {},
      createdAt: 0,
      refreshedTimestamp: 0,
    );
    botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();
    subscriptionCubit = SubscriptionCubit();
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    themeCubit = ThemeCubit();
    addTearDown(() => currentSigner = null);
    addTearDown(botUtilsLoadingProgressCubit.close);
    addTearDown(subscriptionCubit.close);
    addTearDown(themeCubit.close);

    await show(
      tester,
      NoteEditorScreen(
        replyContent: reply,
        createCubit: () => WriteNoteCubit(
          null,
          isMention: false,
          isQuote: false,
          resolveRelays: (_) async => ['wss://example.invalid'],
          sendEvent: (_, _) {
            sent++;
            return result.future;
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(EditableText).first, 'Synthetic note');
    await tester.pump();
    tester.widget<NoteAppBar>(find.byType(NoteAppBar)).onPublish();
    await tester.pump(const Duration(milliseconds: 500));
    expect(sent, 1);
    expect(drafts.userDrafts!.replies, isNotEmpty);
    await show(tester, const Text('closed'));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> finish(WidgetTester tester, bool isSent) async {
    result.complete(isSent);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  }

  Future<void> cleanUp(WidgetTester tester) async {
    BotToast.cleanAll();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('a note sent after closing leaves no saved text', (tester) async {
    await sendAndClose(tester);
    await finish(tester, true);
    expect(find.text(t.desktopRelayAccepted), findsOneWidget);
    expect(find.text('closed'), findsOneWidget);
    expect(drafts.userDrafts!.noteDraft, isEmpty);
    expect(drafts.userDrafts!.replies, isEmpty);
    await cleanUp(tester);
  });

  testWidgets('a reply sent after closing leaves no saved text', (
    tester,
  ) async {
    await sendAndClose(tester, reply: {'id': 'reply-id', 'pubkey': 'b' * 64});
    await finish(tester, true);
    expect(drafts.userDrafts!.replies, isEmpty);
    await cleanUp(tester);
  });

  testWidgets('a failed note keeps its saved text', (tester) async {
    await sendAndClose(tester);
    await finish(tester, false);
    expect(find.text(t.desktopSendUnconfirmed), findsOneWidget);
    expect(drafts.userDrafts!.noteDraft, 'Synthetic note');
    expect(drafts.userDrafts!.replies, isNotEmpty);
    await cleanUp(tester);
  });

  testWidgets('newer text written after closing is kept', (tester) async {
    await sendAndClose(tester);
    drafts.userDrafts!.noteDraft = 'Newer note';
    await finish(tester, true);
    expect(drafts.userDrafts!.noteDraft, 'Newer note');
    await cleanUp(tester);
  });

  testWidgets('another account is left alone', (tester) async {
    await sendAndClose(tester);
    final other = NoteDraftFixture('other')..userDrafts!.noteDraft = 'Other';
    drafts.active = false;
    nostrRepository = other;
    currentSigner = null;
    await finish(tester, true);
    expect(other.userDrafts!.noteDraft, 'Other');
    expect(drafts.userDrafts!.noteDraft, 'Synthetic note');
    expect(find.text(t.desktopRelayAccepted), findsNothing);
    await cleanUp(tester);
  });
}
