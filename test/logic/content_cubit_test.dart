import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:yaki_pro/logic/content_cubit/content_cubit.dart';

void main() {
  late Map<int, Completer<List<Event>>> pending;
  late Object? failure;

  ContentCubit build() => ContentCubit(
    pubkey: () => 'a' * 64,
    fetchScheduledNotes: () async => [],
    fetchEvents: ({required pubkey, required kind, required limit, until}) {
      if (failure != null) return Future.error(failure!);
      return (pending[kind] = Completer<List<Event>>()).future;
    },
  );

  setUp(() {
    pending = {};
    failure = null;
  });

  test('a fetch that throws ends in the error state', () async {
    failure = StateError('relay down');
    final cubit = build();

    await cubit.initialize();

    expect(cubit.state.status, ContentStatus.error);
  });

  test('a late response for the previous tab does not touch the new one', () async {
    final cubit = build();

    final initial = cubit.initialize();
    await Future<void>.delayed(Duration.zero);
    final switched = cubit.switchTab(ContentTab.articles);
    await Future<void>.delayed(Duration.zero);

    pending[EventKind.TEXT_NOTE]!.complete([]);
    await initial;

    expect(cubit.state.tab, ContentTab.articles);
    expect(cubit.state.status, ContentStatus.loading);
    expect(cubit.state.hasMore, isTrue);

    pending[EventKind.LONG_FORM]!.complete([]);
    await switched;
    expect(cubit.state.status, ContentStatus.loaded);
  });

  test('a late response after refresh() cannot append to the cleared list', () async {
    final cubit = build();

    final first = cubit.initialize();
    await Future<void>.delayed(Duration.zero);
    final firstRequest = pending[EventKind.TEXT_NOTE]!;
    final refreshed = cubit.refresh();
    await Future<void>.delayed(Duration.zero);

    firstRequest.complete([]);
    await first;
    expect(cubit.state.status, ContentStatus.loading);

    pending[EventKind.TEXT_NOTE]!.complete([]);
    await refreshed;
    expect(cubit.state.status, ContentStatus.loaded);
  });

  test('a failure from a superseded request does not flip the error state', () async {
    final cubit = build();

    final first = cubit.initialize();
    await Future<void>.delayed(Duration.zero);
    final switched = cubit.switchTab(ContentTab.articles);
    await Future<void>.delayed(Duration.zero);

    pending[EventKind.TEXT_NOTE]!.completeError(StateError('late'));
    await first;
    expect(cubit.state.status, ContentStatus.loading);

    pending[EventKind.LONG_FORM]!.complete([]);
    await switched;
  });
}
