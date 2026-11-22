import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/globals.dart';
import 'package:yaki_pro/logic/unsent_events_cubit/unsent_events_cubit.dart';
import 'package:yaki_pro/repositories/connectivity_repository.dart';

class FakeConnectivity implements ConnectivityService {
  final changes = StreamController<bool>.broadcast(sync: true);
  @override
  bool get isConnected => true;
  @override
  Stream<bool> get onConnectivityChanged => changes.stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('desktop queue processing does not reconnect or send', () async {
    final connectivity = FakeConnectivity();
    connectivityService = connectivity;
    final cubit = UnsentEventsCubit();
    final event = Event(
      id: 'a' * 64,
      pubkey: 'b' * 64,
      createdAt: 1,
      kind: 1,
      content: 'Synthetic',
      tags: const [],
      sig: '',
    );
    cubit.emit(UnsentEventsState(events: {event.id: event}));
    cubit.subscribeToConnectivityStream();
    connectivity.changes.add(false);
    connectivity.changes.add(true);
    // Neither the relay client nor storage is initialized: touching either fails.
    await cubit.processUnsentEvents(checkRelays: true);
    await cubit.retryProcessing();
    expect(cubit.state.events[event.id], same(event));
    await cubit.close();
    await connectivity.changes.close();
  });
}
