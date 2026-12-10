part of 'oculum_lite_run.dart';

class _LitePatrolFlight {
  const _LitePatrolFlight(this.start, this.end, this.returning);
  final Point<double> start, end;
  final bool returning;
  List<Object> get frame => [_savePoint(start), _savePoint(end), returning];

  static _LitePatrolFlight? read(Object? raw) {
    if (raw is! List || raw.length != 3 || raw[2] is! bool) return null;
    final start = _point(raw[0]);
    final end = _point(raw[1]);
    final distance = start.distanceTo(end);
    return distance >= 1.0 && distance <= 5.1
        ? _LitePatrolFlight(start, end, raw[2] as bool)
        : null;
  }
}

class _LitePatrolItinerary {
  const _LitePatrolItinerary(this.points, this.landing);
  final List<Point<double>> points;
  final Point<double>? landing;
  List<Object?> get frame => [
    points.map(_savePoint).toList(),
    landing == null ? null : _savePoint(landing!),
  ];

  static _LitePatrolItinerary? read(Object? raw) {
    if (raw is! List || raw.length != 2 || raw[0] is! List) return null;
    final waypoints = raw[0] as List;
    if (waypoints.isEmpty || waypoints.length > 110) return null;
    final points = waypoints.map(_point).toList();
    return _LitePatrolItinerary(points, raw[1] == null ? null : _point(raw[1]));
  }
}

extension LiteEnemyPatrolCrossings on LiteRun {
  static const _patrolFlightSpeed = 13.1;
  static const _patrolAirLimit = 4.75;

  bool _canCrossOnPatrol(LiteEnemy enemy) =>
      usesSuspendedFloor &&
      !inSecretAct &&
      !_deepChamber &&
      !usesSubArena &&
      !bossRushActive &&
      !stageClear &&
      _hasEnemyTacticalDash(enemy) &&
      enemy.guard?.mode == LiteGuardMode.ronda &&
      enemy.stunned <= 0 &&
      enemy.muddied <= 0 &&
      !enemy.attacking;

  bool _patrolTouchesAtrium(Point<double> at, double radius) =>
      inExplorationAtrium(at) ||
      inExplorationAtrium(at + Point(radius, 0)) ||
      inExplorationAtrium(at - Point(radius, 0)) ||
      inExplorationAtrium(at + Point(0, radius)) ||
      inExplorationAtrium(at - Point(0, radius));

  bool _patrolGroundSafely(Point<double> at, double radius) =>
      !_patrolTouchesAtrium(at, radius) && !_blocked(at, radius);

  Point<double> _patrolDefeatLootSite(LiteEnemy enemy) {
    final at = enemy.position;
    final flight = enemy._patrolFlight;
    if (flight == null || !usesSuspendedFloor || !_blocked(at, .18)) return at;
    const radius = LiteRun._playerRadius;
    final nearStart = at.distanceTo(flight.start) <= at.distanceTo(flight.end);
    final ledges = nearStart
        ? [flight.start, flight.end]
        : [flight.end, flight.start];
    for (final ledge in ledges) {
      if (_patrolGroundSafely(ledge, radius)) return ledge;
    }
    // Cover can be placed at a landing during flight. Try a nearby part of
    // either ledge before using the actual point of defeat.
    for (final ledge in ledges) {
      final nearby = _safePoint(ledge, radius, ledge);
      if (_patrolGroundSafely(nearby, radius)) return nearby;
    }
    return at;
  }

  bool _patrolAirSafely(Point<double> at, double radius) =>
      !_patrolTouchesAtrium(at, radius) &&
      !obstacles.any((wall) => wall._intersects(at.x, at.y, radius * radius));

  bool _patrolWalkLane(Point<double> first, Point<double> last, double radius) {
    final delta = last - first;
    final count = max(1, (delta.magnitude / .68).ceil());
    for (var i = 0; i <= count; i++) {
      if (!_patrolGroundSafely(first + delta * (i / count), radius)) {
        return false;
      }
    }
    return true;
  }

