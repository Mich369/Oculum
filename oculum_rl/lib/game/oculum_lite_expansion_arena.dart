part of 'oculum_lite_run.dart';

/// A new arena embedded in the current room. Its ID is stable across a run.
/// The encounter supplies a grounded entry point and an exterior return point.
class LiteExpansionArena {
  const LiteExpansionArena({
    required this.id,
    required this.topLeft,
    required this.bottomRight,
    required this.entry,
    required this.exit,
  });

  final String id;
  final Point<double> topLeft, bottomRight, entry, exit;

  bool contains(Point<double> at) =>
      at.x >= topLeft.x &&
      at.y >= topLeft.y &&
      at.x <= bottomRight.x &&
      at.y <= bottomRight.y;

  bool get _valid =>
      id.trim().isNotEmpty &&
      [topLeft, bottomRight, entry, exit].every(_finiteExpansionPoint) &&
      topLeft.x < bottomRight.x &&
      topLeft.y < bottomRight.y &&
      contains(entry) &&
      !contains(exit);

  bool _sameSpace(LiteExpansionArena other) =>
      topLeft == other.topLeft &&
      bottomRight == other.bottomRight &&
      entry == other.entry &&
      exit == other.exit;

  List<Object> get _frame => [
    id,
    _savePoint(topLeft),
    _savePoint(bottomRight),
    _savePoint(entry),
    _savePoint(exit),
  ];

  static LiteExpansionArena? _read(Object? raw) {
    if (raw is! List || raw.length != 5 || raw[0] is! String) return null;
    final points = raw.skip(1).map(_readExpansionPoint).toList();
    if (points.any((point) => point == null)) return null;
    final arena = LiteExpansionArena(
      id: raw[0] as String,
      topLeft: points[0]!,
      bottomRight: points[1]!,
      entry: points[2]!,
      exit: points[3]!,
    );
    return arena._valid ? arena : null;
  }
}

bool _finiteExpansionPoint(Point<double> at) => at.x.isFinite && at.y.isFinite;

Point<double>? _readExpansionPoint(Object? value) => switch (value) {
  [final num x, final num y] when x.isFinite && y.isFinite => Point(
    x.toDouble(),
    y.toDouble(),
  ),
  _ => null,
};

class _LiteExpansionArenaState {
  _LiteExpansionArenaState(this.arena, this.room);

  final LiteExpansionArena arena;
  final String room;
  final enteredLife = <String, double>{};
  final defeated = <String>{};

  Map<String, Object> get frame => {
    'area': arena._frame,
    'room': room,
    if (enteredLife.isNotEmpty) 'life': Map.of(enteredLife),
    if (defeated.isNotEmpty) 'defeated': defeated.toList(),
  };

  static _LiteExpansionArenaState? read(Object? data) {
    if (data is! Map || data['room'] is! String) return null;
    final arena = LiteExpansionArena._read(data['area']);
    if (arena == null) return null;
    final state = _LiteExpansionArenaState(arena, data['room'] as String);
    state.defeated.addAll(_list(data['defeated']).whereType<String>());
    if (data['life'] case final Map entries) {
      for (final entry in entries.entries) {
        final key = entry.key;
        final life = entry.value;
        if (key is String &&
            life is num &&
            life.isFinite &&
            life > 0 &&
            !state.defeated.contains(key)) {
          state.enteredLife[key] = life.toDouble();
        }
      }
    }
    return state;
  }
}

extension LiteExpansionArenaPlay on LiteRun {
  bool get _canUseExpansionArena => !bossRushActive && !restHub && !finished;

  String _expansionActorKey(LiteCoopFighter? fighter) =>
      fighter == null ? 'host' : 'guest:${fighter.account}';

  Iterable<_LiteExpansionArenaState> get _expansionArenasInRoom {
    final room = inputArena;
    return _expansionArenas.values.where((state) => state.room == room);
  }

  bool expansionArenaDefeated(String id, {LiteCoopFighter? fighter}) =>
      _expansionArenas[id]?.defeated.contains(_expansionActorKey(fighter)) ??
      false;

  bool expansionArenaHasEntrant(String id, {LiteCoopFighter? fighter}) {
    final state = _expansionArenas[id];
    return state != null &&
        state.room == inputArena &&
        state.enteredLife.containsKey(_expansionActorKey(fighter));
  }

