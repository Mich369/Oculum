part of 'oculum_lite_run.dart';

extension LiteDashCrossings on LiteRun {
  static const _nearPad = Point<double>(24.35, 2.28);
  static const _farPad = Point<double>(29.55, 2.28);
  static const _padDuration = .34;
  static const _edgeReach = 1.4;
  static const _jumpReach = 4.7;
  static const _sweepStep = .075;

  List<(Point<double>, Point<double>)> get _dashConnections =>
      usesSuspendedFloor
      ? suspendedCrossings
      : obstacles.any((wall) => wall.dashGap)
      ? const [(_nearPad, _farPad)]
      : const [];

  List<Point<double>> get dashPads => [
    for (final (start, end) in _dashConnections) ...[start, end],
  ];

  bool nearDashPad([LiteCoopFighter? fighter]) {
    final at = fighter?.position ?? position;
    return dashPads.any((pad) => pad.distanceTo(at) < 1.15);
  }

  void _placeCrossing() {
    if (usesSuspendedFloor ||
        !(campPatrols && stage == 0 ||
            realm == LiteRealm.postea && actRoom == 2))
      return;
    if (_blocked(_nearPad, LiteRun._playerRadius) ||
        _blocked(_farPad, LiteRun._playerRadius)) {
      return;
    }
    obstacles.addAll([
      LiteObstacle(25.75, 0, 2.15, 4.12, dashGap: true, fixedMap: true),
      LiteObstacle(27.9, 3.68, 4.10, .46, fixedMap: true),
      LiteObstacle(31.49, 0, .51, 4.12, fixedMap: true),
    ]);
  }

  /// Geometric preview with no held movement. It does not spend a dash,
  /// advance the world, or test the actor's temporary cooldown or conditions.
  Point<double>? previewDashCrossing(
    Point<double> from,
    Point<double> target,
  ) => _dashCrossingExit(from, target, const Point(0, 0))?.$1;

  (Point<double>, bool)? _dashCrossingExit(
    Point<double> at,
    Point<double> target,
    Point<double> input,
  ) {
    Point<double>? destination;
    var nearest = 1.15;
    for (final (start, end) in _dashConnections) {
      final startDistance = at.distanceTo(start);
      final endDistance = at.distanceTo(end);
      if (startDistance < nearest) {
        nearest = startDistance;
        destination = end;
      }
      if (endDistance < nearest) {
        nearest = endDistance;
        destination = start;
      }
    }
    final aim = LiteRun._unit(target - at);
    final heading = input.magnitude > .01 ? LiteRun._unit(input) : aim;
    final guided = destination;
    Point<double>? exit;
    var freeJump = false;
    if (usesSuspendedFloor) {
      if (guided != null) {
        final forward = LiteRun._unit(guided - at);
        final facing = heading.x * forward.x + heading.y * forward.y;
        if (heading.magnitude < .01 || facing >= .78) {
          final firstLanding = _freeDashLanding(at, forward);
          if (firstLanding != null &&
              at.distanceTo(guided) <= _jumpReach &&
              _clearLandingStrip(firstLanding, guided)) {
            exit = guided;
          }
        }
      }
      if (exit == null && heading.magnitude > .01) {
        exit = _freeDashLanding(at, heading);
        freeJump = exit != null;
      }
    } else if (guided != null) {
      final forward = LiteRun._unit(guided - at);
      final facing = max(
        aim.x * forward.x + aim.y * forward.y,
        input.x * forward.x + input.y * forward.y,
      );
      if (facing >= .34) exit = guided;
    }
    if (exit == null || _blocked(exit, LiteRun._playerRadius)) return null;
    return (exit, freeJump);
  }

  bool _tryPadDash(Point<double> target, [LiteCoopFighter? fighter]) {
    if (gripRemaining(fighter) > 0) return false;
    final at = fighter?.position ?? position;
    final crossing = _dashCrossingExit(
      at,
      target,
      fighter?.movement ?? _lastMove,
    );
    if (crossing == null) return false;
    final (exit, freeJump) = crossing;
    // A crossing is a successful dash, even though it has its own protection.
    (fighter?._bandit ?? _bandit).dodgeReady = false;
    final forward = LiteRun._unit(exit - at);
    final speed = at.distanceTo(exit) / _padDuration;
    final actor = fighter?.id ?? 0;
    _dashLandings[actor] = exit;
    if (freeJump) _freeDashOrigins[actor] = at;
    if (fighter == null) {
      _burstDirection = forward;
      _burstSpeed = speed;
      _burstTime = _padDuration;
      _dashCooldown = 1.1;
      _invulnerability = max(_invulnerability, _padDuration);
    } else {
      fighter
        .._dashDirection = forward
        .._dashSpeed = speed
        .._dashRemaining = _padDuration
        .._dashCooldown = 1.1
        .._protection = max(fighter._protection, _padDuration);
    }
    _beginBurstTrace(LiteBurstKind.phase, _padDuration, fighter: fighter);
    return true;
  }

