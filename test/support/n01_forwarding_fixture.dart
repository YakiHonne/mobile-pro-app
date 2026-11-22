// An in-memory transport model only. It makes no claims about OS locks or IPC.
enum ForwardResult { acknowledged, unavailable, uncertain }

class FixtureOwner {
  FixtureOwner(this.deliver);
  final void Function(String id) deliver;
  final Set<String> _received = {};
  bool alive = true;

  bool accept(String id) {
    if (!alive) return false;
    if (_received.add(id)) deliver(id);
    return true;
  }
}

class FixtureForwarder {
  FixtureForwarder(this.owner);
  final FixtureOwner? owner;

  ForwardResult send(String id, {bool loseAcknowledgement = false}) {
    if (owner == null || !owner!.accept(id)) return ForwardResult.unavailable;
    return loseAcknowledgement
        ? ForwardResult.uncertain
        : ForwardResult.acknowledged;
  }
}
