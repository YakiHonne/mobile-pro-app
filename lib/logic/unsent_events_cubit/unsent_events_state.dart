// ignore_for_file: public_member_api_docs, sort_constructors_first
part of 'unsent_events_cubit.dart';

class UnsentEventsState extends Equatable {
  final Map<String, Event> events;
  final Map<String, String> pubkeys;

  /// Where the first attempt was allowed to go, by event id.
  final Map<String, List<String>> relays;

  const UnsentEventsState({
    this.events = const {},
    this.pubkeys = const {},
    this.relays = const {},
  });

  @override
  List<Object> get props => [events, pubkeys, relays];

  UnsentEventsState copyWith({
    Map<String, Event>? events,
    Map<String, String>? pubkeys,
    Map<String, List<String>>? relays,
  }) {
    return UnsentEventsState(
      events: events ?? this.events,
      pubkeys: pubkeys ?? this.pubkeys,
      relays: relays ?? this.relays,
    );
  }
}