  Point<double>? _freeDashLanding(Point<double> from, Point<double> direction) {
    if (_blocked(from, LiteRun._playerRadius)) return null;
    final islands = suspendedPlatforms;
    var crossedVoid = false;
    var reachedFirstIsland = false;
    final samples = (_jumpReach / _sweepStep).ceil();
    for (var i = 1; i <= samples; i++) {
      final distance = min(_jumpReach, i * _sweepStep);
      final sample = from + direction * distance;
      if (obstacles.any(
            (wall) => wall._intersects(
              sample.x,
              sample.y,
              LiteRun._playerRadius * LiteRun._playerRadius,
            ),
          ) ||
          (secretMaze?._blocksPoint(
                sample.x,
                sample.y,
                LiteRun._playerRadius,
              ) ??
              false)) {
        return null;
      }
      if (!islands.any((island) => island.contains(sample))) {
        if (reachedFirstIsland || !crossedVoid && distance > _edgeReach) {
          return null;
        }
        crossedVoid = true;
      } else if (crossedVoid) {
        reachedFirstIsland = true;
        final stable = sample + direction * .18;
        if (!_blocked(sample, LiteRun._playerRadius + .12) &&
            !_blocked(stable, LiteRun._playerRadius)) {
          return sample;
        }
      } else if (distance > _edgeReach) {
        return null;
      }
    }
    return null;
  }

  bool _clearLandingStrip(Point<double> first, Point<double> finish) {
    final delta = finish - first;
    final steps = max(1, (delta.magnitude / _sweepStep).ceil());
    for (var i = 0; i <= steps; i++) {
      if (_blocked(first + delta * (i / steps), LiteRun._playerRadius)) {
        return false;
      }
    }
    return true;
  }

  Point<double> _advancePadDash(
    Point<double> at,
    double remaining,
    double elapsed,
    int fighterId,
  ) {
    final landing = _dashLandings[fighterId]!;
    if (remaining > elapsed + 1e-9) {
      return at + (landing - at) * (elapsed / remaining);
    }
    _dashLandings.remove(fighterId);
    final freeJump = _freeDashOrigins.remove(fighterId) != null;
    if (!freeJump) {
      final finish = usesSuspendedFloor
          ? suspendedCrossings.lastOrNull?.$2
          : _farPad;
      if (landing == finish &&
          achievements.add('passaggio-scatto-$inputArena')) {
        _awardPartyObser(9);
        message = 'Passaggio della pedana · +9 Obser.';
      }
    }
    return landing;
  }

  List<Object?> get _padFrames => [
    for (final entry in _dashLandings.entries)
      [
        entry.key,
        _savePoint(entry.value),
        entry.key == 0
            ? _burstTime
            : _coopFighterById(entry.key)?._dashRemaining ?? 0,
        if (_freeDashOrigins[entry.key] case final from?) _savePoint(from),
      ],
  ];

