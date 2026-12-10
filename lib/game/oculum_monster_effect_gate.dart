/// Keep one instance per joined room, including transient reconnects.
class MonsterEffectGate {
  MonsterEffectGate(this.room);
  final String room;
  int _snapshotSequence = 0;
  final _moves = <int>{};
  final _impacts = <(String, String, String)>{};

  void snapshotApplied(int through) {
    if (through <= _snapshotSequence) return;
    _snapshotSequence = through;
    _moves.removeWhere((sequence) => sequence <= through);
  }

  /// Call after the authorized position has been applied and clamped.
  bool movement({
    required String appliedRoom,
    required int verifiedSequence,
    required bool historical,
    required bool visible,
    required bool applied,
    required (double, double) before,
    required (double, double) after,
  }) {
    if (!applied ||
        appliedRoom != room ||
        verifiedSequence <= _snapshotSequence ||
        !_moves.add(verifiedSequence)) {
      return false;
    }
    return !historical && visible && before != after;
  }

  /// Only the applied resolution supplies landed, including redirects and misses.
  bool impact({
    required String appliedRoom,
    required String encounter,
    required String request,
    required String target,
    required bool pendingToResolved,
    required bool landed,
    required bool historical,
    required bool visible,
  }) {
    if (appliedRoom != room ||
        encounter.isEmpty ||
        request.isEmpty ||
        target.isEmpty ||
        !pendingToResolved ||
        !_impacts.add((encounter, request, target))) {
      return false;
    }
    return landed && !historical && visible;
  }
}
