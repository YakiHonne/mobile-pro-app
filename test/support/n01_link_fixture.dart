import 'dart:async';
import 'dart:collection';

// A deliberately non-production protocol for exercising lifecycle choices.
// This is not wired to startup, platform delivery, accounts, or navigation.
enum Intake { accepted, invalid, duplicate, full, disposed }

enum Delivery { delivered, failed, stale }

typedef FixtureRoute =
    Future<void> Function(String id, bool Function() current);

class N01LinkFixture {
  N01LinkFixture(this.route, {this.capacity = 4}) : assert(capacity > 0);

  final FixtureRoute route;
  final int capacity;
  final _pending = Queue<String>();
  final _outcomes = <Delivery>[];
  int _generation = 0;
  bool _ready = false;
  bool _disposed = false;
  String? _active;

  List<Delivery> get outcomes => List.unmodifiable(_outcomes);
  int get pending => _pending.length;

  Intake receive(String raw) {
    if (_disposed) return Intake.disposed;
    // Exact ASCII syntax, no URI normalization, query, fragment, or authority.
    final match = RegExp(r'^yaki-fixture:note/([0-9a-f]{64})$').firstMatch(raw);
    if (match == null) return Intake.invalid;
    final id = match[1]!;
    if (_active == id || _pending.contains(id)) return Intake.duplicate;
    if (_pending.length >= capacity) return Intake.full;
    _pending.add(id);
    _drain();
    return Intake.accepted;
  }

  // Each transition, including same-account relogin, invalidates pending work.
  void transition({required bool ready}) {
    if (_disposed) return;
    _generation++;
    _pending.clear();
    _ready = ready;
    _drain();
  }

  // Startup readiness without an identity transition preserves early arrivals.
  void setReady() {
    if (_disposed) return;
    _ready = true;
    _drain();
  }

  void dispose() {
    _disposed = true;
    _generation++;
    _pending.clear();
  }

  void _drain() {
    if (_disposed || !_ready || _active != null || _pending.isEmpty) return;
    final id = _pending.removeFirst();
    _active = id;
    final generation = _generation;
    bool current() => !_disposed && _ready && generation == _generation;
    Future<void>.sync(() => route(id, current))
        .then(
          (_) {
            if (!_disposed) {
              _outcomes.add(current() ? Delivery.delivered : Delivery.stale);
            }
          },
          onError: (Object error, StackTrace stackTrace) {
            if (!_disposed) {
              _outcomes.add(current() ? Delivery.failed : Delivery.stale);
            }
          },
        )
        .whenComplete(() {
          _active = null;
          _drain();
        });
  }
}