  void _restorePadFrames(Object? data) {
    final connections = _dashConnections;
    final suspended = usesSuspendedFloor;
    if (connections.isEmpty && !suspended) return;
    final recoverRoutedFloor = suspended && !inSecretAct;
    final launchSites = <int, Point<double>>{};
    for (final saved in _list(data)) {
      if (saved is! List || (saved.length != 3 && saved.length != 4)) continue;
      final id = _int(saved[0], -1);
      final fighter = _coopFighterById(id);
      if (id != 0 && fighter == null) continue;
      final at = fighter?.position ?? position;
      final landing = _point(saved[1]);
      final duration = _num(saved[2]).clamp(0.0, _padDuration).toDouble();
      final freeJump = saved.length == 4;
      final Point<double> start;
      if (freeJump) {
        if (!usesSuspendedFloor || saved[3] is! List) continue;
        start = _point(saved[3]);
      } else {
        final pair = connections
            .where((ends) => ends.$1 == landing || ends.$2 == landing)
            .firstOrNull;
        if (pair == null) continue;
        start = pair.$1 == landing ? pair.$2 : pair.$1;
      }
      final axis = LiteRun._unit(landing - start);
      final delta = at - start;
      final along = delta.x * axis.x + delta.y * axis.y;
      final lateral = delta.x * axis.y - delta.y * axis.x;
      final length = start.distanceTo(landing);
      if (along < -1.2 || along > length + 1.2 || lateral.abs() > 1.2) {
        continue;
      }
      if (!suspended ||
          recoverRoutedFloor &&
              length <= _jumpReach &&
              at.distanceTo(start) <= _jumpReach + 1.2) {
        launchSites[id] = start;
      }
      if (duration <= 0 || _blocked(landing, LiteRun._playerRadius)) continue;
      if (freeJump) {
        final projected = _freeDashLanding(
          start,
          LiteRun._unit(landing - start),
        );
        if (projected == null ||
            projected.distanceTo(landing) > _sweepStep * 2) {
          continue;
        }
      }
      _dashLandings[id] = landing;
      if (freeJump) _freeDashOrigins[id] = start;
      if (fighter == null) {
        _burstTime = duration;
        _burstDirection = LiteRun._unit(landing - position);
        _invulnerability = max(_invulnerability, duration);
      } else {
        fighter
          .._dashRemaining = duration
          .._dashDirection = LiteRun._unit(landing - fighter.position)
          .._protection = max(fighter._protection, duration);
      }
    }
    if (secretFloor case final floor?) {
      _repairStrandedSecretFighters(floor);
    } else {
      _repairStrandedCrossingFighters(launchSites, suspended: suspended);
    }
  }

  void _repairStrandedCrossingFighters(
    Map<int, Point<double>> launchSites, {
    required bool suspended,
  }) {
    const radius = LiteRun._playerRadius;
    Point<double>? destination(int id, Point<double> at, Point<double> spawn) {
      if (_dashLandings.containsKey(id)) return null;
      final stranded = suspended
          ? !_supportedBySuspendedFloor(at.x, at.y, radius)
          : obstacles.any((wall) => wall.dashGap && wall.visibleAt(at, radius));
      if (!stranded) return null;
      // Use the entry pad when a flat checkpoint lost the crossing direction.
      // Recovery on either map avoids crossing the gap and granting its reward.
      final launch = launchSites[id] ?? (suspended ? null : _nearPad);
      if (launch != null && !_blocked(launch, radius)) return launch;
      final entry = _safePoint(spawn, radius, _floorSpawn);
      return _blocked(entry, radius) ? null : entry;
    }

    final hostRecovery = hp <= 0 ? null : destination(0, position, _floorSpawn);
    if (hostRecovery != null) {
      position = hostRecovery;
      _burstTime = 0;
      _burstTraces.remove(0);
      stride._reset();
    }
    for (final (index, fighter) in coopFighters.indexed) {
      if (fighter.hp <= 0) continue;
      final recovery = destination(
        fighter.id,
        fighter.position,
        _coopSpawn(index),
      );
      if (recovery == null) continue;
      fighter
        ..position = recovery
        .._dashRemaining = 0;
      _burstTraces.remove(fighter.id);
      fighter.stride._reset();
    }
  }

  /// A previous reader could discard a secret-floor free dash and save its
  /// airborne coordinates again. Re-seat only living actors without a valid
  /// dash on the walkable portion of the same floor.
  void _repairStrandedSecretFighters(LiteSecretFloor floor) {
    const radius = LiteRun._playerRadius;
    void repair(int id, Point<double> at, void Function(Point<double>) move) {
      if (_dashLandings.containsKey(id) ||
          _supportedBySuspendedFloor(at.x, at.y, radius)) {
        return;
      }
      move(
        floor._groundedSite(
          at,
          radius + .05,
          accepts: (site) => !_blocked(site, radius),
        ),
      );
      _burstTraces.remove(id);
    }

    if (!hostDown) {
      repair(0, position, (at) {
        position = at;
        _burstTime = 0;
      });
    }
    for (final fighter in coopFighters) {
      if (fighter.hp <= 0) continue;
      repair(fighter.id, fighter.position, (at) {
        fighter.position = at;
        fighter._dashRemaining = 0;
      });
    }
  }
}