  bool _patrolFlightLane(
    Point<double> first,
    Point<double> last,
    double radius, {
    bool continuing = false,
  }) {
    final delta = last - first;
    final length = delta.magnitude;
    if (length > _patrolAirLimit ||
        (!continuing &&
            (length < 1 || !_patrolGroundSafely(first, radius))) ||
        !_patrolGroundSafely(last, radius)) {
      return false;
    }
    final count = max(1, (length / .10).ceil());
    var crossesVoid = continuing;
    for (var i = 0; i <= count; i++) {
      final at = first + delta * (i / count);
      if (!_patrolAirSafely(at, radius)) return false;
      if (!crossesVoid) {
        crossesVoid = !_supportedBySuspendedFloor(at.x, at.y, radius);
      }
    }
    return crossesVoid;
  }

  // The site is pre-authored by the map. Short graph searches happen only when
  // an eligible patrol chooses a destination, never during a dash.
  List<Point<double>>? _naturalPatrolPath(
    Point<double> from,
    Point<double> to,
    double radius,
  ) {
    if (_patrolWalkLane(from, to, radius)) return [to];
    final platforms = _baseSuspendedPlatforms;
    final candidates = <Point<double>>{from, to};
    void add(Point<double> point) {
      if (point.distanceTo(from) <= 37 &&
          point.distanceTo(to) <= 37 &&
          _patrolGroundSafely(point, radius)) {
        candidates.add(point);
      }
    }

    for (var i = 0; i < platforms.length; i++) {
      final a = platforms[i];
      add(Point((a.left + a.right) / 2, (a.top + a.bottom) / 2));
      for (var j = i + 1; j < platforms.length; j++) {
        final b = platforms[j];
        final left = max(a.left, b.left), right = min(a.right, b.right);
        final top = max(a.top, b.top), bottom = min(a.bottom, b.bottom);
        if (right >= left && bottom >= top) {
          add(Point((left + right) / 2, (top + bottom) / 2));
        }
      }
    }
    final nodes = candidates.take(55).toList();
    final previous = <int, int>{0: -1};
    final frontier = <int>[0];
    for (var step = 0; step < frontier.length; step++) {
      final current = frontier[step];
      for (var i = 1; i < nodes.length; i++) {
        if (previous.containsKey(i) ||
            nodes[current].distanceTo(nodes[i]) > 15 ||
            !_patrolWalkLane(nodes[current], nodes[i], radius)) {
          continue;
        }
        previous[i] = current;
        if (i == 1) {
          final reversed = <Point<double>>[];
          for (var next = i; next > 0; next = previous[next]!) {
            reversed.add(nodes[next]);
          }
          return reversed.reversed.toList(growable: true);
        }
        frontier.add(i);
      }
    }
    return null;
  }

  _LitePatrolItinerary? _choosePatrolItinerary(LiteEnemy enemy) {
    final sites =
        [
          for (final (first, second) in suspendedCrossings)
            for (final pair in [(first, second), (second, first)])
              if (enemy.position.distanceTo(pair.$1) <= 34) pair,
        ]..sort(
          (a, b) => enemy.position
              .distanceTo(a.$1)
              .compareTo(enemy.position.distanceTo(b.$1)),
        );
    final eligibleAtDistance = (seed ^ enemy.id) % 4 == 0;
    for (final (approach, landing) in sites) {
      final distance = enemy.position.distanceTo(approach);
      if (distance > 2.0 && !eligibleAtDistance) break;
      if (_patrolFlightLane(approach, landing, enemy.radius)) {
        final alternative = _naturalPatrolPath(approach, landing, enemy.radius);
        if (alternative != null) {
          final way = _naturalPatrolPath(
            enemy.position,
            approach,
            enemy.radius,
          );
          if (way != null) {
            return _LitePatrolItinerary([...way, ...alternative], null);
          }
        } else {
          final way = _naturalPatrolPath(
            enemy.position,
            approach,
            enemy.radius,
          );
          if (way != null) return _LitePatrolItinerary(way, landing);
        }
      } else if (_patrolWalkLane(approach, landing, enemy.radius)) {
        final way = _naturalPatrolPath(enemy.position, approach, enemy.radius);
        if (way != null) return _LitePatrolItinerary([...way, landing], null);
      }
    }
    return null;
  }

