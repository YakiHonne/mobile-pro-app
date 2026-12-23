import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/services/schedule_dvm_service.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/content_cubit/content_cubit.dart';
import 'desktop_article_editor_integration_test.dart' show FixtureSigner;

void main() {
  test('stale note response cannot overwrite scheduled filter', () async {
    currentSigner = FixtureSigner();
    addTearDown(() => currentSigner = null);
    final notes = Completer<List<Event>>();
    final scheduled = Completer<List<DvmPendingItem>>();
    final cubit = ContentCubit(
      fetchEvents: ({required pubkey, required kind, required limit, until}) =>
          notes.future,
      fetchScheduledNotes: () => scheduled.future,
    );
    addTearDown(cubit.close);
    final first = cubit.initialize();
    final second = cubit.switchNoteFilter(ContentNoteFilter.scheduled);
    scheduled.complete([
      DvmPendingItem(
        jobType: 'note',
        jobId: 'synthetic',
        status: 'pending',
        scheduledAt: 1735689600,
        noteId: 'note',
        notePreview: DvmNotePreview(content: 'Synthetic', tags: const []),
        relays: const [],
      ),
    ]);
    await second;
    notes.completeError(StateError('synthetic old request failure'));
    await first;
    expect(cubit.state.status, ContentStatus.loaded);
    expect(cubit.state.noteFilter, ContentNoteFilter.scheduled);
    expect(cubit.state.scheduledNotes.single.jobId, 'synthetic');
  });
  test('old account response cannot update new account view', () async {
    currentSigner = FixtureSigner();
    addTearDown(() => currentSigner = null);
    final old = Completer<List<Event>>();
    final fresh = Completer<List<Event>>();
    final cubit = ContentCubit(
      fetchEvents: ({required pubkey, required kind, required limit, until}) =>
          pubkey == 'synthetic-account' ? old.future : fresh.future,
    );
    addTearDown(cubit.close);
    final first = cubit.initialize();
    currentSigner = FixtureSigner('other-account');
    final second = cubit.refresh();
    fresh.complete([]);
    await second;
    old.completeError(StateError('synthetic old account failure'));
    await first;
    expect(cubit.state.status, ContentStatus.loaded);
    expect(cubit.state.notes, isEmpty);
  });
  test(
    'account switch and sign out clear visible scheduled items immediately',
    () async {
      currentSigner = FixtureSigner();
      addTearDown(() => currentSigner = null);
      final pending = Completer<List<DvmPendingItem>>();
      var requests = 0;
      final cubit = ContentCubit(
        fetchEvents: ({required pubkey, required kind, required limit, until}) async =>
            [],
        fetchScheduledNotes: () {
          requests++;
          if (requests > 1) return pending.future;
          return Future.value([
            DvmPendingItem(
              jobType: 'note',
              jobId: 'old',
              status: 'pending',
              scheduledAt: 1735689600,
              noteId: 'n',
              notePreview: DvmNotePreview(
                content: 'Private synthetic',
                tags: const [],
              ),
              relays: const [],
            ),
          ]);
        },
      );
      addTearDown(cubit.close);
      await cubit.initialize();
      await cubit.switchNoteFilter(ContentNoteFilter.scheduled);
      expect(cubit.state.scheduledNotes, hasLength(1));
      currentSigner = FixtureSigner('other-account');
      final refresh = cubit.refresh();
      expect(cubit.state.scheduledNotes, isEmpty);
      currentSigner = null;
      await cubit.refresh();
      expect(cubit.state.status, ContentStatus.idle);
      pending.complete([]);
      await refresh;
      expect(cubit.state.status, ContentStatus.idle);
      expect(cubit.state.scheduledNotes, isEmpty);
    },
  );
  test(
    'refresh failure preserves loaded notes and retry replaces them',
    () async {
      currentSigner = FixtureSigner();
      addTearDown(() => currentSigner = null);
      var attempts = 0;
      final event = Event(
        id: 'a' * 64,
        pubkey: 'b' * 64,
        createdAt: 1735689600,
        kind: 1,
        content: 'Synthetic',
        tags: const [],
        sig: '',
      );
      final cubit = ContentCubit(
        fetchEvents: ({required pubkey, required kind, required limit, until}) async {
          attempts++;
          if (attempts == 2) throw StateError('synthetic offline');
          return [event];
        },
      );
      addTearDown(cubit.close);
      await cubit.initialize();
      expect(cubit.state.notes, hasLength(1));
      await cubit.refresh();
      expect(cubit.state.status, ContentStatus.error);
      expect(cubit.state.notes, hasLength(1));
      await cubit.refresh();
      expect(cubit.state.status, ContentStatus.loaded);
      expect(cubit.state.notes, hasLength(1));
    },
  );
}
