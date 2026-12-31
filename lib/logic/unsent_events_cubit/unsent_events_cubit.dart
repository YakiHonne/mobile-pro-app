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
    void Function(
      List<String> ids,
      Map<String, String> pubkeys,
      Map<String, List<String>> relays,
    );

class UnsentEventsCubit extends Cubit<UnsentEventsState> {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  UnsentEventsCubit({
    UnsentEventSender? sender,
    UnsentEventsPersister? persister,
    Future<List<String>> Function(String pubkey)? relaysForPubkey,
    List<String> Function(String author)? paidRelays,
    bool? initialHasConnection,
    bool? replayEnabled,
    Duration sendInterval = const Duration(milliseconds: 500),
  }) : _replayEnabled = replayEnabled ?? !isDesktopPlatform,
       _sender = sender ?? _sendViaRepository,
       _persister = persister ?? _persistToLocalDatabase,
       _relaysForPubkey =
           relaysForPubkey ?? ((p) => broadcastRelays(p, showMessage: false)),
       _paidRelays = paidRelays ?? _ownPaidRelays,
       _sendInterval = sendInterval,
       hasConnection = initialHasConnection ?? connectivityService.isConnected,
       super(const UnsentEventsState());

  final UnsentEventSender _sender;
  final UnsentEventsPersister _persister;
  final Future<List<String>> Function(String pubkey) _relaysForPubkey;
  final List<String> Function(String author) _paidRelays;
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
    Map<String, List<String>> relays,
  ) {
    localDatabaseRepository.setUnsentEventsRelays(relays);
    localDatabaseRepository.setUnsentEvents(ids);
    localDatabaseRepository.setUnsentEventsPubkeys(pubkeys);
  }

  static List<String> _ownPaidRelays(String author) {
    if (currentUserRelayList.pubkey != author) return [];
    final infos = relayInfoCubit.state.relayInfos;
    return currentUserRelayList.urls
        .where((url) => infos[url]?.nips.contains('63') == true)
        .toList();
  }

  static bool _isPaid(Event event) =>
      event.tags.any((tag) => tag.isNotEmpty && tag.first == kNip63Tag);

  /// Null when the event must wait: an empty list means every connected relay,
  /// which a paid text must never reach.
  Future<List<String>?> _retryRelays(Event event) async {
    final allowed = state.relays[event.id];
    if (_isPaid(event)) {
      // Events queued by older versions have no saved relays.
      final relays = allowed ?? _paidRelays(event.pubkey);
      return relays.isEmpty ? null : relays;
    }
    if (allowed != null) return allowed;

    final p = state.pubkeys[event.id];
    if (p == null) return [];
    final relays = await _relaysForPubkey(p);
    return relays.isNotEmpty ? relays : event.seenOn;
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
    final relays = await localDatabaseRepository.getUnsentEventsRelays();

    final events = await nc.db.loadEvents(f: Filter(ids: ids.toList()));

    _emitNewState(
      events: {for (final e in events) e.id: e},
      pubkeys: pubkeys,
      relays: relays,
    );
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
          // Sent or cleared by a logout since the loop started.
          if (!state.events.containsKey(id)) continue;

          final relays = await _retryRelays(event);
          if (relays == null) continue;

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

  void addUnsentEvent(
    Event event, {
    String? pubkey,
    required List<String> relays,
  }) {
    final events = Map<String, Event>.from(state.events);
    events[event.id] = event;
    final pubkeys = Map<String, String>.from(state.pubkeys);
    if (pubkey != null) {
      pubkeys[event.id] = pubkey;
    }

    _emitNewState(
      events: events,
      pubkeys: pubkeys,
      relays: {...state.relays, event.id: List.of(relays)},
    );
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
    final relays = {...state.relays}..remove(eventId);

    _emitNewState(events: events, pubkeys: pubkeys, relays: relays);
    updateUnsentEvents();
  }

  void clearUnsentEvents() {
    _emitNewState(events: {}, pubkeys: {}, relays: {});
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
    Map<String, List<String>>? relays,
  }) {
    if (!isClosed) {
      emit(state.copyWith(events: events, pubkeys: pubkeys, relays: relays));
    }
  }

  void updateUnsentEvents() {
    _persister(state.events.keys.toList(), state.pubkeys, state.relays);
  }

  @override
  Future<void> close() async {
    await connectivityStream?.cancel();
    _processingTimer?.cancel();
    return super.close();
  }
}
