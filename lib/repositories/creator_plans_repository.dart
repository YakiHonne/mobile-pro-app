import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:nostr_core_enhanced/nostr/nostr.dart';
import 'package:nostr_core_enhanced/utils/utils.dart';

import '../models/creator_plans.dart';
import '../utils/event_authenticity.dart';
import '../utils/utils.dart';
import 'nostr_functions_repository.dart';

enum OwnPlansStatus { loaded, none, notLoaded }

class OwnPlans extends Equatable {
  const OwnPlans.loaded(CreatorPlans this.plans)
    : status = OwnPlansStatus.loaded;
  const OwnPlans.none() : status = OwnPlansStatus.none, plans = null;
  const OwnPlans.notLoaded() : status = OwnPlansStatus.notLoaded, plans = null;

  final OwnPlansStatus status;
  final CreatorPlans? plans;

  bool get isKnown => status != OwnPlansStatus.notLoaded;

  @override
  List<Object?> get props => [status, plans];
}

class CreatorPlansFetchResult {
  const CreatorPlansFetchResult({
    required this.events,
    required this.asked,
    required this.answered,
  });

  final List<Event> events;
  final int asked;
  final int answered;

  bool get isReliable => answered > 0 && answered * 2 >= asked;
}

class CreatorPlansRepository {
  const CreatorPlansRepository({
    this.sharedRelays = constantRelays,
    Future<CreatorPlansFetchResult> Function(String creator)? fetch,
    Future<bool> Function(Event event)? publish,
  }) : _fetch = fetch,
       _publish = publish;

  static const _timeOut = 4;

  final List<String> sharedRelays;
  final Future<CreatorPlansFetchResult> Function(String creator)? _fetch;
  final Future<bool> Function(Event event)? _publish;

  Future<bool> publish(Event event) =>
      (_publish ?? _publishToRelays).call(event);

  Future<OwnPlans> load(String creator) async {
    if (creator.isEmpty) return const OwnPlans.none();
    try {
      final result = await (_fetch ?? _fetchFromRelays).call(creator);
      if (!result.isReliable) return const OwnPlans.notLoaded();
      final plans = CreatorPlans.newestOf(
        // Whoever changes the plans next must build on it.
        [...result.events, ?pendingOf(creator)],
        creator: creator,
        gateway: yakiProGatewayPubkey,
      );
      return plans == null ? const OwnPlans.none() : OwnPlans.loaded(plans);
    } catch (e) {
      lg.e('CreatorPlansRepository.load: $e');
      return const OwnPlans.notLoaded();
    }
  }

  /// Signed when a community was deleted, but not on the relays yet.
  Event? pendingOf(String creator) {
    try {
      final saved = localDatabaseRepository.getPendingPlans(creator);
      if (saved == null) return null;
      final event = Event.fromJson(jsonDecode(saved) as Map<String, dynamic>);
      return event.pubkey == creator && isAuthentic(event) ? event : null;
    } catch (e) {
      lg.i('CreatorPlansRepository.pendingOf: ${e.runtimeType}');
      return null;
    }
  }

  static Set<String> _clean(Iterable<String> relays) => {
    for (final relay in relays) Relay.clean(relay) ?? relay,
  };

  Future<CreatorPlansFetchResult> _fetchFromRelays(String creator) async {
    final asked = _clean([...sharedRelays, ...currentUserRelayList.urls]);
    final filter = Filter(
      kinds: [EventKind.CREATOR_PLANS],
      authors: [creator],
      d: [yakiProGatewayPubkey],
    );
    final events = [...await nc.db.loadEvents(f: filter)];
    final answered = <String>{};
    await nc.doQuery(
      [filter],
      asked.toList(),
      timeOut: _timeOut,
      source: EventsSource.relays,
      eventCallBack: (event, _) => events.add(event),
      eoseCallBack: (_, _, relay, _) => answered.add(relay),
    );
    return CreatorPlansFetchResult(
      events: events.where(isAuthentic).toList(),
      asked: asked.length,
      answered: answered.length,
    );
  }

  Future<bool> _publishToRelays(Event event) =>
      NostrFunctionsRepository.sendEvent(
        event: event,
        setProgress: false,
        relays: _clean([
          ...sharedRelays,
          ...currentUserRelayList.writes,
        ]).toList(),
        relyOnUnsentEvents: false,
      );
}
