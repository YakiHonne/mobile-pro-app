// ignore: depend_on_referenced_packages
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/core/nostr_core_repository.dart';
import 'package:nostr_core_enhanced/models/models.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/relay_info_cubit/relay_info_cubit.dart';
import 'package:yaki_pro/logic/unsent_events_cubit/unsent_events_cubit.dart';
import 'package:yaki_pro/repositories/localdatabase_repository.dart';
import 'package:yaki_pro/repositories/nostr_functions_repository.dart';

import 'yp44_fakes.dart';

const _premium = 'wss://premium.example';
const _public = 'wss://public.example';
const _inbox = 'wss://inbox.example';

class _RelayInfos extends RelayInfoCubit {
  _RelayInfos(Map<String, List<String>> nips) {
    updateRelayInfos({
      for (final entry in nips.entries)
        entry.key: RelayInfo(
          name: entry.key,
          description: '',
          pubkey: '',
          contact: '',
          nips: entry.value,
          software: '',
          icon: '',
          version: '',
          url: entry.key,
          location: '',
          latency: '',
          isPaid: false,
          isAuth: false,
          lastUpdated: 0,
        ),
    });
  }
}

Event _event({bool paid = true, String content = 'made-up text'}) =>
    Event.partial(
      pubkey: 'a' * 64,
      content: content,
      createdAt: 1700000000,
      tags: [
        if (paid) ...[
          ['-'],
          ['nip63'],
        ],
      ],
    );

