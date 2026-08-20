// ignore_for_file: public_member_api_docs, sort_constructors_first
part of 'single_event_cubit.dart';

class SingleEventState extends Equatable {
  final bool refresh;
  final Map<String, Event> events;

  const SingleEventState({required this.refresh, required this.events});

  @override
  List<Object> get props => [refresh, events];

  SingleEventState copyWith({bool? refresh, Map<String, Event>? events}) {
    return SingleEventState(
      refresh: refresh ?? this.refresh,
      events: events ?? this.events,
    );
  }
}
