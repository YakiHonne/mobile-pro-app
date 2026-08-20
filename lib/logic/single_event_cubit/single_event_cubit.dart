// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';
import 'package:yaki_pro/repositories/nostr_functions_repository.dart';

import '../../common/mixins/later_function.dart';
import '../../utils/utils.dart';

part 'single_event_state.dart';

class SingleEventCubit extends Cubit<SingleEventState> with LaterFunction {
  @override
  void emit(state) {
    if (!isClosed) super.emit(state);
  }

  SingleEventCubit()
    : super(const SingleEventState(refresh: false, events: {}));

  final List<String> _needUpdateIds = [];
  final List<String> _needUpdateDTags = [];
  final List<Event> _pendingEvents = [];
  final _accessTimes = <String, int>{};

  Timer? searchOnStoppedTyping;

  void pruneCache({int maxEntries = 100}) {
    if (state.events.length <= maxEntries) {
      return;
    }

    // Sort by last access time (most recent first)
    final sortedIds = state.events.keys.toList()
      ..sort((a, b) {
        final timeA = _accessTimes[a] ?? 0;
        final timeB = _accessTimes[b] ?? 0;
        return timeB.compareTo(timeA); // Most recent first
      });

    // Keep only the most recently accessed entries
    final keysToKeep = sortedIds.take(maxEntries).toSet();

    final prunedCache = {for (final key in keysToKeep) key: state.events[key]!};

    // Clean up access times for removed entries
    _accessTimes.removeWhere((key, _) => !keysToKeep.contains(key));

    lg.i('🧹 Pruned cache from ${state.events.length} to $maxEntries entries');

    emit(state.copyWith(events: prunedCache));
  }

  Future<Event?> getEvenById({
    required String id,
    required bool isIdentifier,
    List<int>? kinds,
  }) async {
    _accessTimes[id] = Helpers.now;

    final ev = await nc.db.loadEventById(id, isIdentifier);

    if (ev != null) {
      return ev;
    }

    final newEv = await NostrFunctionsRepository.getEventById(
      eventId: id,
      isIdentifier: isIdentifier,
      kinds: kinds,
    );

    if (newEv != null) {
      _onEvent(newEv);
    }

    return newEv;
  }

  Event? getProviderEvent(String id, r) {
    if (state.events[id] != null) {
      return state.events[id]!;
    }

    getEvent(id, r);

    return null;
  }

  Future<void> loadEventFromCache(String id, bool r) async {
    final ev = await getCachedEvent(id, r);

    if (ev != null) {
      updateEventsList([ev]);
    }
  }

  Future<Event?> getEvent(String id, bool r) async {
    final ev = state.events[id];

    if (ev != null) {
      return ev;
    }

    final event = await nc.db.loadEventById(id, r);

    if (event != null) {
      updateEventsList([event]);
      return event;
    }

    if (!_needUpdateIds.contains(id) && !r && id.isNotEmpty) {
      _needUpdateIds.add(id);
    }

    if (!_needUpdateDTags.contains(id) && r && id.isNotEmpty) {
      _needUpdateDTags.add(id);
    }

    later(() {
      _laterCallback.call();
    }, null);

    return null;
  }

  Future<void> searchEvents(Map<String, bool> events) async {
    for (final ev in events.entries) {
      final id = ev.key;
      final r = ev.value;

      final event = await nc.db.loadEventById(id, r);

      if (event != null) {
        continue;
      }

      if (!_needUpdateIds.contains(id) && !r) {
        _needUpdateIds.add(id);
      }

      if (!_needUpdateDTags.contains(id) && r) {
        _needUpdateDTags.add(id);
      }
    }

    later(() {
      _laterCallback.call();
    }, null);
  }

  Future<Event?> getCachedEvent(String id, bool r) async {
    return nc.db.loadEventById(id, r);
  }

  void _laterCallback() {
    if (_needUpdateIds.isNotEmpty || _needUpdateDTags.isNotEmpty) {
      _laterSearch();
    }

    if (_pendingEvents.isNotEmpty) {
      _handlePendingEvents();
    }
  }

  Future<void> _handlePendingEvents() async {
    await nc.db.saveEvents(_pendingEvents);
    updateEventsList(_pendingEvents);

    _pendingEvents.clear();
  }

  void updateEventsList(List<Event> events) {
    final newEvents = Map<String, Event>.from(state.events);

    for (final e in events) {
      if (isReplaceable(e.kind)) {
        newEvents[e.dTag ?? e.id] = e;
      } else {
        newEvents[e.id] = e;
      }

      _accessTimes[e.id] = Helpers.now;
    }

    if (!isClosed) {
      emit(state.copyWith(refresh: !state.refresh, events: newEvents));
    }

    if (newEvents.length >= 150) {
      pruneCache();
    }
  }

  Future<void> _laterSearch() async {
    if (_needUpdateIds.isEmpty && _needUpdateDTags.isEmpty) {
      return;
    }

    NostrFunctionsRepository.getEvents(
      ids: _needUpdateIds,
      dTags: _needUpdateDTags,
    ).listen(_onEvent, onDone: () {});

    _needUpdateIds.clear();
    _needUpdateDTags.clear();
  }

  void _onEvent(Event event) {
    _pendingEvents.add(event);

    later(_laterCallback, null);
  }

  @override
  Future<void> close() {
    disposeLater();
    return super.close();
  }
}