void main() {
  late Map<String, SilentRelay> relays;
  late FakeDb db;

  UnsentEventsCubit queue() => UnsentEventsCubit(
    replayEnabled: true,
    initialHasConnection: true,
    relaysForPubkey: (_) async => [_inbox],
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    localDatabaseRepository = LocalDatabaseRepository();
    connectivityService = FakeConnectivity();
    currentUserRelayList = UserRelayList(
      pubkey: 'a' * 64,
      relays: {
        _premium: ReadWriteMarker.readWrite,
        _public: ReadWriteMarker.readWrite,
      },
      createdAt: 0,
      refreshedTimestamp: 0,
    );
    db = FakeDb();
    relays = {
      for (final url in [_premium, _public, _inbox]) url: SilentRelay(),
    };
  });

  void run(void Function(FakeAsync async) body) => fakeAsync((async) {
    nc = NostrCore(db: db, loadRemoteCache: false);
    nc.webSockets = {...relays};
    nc.connectStatus = {for (final url in relays.keys) url: 1};
    unsentEventsCubit = queue();
    body(async);
    unsentEventsCubit.close();
    nc.dispose();
    async.elapse(const Duration(seconds: 30));
  });

  for (final progress in [true, false]) {
    for (final destination in [null, 'b' * 64]) {
      test('a paid text is retried on its first relays only '
          '(progress $progress, reply ${destination != null})', () {
        run((async) {
          bool? told;
          NostrFunctionsRepository.sendEvent(
            event: _event(),
            relays: [_premium],
            setProgress: progress,
            destinationPubkey: destination,
          ).then((value) => told = value);
          async.elapse(const Duration(seconds: 15));

          expect(told, !progress);
          expect(relays[_premium]!.received, hasLength(2));
          expect(relays[_public]!.received, isEmpty);
          expect(relays[_inbox]!.received, isEmpty);
        });
      });
    }
  }

  for (final progress in [true, false]) {
    test('a paid text sent while offline is saved with its first relays '
        '(progress $progress)', () {
      run((async) {
        (connectivityService as FakeConnectivity).isConnected = false;
        final event = _event();
        NostrFunctionsRepository.sendEvent(
          event: event,
          relays: [_premium],
          setProgress: progress,
          destinationPubkey: 'b' * 64,
        );
        async.elapse(const Duration(seconds: 15));

        expect(unsentEventsCubit.state.relays, {
          event.id: [_premium],
        });
        expect(relays[_public]!.received, isEmpty);
        expect(relays[_inbox]!.received, isEmpty);
      });
    });
  }

  UnsentEventsCubit recording(
    Map<String, List<String>> sent, {
    Map<String, List<String>> infos = const {},
  }) => UnsentEventsCubit(
    replayEnabled: true,
    initialHasConnection: true,
    sendInterval: Duration.zero,
    sender: (event, urls) async {
      sent[event.id] = urls;
      return false;
    },
    relaysForPubkey: (_) async => [_inbox],
    paidRelays: (author) => infos[author] ?? [],
  );

  test('after a restart, a saved text keeps its first relays', () async {
    final event = _event();
    final all = _event(paid: false, content: 'sent to every relay');
    for (final e in [event, all]) {
      await db.saveEvent(e);
    }
    nc = NostrCore(db: db, loadRemoteCache: false);
    addTearDown(nc.dispose);
    final before = UnsentEventsCubit(initialHasConnection: false)
      ..addUnsentEvent(event, pubkey: 'b' * 64, relays: [_premium])
      ..addUnsentEvent(all, relays: []);
    await before.close();

    final sent = <String, List<String>>{};
    final after = recording(sent);
    await after.loadUnsentEvents();
    await after.processUnsentEvents();

    expect(sent, {
      event.id: [_premium],
      all.id: <String>[],
    });
    await after.close();
  });

  test('events saved by an older version: paid ones go to paid relays '
      'or wait, the others go as before', () async {
    final paid = _event();
    final plain = _event(paid: false);
    for (final e in [paid, plain]) {
      await db.saveEvent(e);
    }
    nc = NostrCore(db: db, loadRemoteCache: false);
    addTearDown(nc.dispose);
    await localDatabaseRepository.setUnsentEvents([paid.id, plain.id]);
    await localDatabaseRepository.setUnsentEventsPubkeys({
      paid.id: 'b' * 64,
      plain.id: 'b' * 64,
    });

    var sent = <String, List<String>>{};
    final unknown = recording(sent);
    await unknown.loadUnsentEvents();
    await unknown.processUnsentEvents();
    expect(sent, {
      plain.id: [_inbox],
    });
    expect(unknown.state.events, contains(paid.id));
    await unknown.close();

    sent = {};
    final known = recording(
      sent,
      infos: {
        'a' * 64: [_premium],
      },
    );
    await known.loadUnsentEvents();
    await known.processUnsentEvents();
    expect(sent[paid.id], [_premium]);
    await known.close();
  });

  test('a paid text with an empty relay list waits', () async {
    final sent = <String, List<String>>{};
    final cubit = recording(sent)..addUnsentEvent(_event(), relays: []);
    await cubit.processUnsentEvents();
    expect(sent, isEmpty);
    expect(cubit.state.events, hasLength(1));
    await cubit.close();
  });

  test('a logout during a retry stops the rest of the queue', () async {
    final sent = <String>[];
    late final UnsentEventsCubit cubit;
    cubit =
        UnsentEventsCubit(
            replayEnabled: true,
            initialHasConnection: true,
            sendInterval: Duration.zero,
            sender: (event, _) async {
              sent.add(event.id);
              cubit.clearUnsentEvents();
              return false;
            },
          )
          ..addUnsentEvent(_event(content: 'one'), relays: [_premium])
          ..addUnsentEvent(_event(content: 'two'), relays: [_premium]);
    await cubit.processUnsentEvents();
    expect(sent, hasLength(1));
    await cubit.close();
  });

  test('without a saved list, only relays known to support paid content '
      'are used, and only for the current account', () async {
    relayInfoCubit = _RelayInfos({
      _premium: ['1', '63'],
      _public: ['1'],
    });
    addTearDown(relayInfoCubit.close);
    final sent = <String, List<String>>{};
    final cubit = UnsentEventsCubit(
      replayEnabled: true,
      initialHasConnection: true,
      sendInterval: Duration.zero,
      sender: (event, urls) async {
        sent[event.id] = urls;
        return false;
      },
    );
    final event = _event();
    cubit.emit(UnsentEventsState(events: {event.id: event}));

    await cubit.processUnsentEvents();
    expect(sent, {
      event.id: [_premium],
    });

    sent.clear();
    currentUserRelayList.pubkey = 'c' * 64;
    await cubit.processUnsentEvents();
    expect(sent, isEmpty);
    await cubit.close();
  });
}
