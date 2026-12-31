import 'dart:io';

import 'package:nostr_core_enhanced/db/db_wrapper.dart';
import 'package:nostr_core_enhanced/db/nostr_cache_manager.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/repositories/connectivity_repository.dart';

class FakeConnectivity implements ConnectivityService {
  @override
  bool isConnected = true;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeDb implements NostrDB {
  final events = <String, Event>{};
  @override
  Future<void> saveEvent(Event event) async => events[event.id] = event;
  @override
  Future<List<Event>> loadEvents({
    required Filter f,
    bool includeExpired = true,
    String? currentUser,
    List<String>? relays,
  }) async => [for (final id in f.ids ?? const <String>[]) ?events[id]];
  @override
  Future<void> flushEventsSeenRelays(DbWrapper wrapper) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A relay that takes what it is sent and never answers.
class SilentRelay implements WebSocket {
  final received = <String>[];
  @override
  void add(dynamic data) => received.add(data as String);
  @override
  int? get closeCode => null;
  @override
  Future<dynamic> close([int? code, String? reason]) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