  bool _tickIdleSuspendedPatrol(LiteEnemy enemy, double elapsed) {
    if (!_canCrossOnPatrol(enemy) ||
        time < enemy._patrolWaitUntil ||
        (enemy.guard?.target != null &&
            enemy.guard?.target != enemy.guard?.post)) {
      return false;
    }
    final route = enemy._patrolItinerary ??= _choosePatrolItinerary(enemy);
    if (route == null) {
      enemy._patrolWaitUntil = time + 4 + enemy.id % 3 * .9;
      return false;
    }
    final goal = route.points.first;
    final delta = goal - enemy.position;
    final heading = LiteRun._unit(delta);
    if (heading.magnitude > 0) enemy.guard!.facing = heading;
    final travel = elapsed * max(.95, enemy.kind.speed * .74);
    if (delta.magnitude > travel) {
      final next = enemy.position + heading * travel;
      if (_patrolGroundSafely(next, enemy.radius)) {
        enemy.position = next;
      } else {
        enemy
          .._patrolItinerary = null
          .._patrolWaitUntil = time + 1.1;
      }
      return true;
    }
    if (!_patrolGroundSafely(goal, enemy.radius)) {
      enemy
        .._patrolItinerary = null
        .._patrolWaitUntil = time + 1.1;
      return true;
    }
    enemy.position = goal;
    route.points.removeAt(0);
    if (route.points.isNotEmpty) return true;
    enemy._patrolItinerary = null;
    final landing = route.landing;
    if (landing != null && _patrolFlightLane(goal, landing, enemy.radius)) {
      final flight = _LitePatrolFlight(goal, landing, false);
      enemy._patrolFlight = flight;
      _writePatrolFlightTrace(enemy, flight);
    } else {
      enemy._patrolWaitUntil = time + 2.1 + enemy.id % 4 * .35;
    }
    return true;
  }

  void _writePatrolFlightTrace(LiteEnemy enemy, _LitePatrolFlight flight) {
    final at = enemy.position;
    final landing = flight.returning ? flight.start : flight.end;
    final remaining = at.distanceTo(landing) / _patrolFlightSpeed;
    _burstTraces[-enemy.id] = LiteBurstTrace._(
      LiteBurstKind.dash,
      time,
      remaining,
      LiteRun._unit(landing - at),
      at,
      [at],
    );
  }

  void _tickPatrolFlight(LiteEnemy enemy, double elapsed) {
    var flight = enemy._patrolFlight!;
    final knownConnection = suspendedCrossings.any(
      (site) =>
          (site.$1 == flight.start && site.$2 == flight.end) ||
          (site.$2 == flight.start && site.$1 == flight.end),
    );
    if (!knownConnection) {
      enemy._patrolFlight = null;
      return;
    }
    var landing = flight.returning ? flight.start : flight.end;
    final at = enemy.position;
    final budget = elapsed * _patrolFlightSpeed;
    Point<double> stepToward(Point<double> target) {
      final delta = target - at;
      return delta.magnitude <= budget
          ? target
          : at + LiteRun._unit(delta) * budget;
    }

    var next = stepToward(landing);
    if (!_patrolGroundSafely(landing, enemy.radius) ||
        !_patrolAirSafely(next, enemy.radius)) {
      final alternative = flight.returning ? flight.end : flight.start;
      if (!_patrolFlightLane(at, alternative, enemy.radius, continuing: true)) {
        _recordBurstTrace(-enemy.id, at, 0);
        if (_patrolGroundSafely(at, enemy.radius)) {
          enemy
            .._patrolFlight = null
            .._patrolWaitUntil = time + 3.0;
        }
        return;
      }
      flight = _LitePatrolFlight(flight.start, flight.end, !flight.returning);
      enemy._patrolFlight = flight;
      landing = alternative;
      next = stepToward(landing);
      _writePatrolFlightTrace(enemy, flight);
    }
    if (_burstTraces[-enemy.id]?.finished != false) {
      _writePatrolFlightTrace(enemy, flight);
    }
    if (next != landing) {
      enemy.position = next;
      if (enemy.guard case final mind?) {
        mind.facing = LiteRun._unit(landing - at);
      }
      _recordBurstTrace(
        -enemy.id,
        next,
        next.distanceTo(landing) / _patrolFlightSpeed,
      );
      return;
    }
    enemy
      ..position = landing
      .._patrolFlight = null
      .._patrolWaitUntil = time + 2.1 + enemy.id % 4 * .35;
    _recordBurstTrace(-enemy.id, landing, 0);
  }
}
