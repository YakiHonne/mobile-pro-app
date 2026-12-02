import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:yaki_pro/common/functions/diverse_functions.dart';

import '../../repositories/nostr_functions_repository.dart';
import '../../utils/utils.dart';
import '../../utils/desktop_platform.dart';

part 'unsent_events_state.dart';

typedef UnsentEventSender =
    Future<bool> Function(Event event, List<String> relays);
typedef UnsentEventsPersister =
    void Function(List<String> ids, Map<String, String> pubkeys);

class UnsentEventsCubit extends Cubit<UnsentEventsState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  UnsentEventsCubit({
    UnsentEventSender? sender,
    UnsentEventsPersister? persister,
    Future<List<String>> Function(String pubkey)? relaysForPubkey,
    bool? initialHasConnection,
    bool? replayEnabled,
    Duration sendInterval = const Duration(milliseconds: 500),
  }) : _replayEnabled = replayEnabled ?? !isDesktopPlatform,
       _sender = sender ?? _sendViaRepository,
       _persister = persister ?? _persistToLocalDatabase,
       _relaysForPubkey =
           relaysForPubkey ?? ((p) => broadcastRelays(p, showMessage: false)),
       _sendInterval = sendInterval,
       hasConnection = initialHasConnection ?? connectivityService.isConnected,
       super(const UnsentEventsState());

  final UnsentEventSender _sender;
  final UnsentEventsPersister _persister;
  final Future<List<String>> Function(String pubkey) _relaysForPubkey;
  final Duration _sendInterval;
  final bool _replayEnabled;

  StreamSubscription<bool>? connectivityStream;
  bool isProcessing = false;
  bool hasConnection;
  Timer? _processingTimer;

  static Future<bool> _sendViaRepository(Event event, List<String> relays) =>
      NostrFunctionsRepository.sendEvent(
        event: event,
        setProgress: false,
        relays: relays,
        relyOnUnsentEvents: false,
      );

  static void _persistToLocalDatabase(
    List<String> ids,
    Map<String, String> pubkeys,
  ) {
    localDatabaseRepository.setUnsentEvents(ids);
    localDatabaseRepository.setUnsentEventsPubkeys(pubkeys);
  }

  Future<void> init() async {
    await loadUnsentEvents();
    subscribeToConnectivityStream();
    processUnsentEvents();
  }

  void subscribeToConnectivityStream() {
    connectivityStream = connectivityService.onConnectivityChanged.listen((
      bool hasConnection,
    ) {
      this.hasConnection = hasConnection;

      if (hasConnection) {
        // Process existing unsent events when connection is restored
        processUnsentEvents(checkRelays: true);
      }
    });
  }

  Future<void> loadUnsentEvents() async {
    final ids = (await localDatabaseRepository.getUnsentEvents()).toSet();
    final pubkeys = await localDatabaseRepository.getUnsentEventsPubkeys();

    final events = await nc.db.loadEvents(f: Filter(ids: ids.toList()));

    _emitNewState(events: {for (final e in events) e.id: e}, pubkeys: pubkeys);
  }

  Future<void> processUnsentEvents({bool checkRelays = false}) async {
    // The legacy queue has no durable per-account outcome or acknowledgement
    // contract. A reconnect must not silently replay ambiguous desktop sends.
    if (!_replayEnabled) return;
    if (checkRelays) {
      await nc.forceReconnect();
    }

    if (isProcessing || !hasConnection || state.events.isEmpty) {
      return;
    }

    isProcessing = true;

    try {
      final eventsSnapshot = List.of(state.events.values);

      if (eventsSnapshot.isNotEmpty) {
        for (final event in eventsSnapshot) {
          if (!hasConnection) {
            break;
          }

          final id = event.id;
          List<String> relays = [];

          final p = state.pubkeys[event.id];

          if (p != null) {
            final rs = await _relaysForPubkey(p);

            relays = rs.isNotEmpty
                ? rs
                : event.seenOn.isNotEmpty
                ? event.seenOn
                : [];
          }

          try {
            final sent = await _sender(event, relays);
            if (sent) {
              removeUnsentEvent(id);
            }
          } catch (e) {
            if (kDebugMode) {
              print('Failed to send event ${event.id}: $e');
            }
          }

          await Future.delayed(_sendInterval);
        }
      }
    } catch (e) {
      if (kDebugMode) {
        print('Error processing unsent events: $e');
      }
    } finally {
      isProcessing = false; // Important: reset the flag
    }
  }

  void addUnsentEvent(Event event, {String? pubkey}) {
    final events = Map<String, Event>.from(state.events);
    events[event.id] = event;
    final pubkeys = Map<String, String>.from(state.pubkeys);
    if (pubkey != null) {
      pubkeys[event.id] = pubkey;
    }

    _emitNewState(events: events, pubkeys: pubkeys);
    updateUnsentEvents();

    // Trigger processing immediately if we have connection
    if (hasConnection && !isProcessing) {
      // Use a small delay to batch multiple rapid additions
      _processingTimer?.cancel();
      _processingTimer = Timer(const Duration(milliseconds: 100), () {
        processUnsentEvents();
      });
    }
  }

  void removeUnsentEvent(String eventId) {
    final events = Map<String, Event>.from(state.events);
    events.remove(eventId);
    final pubkeys = Map<String, String>.from(state.pubkeys)..remove(eventId);

    _emitNewState(events: events, pubkeys: pubkeys);
    updateUnsentEvents();
  }

  void clearUnsentEvents() {
    _emitNewState(events: {}, pubkeys: {});
    updateUnsentEvents();
  }

  // Manual retry method for UI triggers
  Future<void> retryProcessing() async {
    if (hasConnection) {
      await processUnsentEvents();
    }
  }

  // Get count of unsent events for UI display
  int get unsentEventsCount => state.events.length;

  // Check if there are any unsent events
  bool get hasUnsentEvents => state.events.isNotEmpty;

  void _emitNewState({
    Map<String, Event>? events,
    Map<String, String>? pubkeys,
  }) {
    if (!isClosed) {
      emit(state.copyWith(events: events, pubkeys: pubkeys));
    }
  }

  void updateUnsentEvents() {
    _persister(state.events.keys.toList(), state.pubkeys);
  }

  @override
  Future<void> close() async {
    await connectivityStream?.cancel();
    _processingTimer?.cancel();
    return super.close();
  }
}
