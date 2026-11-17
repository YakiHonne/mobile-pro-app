import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/models/user_drafts.dart';
import 'package:yaki_pro/desktop/account_draft_coordinator.dart';

UserDrafts draft(String owner, String article) => UserDrafts(
  pubkey: owner,
  articleDraft: article,
  noteDraft: '',
  replies: {},
  smartWidgetsDraft: {},
);

void main() {
  test('late loads cannot replace a newer account', () async {
    final first = Completer<UserDrafts?>();
    final store = AccountDraftCoordinator(
      load: (owner) =>
          owner == 'a' ? first.future : Future.value(draft(owner, 'b')),
      save: (_) async {},
    );
    final old = store.select('a');
    await Future<void>.delayed(Duration.zero);
    final oldGeneration = store.generation;
    expect((await store.select('b'))!.articleDraft, 'b');
    first.complete(draft('a', 'a'));
    expect(await old, isNull);
    expect(store.owns(oldGeneration, 'a'), isFalse);
  });

  test('switch flushes an immutable snapshot to its original owner', () async {
    final saved = <UserDrafts>[];
    final store = AccountDraftCoordinator(
      load: (_) async => null,
      save: (d) async => saved.add(d),
    );
    final a = (await store.select('a'))!;
    a.articleDraft = 'first';
    a.replies['id'] = 'reply';
    store.schedule(a);
    a.articleDraft = 'changed';
    a.replies['id'] = 'changed';
    await store.select('b');
    await store.flush();
    expect(saved.single.pubkey, 'a');
    expect(saved.single.articleDraft, 'first');
    expect(saved.single.replies['id'], 'reply');
  });

  test('writes serialize and a save failure is reported', () async {
    final first = Completer<void>();
    final calls = <String>[];
    final store = AccountDraftCoordinator(
      load: (_) async => null,
      save: (d) async {
        calls.add(d.pubkey);
        if (d.pubkey == 'a') await first.future;
        if (d.pubkey == 'b') throw StateError('synthetic');
      },
    );
    store.schedule((await store.select('a'))!);
    await store.select('b');
    store.schedule(draft('b', 'b'));
    final flushing = store.flush();
    await Future<void>.delayed(Duration.zero);
    expect(calls, ['a']);
    first.complete();
    await expectLater(flushing, throwsStateError);
    expect(calls, ['a', 'b']);
  });

  test('returning to an account waits for its pending save', () async {
    final write = Completer<void>();
    var stored = '';
    final store = AccountDraftCoordinator(
      load: (owner) async => draft(owner, stored),
      save: (value) async {
        await write.future;
        stored = value.articleDraft;
      },
    );
    final a = (await store.select('a'))!;
    a.articleDraft = 'unsent';
    store.schedule(a);
    await store.select('b');
    final returning = store.select('a');
    write.complete();
    expect((await returning)!.articleDraft, 'unsent');
  });

  test('failed save remains in memory when returning to its account', () async {
    final store = AccountDraftCoordinator(
      load: (_) async => null,
      save: (_) async => throw StateError('synthetic'),
    );
    final a = (await store.select('a'))!;
    a.articleDraft = 'unsent';
    store.schedule(a);
    await store.select('b');
    final restored = await store.select('a');
    expect(restored!.articleDraft, 'unsent');
    expect(store.hasFailedSaves, isTrue);
    await expectLater(store.flush(), throwsStateError);
  });

  test('same-account refresh preserves the active generation', () async {
    final store = AccountDraftCoordinator(
      load: (_) async => null,
      save: (_) async {},
    );
    await store.select('a');
    final generation = store.generation;
    expect(await store.select('a'), isNull);
    expect(store.owns(generation, 'a'), isTrue);
    await store.select(null);
    expect(store.owns(generation, 'a'), isFalse);
  });
  test(
    'retry is account-bound and preserves the newest failed snapshot',
    () async {
      var fail = true;
      final saved = <UserDrafts>[];
      final store = AccountDraftCoordinator(
        load: (_) async => null,
        save: (value) async {
          if (fail) throw StateError('synthetic');
          saved.add(value);
        },
      );
      final a = (await store.select('a'))!;
      a.noteDraft = 'first';
      store.schedule(a);
      await expectLater(store.flush(), throwsStateError);
      expect(store.failedFor('a'), isTrue);
      a.noteDraft = 'latest';
      await store.select('b');
      await expectLater(store.retry(a), throwsStateError);
      expect(saved, isEmpty);
      expect((await store.select('a'))!.noteDraft, 'first');
      fail = false;
      await store.retry(a);
      expect(saved.single.pubkey, 'a');
      expect(saved.single.noteDraft, 'latest');
      expect(store.failedFor('a'), isFalse);
    },
  );
}
