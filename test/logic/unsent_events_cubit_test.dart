import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/logic/unsent_events_cubit/unsent_events_cubit.dart';

Event _event(String seed) => Event.partial(
  pubkey: List.filled(64, '0').join(),
  content: seed,
  createdAt: 1700000000,
);

void main() {
  late List<String> persistedIds;
  late Map<String, String> persistedPubkeys;
  late Map<String, List<String>> persistedRelays;

  UnsentEventsCubit build(Future<bool> Function(Event, List<String>) sender) =>
      UnsentEventsCubit(
        sender: sender,
        persister: (ids, pubkeys, relays) {
          persistedIds = ids;
          persistedPubkeys = pubkeys;
          persistedRelays = relays;
        },
        relaysForPubkey: (_) async => ['wss://relay.example'],
        initialHasConnection: false,
        replayEnabled: true,
        sendInterval: Duration.zero,
      );

  setUp(() {
    persistedIds = [];
    persistedPubkeys = {};
    persistedRelays = {};
  });

  test('keeps events whose send reports failure', () async {
    final cubit = build((_, _) async => false);
    final event = _event('a');
    cubit.addUnsentEvent(
      event,
      pubkey: 'dest',
      relays: ['wss://relay.example'],
    );
    cubit.hasConnection = true;

    await cubit.processUnsentEvents();

    expect(cubit.state.events.keys, [event.id]);
    expect(cubit.state.pubkeys[event.id], 'dest');
    expect(persistedIds, [event.id]);
    await cubit.close();
  });

  test('keeps events whose send throws', () async {
    final cubit = build((_, _) async => throw StateError('boom'));
    final event = _event('a');
    cubit.addUnsentEvent(event, relays: []);
    cubit.hasConnection = true;

    await cubit.processUnsentEvents();

    expect(cubit.state.events.keys, [event.id]);
    expect(cubit.isProcessing, isFalse);
    await cubit.close();
  });

  test('removes an event only once its send returns true', () async {
    final sent = <String>[];
    final cubit = build((event, relays) async {
      sent.add(event.id);
      expect(relays, ['wss://relay.example']);
      return event.content == 'ok';
    });
    final ok = _event('ok');
    final bad = _event('bad');
    cubit.addUnsentEvent(ok, pubkey: 'dest', relays: ['wss://relay.example']);
    cubit.addUnsentEvent(bad, pubkey: 'dest', relays: ['wss://relay.example']);
    cubit.hasConnection = true;

    await cubit.processUnsentEvents();

    expect(sent.toSet(), {ok.id, bad.id});
    expect(cubit.state.events.keys, [bad.id]);
    expect(cubit.state.pubkeys.keys, [bad.id]);
    expect(persistedIds, [bad.id]);
    expect(persistedPubkeys.keys, [bad.id]);
    await cubit.close();
  });

  test(
    'removeUnsentEvent and clearUnsentEvents drop pubkey and relay entries',
    () async {
      final cubit = build((_, _) async => false);
      final a = _event('a');
      final b = _event('b');
      cubit.addUnsentEvent(a, pubkey: 'pa', relays: ['wss://a.example']);
      cubit.addUnsentEvent(b, pubkey: 'pb', relays: ['wss://b.example']);

      cubit.removeUnsentEvent(a.id);
      expect(cubit.state.pubkeys, {b.id: 'pb'});
      expect(persistedPubkeys, {b.id: 'pb'});
      expect(persistedRelays, {
        b.id: ['wss://b.example'],
      });

      cubit.clearUnsentEvents();
      expect(cubit.state.events, isEmpty);
      expect(cubit.state.pubkeys, isEmpty);
      expect(persistedPubkeys, isEmpty);
      expect(persistedRelays, isEmpty);
      await cubit.close();
    },
  );

  test('close does not throw when init never ran', () async {
    final cubit = build((_, _) async => true);
    await expectLater(cubit.close(), completes);
    expect(cubit.isClosed, isTrue);
  });
}