  /// Invoked by the authority after the arena entrance has accepted the actor.
  /// A repeated transition keeps the first snapshot and cannot restore a defeat.
  bool enterExpansionArena(
    LiteExpansionArena arena, {
    LiteCoopFighter? fighter,
  }) {
    final life = fighter?.hp ?? hp;
    if (!_canUseExpansionArena ||
        !arena._valid ||
        !life.isFinite ||
        life <= 0 ||
        fighter != null &&
            (!fighter.connected || !coopFighters.contains(fighter)) ||
        _blocked(arena.entry, LiteRun._playerRadius) ||
        !_validExpansionExit(arena, arena.exit)) {
      return false;
    }
    final key = _expansionActorKey(fighter);
    final existing = _expansionArenas[arena.id];
    if (existing != null &&
        (existing.room != inputArena ||
            !existing.arena._sameSpace(arena) ||
            existing.defeated.contains(key))) {
      return false;
    }
    if (_expansionArenasInRoom.any(
      (state) => state.enteredLife.containsKey(key),
    )) {
      return false;
    }
    final state = _expansionArenas.putIfAbsent(
      arena.id,
      () => _LiteExpansionArenaState(arena, inputArena),
    );
    state.enteredLife[key] = life;
    _moveExpansionFighter(arena.entry, fighter);
    return true;
  }

  /// The encounter can remove an entrant on ordinary exit or completion.
  bool leaveExpansionArena(String id, {LiteCoopFighter? fighter}) {
    if (fighter != null && !coopFighters.contains(fighter) ||
        !expansionArenaHasEntrant(id, fighter: fighter)) {
      return false;
    }
    final state = _expansionArenas[id]!;
    final outside = _expansionExitFor(state.arena);
    if (outside == null) return false;
    state.enteredLife.remove(_expansionActorKey(fighter));
    _moveExpansionFighter(outside, fighter);
    return true;
  }

  bool _validExpansionExit(LiteExpansionArena arena, Point<double> point) =>
      !arena.contains(point) && !_blocked(point, LiteRun._playerRadius);

  Point<double>? _expansionExitFor(LiteExpansionArena arena) {
    if (_validExpansionExit(arena, arena.exit)) return arena.exit;
    final safe = _safePoint(arena.exit, LiteRun._playerRadius, _floorSpawn);
    if (_validExpansionExit(arena, safe)) return safe;
    return _validExpansionExit(arena, _floorSpawn) ? _floorSpawn : null;
  }

  Point<double> _keepOutsideExpansionArena(
    Point<double> before,
    Point<double> after, [
    LiteCoopFighter? fighter,
  ]) {
    if (_expansionArenas.isEmpty ||
        !_canUseExpansionArena ||
        fighter?.hired == true) {
      return after;
    }
    final key = _expansionActorKey(fighter);
    for (final state in _expansionArenasInRoom) {
      final arena = state.arena;
      if (arena.contains(after) && !state.enteredLife.containsKey(key)) {
        return _validExpansionExit(arena, before)
            ? before
            : _expansionExitFor(arena) ?? before;
      }
    }
    return after;
  }

  bool _defeatExpansionEntrant([LiteCoopFighter? fighter]) {
    if (_expansionArenas.isEmpty || !_canUseExpansionArena) {
      return false;
    }
    final at = fighter?.position ?? position;
    final key = _expansionActorKey(fighter);
    for (final state in _expansionArenasInRoom) {
      final atEntry = state.enteredLife[key];
      if (atEntry == null || !state.arena.contains(at)) continue;
      final outside = _expansionExitFor(state.arena);
      if (outside == null) return false;

      state.enteredLife.remove(key);
      state.defeated.add(key);
      _moveExpansionFighter(outside, fighter);
      final life = atEntry * .75;
      if (fighter == null) {
        _night.reset();
        _plagueFormRemaining = 0;
        if (_mimic case final form?) _revertMimic(form, null);
        hp = life;
        _hitProtectionRemaining = LiteRun.lifeHitProtection;
      } else {
        fighter._night.reset();
        fighter._plagueFormRemaining = 0;
        if (fighter._mimic case final form?) _revertMimic(form, fighter);
        fighter.hp = life;
        fighter._protection = LiteRun.lifeHitProtection;
      }
      return true;
    }
    return false;
  }

  void _moveExpansionFighter(Point<double> at, LiteCoopFighter? fighter) {
    final id = fighter?.id ?? 0;
    _dashLandings.remove(id);
    _freeDashOrigins.remove(id);
    _burstTraces.remove(id);
    endRescue(fighter);
    if (fighter == null) {
      position = at;
      _burstTime = _windup = _clashRemaining = 0;
      _block.held = false;
      setAttackHeld(false);
    } else {
      fighter
        ..position = at
        .._dashRemaining = 0
        .._windup = 0
        .._assassinSideBlade = 0
        ..movement = const Point(0, 0)
        .._attackHeld = false
        .._block.held = false
        ..firing = false;
    }
  }

  void _leaveAllExpansionArenas() {
    for (final state in _expansionArenas.values) {
      state.enteredLife.clear();
    }
    _expansionArenas.removeWhere((_, state) => state.defeated.isEmpty);
  }

  void _restoreExpansionArenas(Object? frame) {
    for (final data in _list(frame)) {
      final state = _LiteExpansionArenaState.read(data);
      if (state == null) continue;
      if (state.room != inputArena || !_canUseExpansionArena) {
        state.enteredLife.clear();
      }
      _expansionArenas.putIfAbsent(state.arena.id, () => state);
    }
  }
}
