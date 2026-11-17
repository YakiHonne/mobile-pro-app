import 'dart:async';
import 'package:flutter/material.dart';
import 'package:bot_toast/bot_toast.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:yaki_pro/i18n/translations/translations.g.dart';
import 'package:yaki_pro/logic/bot_utils_loading_progress_cubit/bot_utils_loading_progress_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/write_article_cubit/write_article_cubit.dart';
import 'package:yaki_pro/logic/write_note_cubit/write_note_cubit.dart';
import 'desktop_article_editor_integration_test.dart'
    show FixtureDraftRepository, FixtureSigner;

class SyntheticSigner extends FixtureSigner {
  @override
  bool isGuest() => false;
  @override
  Future<void> sign(Event event) async => event.sig = 'synthetic';
}

class DelayedSigner extends FixtureSigner {
  final entered = Completer<void>();
  final release = Completer<void>();
  @override
  String getPublicKey() => 'a' * 64;
  @override
  bool isGuest() => false;
  @override
  Future<void> sign(Event event) async {
    entered.complete();
    await release.future;
    event.sig = 'synthetic';
  }
}

void main() {
  test('stale article and note actions stop before signing', () async {
    currentSigner = FixtureSigner();
    nostrRepository = FixtureDraftRepository();
    addTearDown(() => currentSigner = null);
    final article = WriteArticleCubit();
    final note = WriteNoteCubit(null, isMention: false, isQuote: false);
    addTearDown(article.close);
    addTearDown(note.close);
    article.setTitle('Synthetic title');
    article.setContent('Synthetic body');
    final oldSigner = currentSigner!;
    currentSigner = FixtureSigner('new-account');
    var called = false;
    await article.publish(
      isDraft: false,
      signer: oldSigner,
      onSuccess: (_) => called = true,
    );
    await note.postNote(
      content: 'Synthetic note',
      signer: oldSigner,
      onSuccess: (_) => called = true,
      isCurrent: () => false,
    );
    expect(called, isFalse);
    expect(
      nostrRepository.userDrafts!.articleDraft,
      contains('Synthetic title'),
    );
  });
  test(
    'same-key signer replacement invalidates the old article editor',
    () async {
      final signer = FixtureSigner();
      currentSigner = signer;
      nostrRepository = FixtureDraftRepository();
      addTearDown(() => currentSigner = null);
      final article = WriteArticleCubit();
      addTearDown(article.close);
      article.setTitle('Before replacement');
      final saved = nostrRepository.userDrafts!.articleDraft;
      currentSigner = FixtureSigner(signer.getPublicKey());
      article.setTitle('Stale edit');
      expect(nostrRepository.userDrafts!.articleDraft, saved);
      expect(article.canApplyEditorResult, isFalse);
    },
  );
  testWidgets('note signing result is discarded after account change', (
    tester,
  ) async {
    botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();
    addTearDown(botUtilsLoadingProgressCubit.close);
    final signer = DelayedSigner();
    currentSigner = signer;
    nostrRepository = FixtureDraftRepository();
    addTearDown(() => currentSigner = null);
    final note = WriteNoteCubit(null, isMention: false, isQuote: false);
    addTearDown(note.close);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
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
    );
    var active = true;
    var succeeded = false;
    final operation = note.postNote(
      content: 'Synthetic',
      signer: signer,
      scheduled: DateTime.now().add(const Duration(days: 1)),
      onSuccess: (_) => succeeded = true,
      isCurrent: () => active,
    );
    await tester.pump();
    expect(signer.entered.isCompleted, isTrue);
    active = false;
    currentSigner = FixtureSigner('other-account');
    signer.release.complete();
    await tester.pump();
    await operation;
    expect(succeeded, isFalse);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
  testWidgets('failed and delayed synthetic article sends preserve edits', (
    tester,
  ) async {
    botUtilsLoadingProgressCubit = BotUtilsLoadingProgressCubit();
    addTearDown(botUtilsLoadingProgressCubit.close);
    final signer = SyntheticSigner();
    currentSigner = signer;
    nostrRepository = FixtureDraftRepository();
    currentUserRelayList = UserRelayList(
      pubkey: signer.getPublicKey(),
      relays: {},
      createdAt: 0,
      refreshedTimestamp: 0,
    );
    addTearDown(() => currentSigner = null);
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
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
    );
    var sent = 0;
    var callbacks = 0;
    final pending = Completer<bool>();
    final switched = Completer<bool>();
    final article = WriteArticleCubit(
      sendEvent: (event, relays) {
        sent++;
        return sent == 1
            ? Future.value(false)
            : sent == 2
            ? pending.future
            : switched.future;
      },
    );
    addTearDown(article.close);
    article.setTitle('Synthetic title');
    article.setContent('Synthetic body');
    await article.publish(
      isDraft: false,
      signer: signer,
      onSuccess: (_) => callbacks++,
    );
    expect(sent, 1);
    expect(
      nostrRepository.userDrafts!.articleDraft,
      contains('Synthetic title'),
    );
    final operation = article.publish(
      isDraft: false,
      signer: signer,
      onSuccess: (_) => callbacks++,
    );
    await tester.pump();
    expect(sent, 2);
    article.setTitle('Edited while sending');
    pending.complete(true);
    await operation;
    expect(callbacks, 0);
    expect(
      nostrRepository.userDrafts!.articleDraft,
      contains('Edited while sending'),
    );
    final afterSwitch = article.publish(
      isDraft: false,
      signer: signer,
      onSuccess: (_) => callbacks++,
    );
    await tester.pump();
    expect(sent, 3);
    currentSigner = FixtureSigner('other-account');
    switched.complete(true);
    await afterSwitch;
    expect(callbacks, 0);
    expect(
      nostrRepository.userDrafts!.articleDraft,
      contains('Edited while sending'),
    );
    expect(tester.takeException(), isNull);
    BotToast.cleanAll();
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
