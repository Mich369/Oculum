part of 'oculum_lite_run.dart';

/// A host-simulated approach, pickup and withdrawal, also carried in saved runs.
class LiteBriganteTrapRescue {
  LiteBriganteTrapRescue._(
    this.brigante,
    this.ally,
    this.trap,
    this.from,
    this.pickup,
    this.allyFrom,
    this.withdrawal,
    this.halfDamage,
  );

  static const _approach = .22;
  static const _pull = .19;
  static const _settle = .065;
  static const _duration = _approach + _pull + _settle;

  final int brigante, ally, trap;
  final Point<double> from, pickup, allyFrom, withdrawal;
  final bool halfDamage;
  double _elapsed = 0;

  double get pickupProgress => (_elapsed / _approach).clamp(0.0, 1.0);
  double get withdrawalProgress =>
      ((_elapsed - _approach) / _pull).clamp(0.0, 1.0);
  double get landingProgress =>
      ((_elapsed - _approach - _pull) / _settle).clamp(0.0, 1.0);

  static double _ease(double t) => t * t * (3 - 2 * t);

  Point<double> get brigantePosition =>
      from +
      (pickup - from) * _ease(pickupProgress) +
      withdrawal * _ease(withdrawalProgress);
  Point<double> get allyPosition =>
      allyFrom + withdrawal * _ease(withdrawalProgress);

  List<Object?> get _frame => [
    brigante,
    ally,
    trap,
    _savePoint(from),
    _savePoint(pickup),
    _savePoint(allyFrom),
    _savePoint(withdrawal),
    halfDamage,
    _elapsed,
  ];
}

extension LiteBriganteTrapPlay on LiteRun {
  static const _rescueReach = 6.0;

  double get briganteSafeRescueReach =>
      min(_rescueReach, 3.0 + powerRank(LitePowerUp.passo));

  Iterable<LiteBriganteTrapRescue> get briganteTrapRescues =>
      _briganteTrapRescues.values;

  bool briganteTrapMoving(int id) => _briganteTrapRescues.values.any(
    (rescue) => rescue.brigante == id || rescue.ally == id,
  );

  Iterable<LiteCoopFighter> get _trapFighters sync* {
    yield* coopFighters;
    yield* clones.whereType<LiteCoopFighter>();
  }

  LiteClone? _trapActor(int id) =>
      _coopFighterById(id) ??
      clones.where((actor) => actor.id == id).firstOrNull;

  bool _trapActorActive(int id, LiteClone? actor) {
    if (id == 0) return !hostDown;
    if (actor == null || actor.hp <= 0 || actor.corrupted) return false;
    if (actor is LiteCoopFighter) return actor.connected || actor.hired;
    return !actor.assassinDecoy &&
        !actor.forgedWeapon &&
        !actor.burrowing &&
        !actor.petDashing &&
        (actor.ownerId == 0 ||
            _escortOwnerById(actor.ownerId)?.connected == true);
  }

  bool _trapActorCanMove(int id, LiteClone? actor, {bool carried = false}) {
    if (!_trapActorActive(id, actor) || _dashLandings.containsKey(id)) {
      return false;
    }
    final fighter = actor is LiteCoopFighter ? actor : null;
    if (id != 0 && fighter == null) return true;
    final immobilized =
        (fighter?.night ?? _night).stun > 0 ||
        (fighter?.conditions ?? conditions).frozen;
    return (carried || !immobilized) &&
        (fighter?.night ?? _night).bat <= 0 &&
        gripRemaining(fighter) <= 0 &&
        banditRopes(fighter) <= 0 &&
        !_shadowRays.containsKey((false, id)) &&
        _banditEscape?.launches.containsKey(id) != true;
  }

  bool _startBriganteTrapRescue(
    int index,
    List<LiteFloorTrap> traps,
    int allyId,
    LiteClone? ally,
    List<LiteCoopFighter?> brigantes,
  ) {
    if (brigantes.isEmpty || !_trapActorCanMove(allyId, ally, carried: true)) {
      return false;
    }
    final trap = traps[index];
    final room = floorSectorAt(trap.position);
    if (room == null) return false;
    final at = ally?.position ?? position;
    // Stable tie break so the same party state picks the same responder.
    final responders =
        [
          for (final brigante in brigantes)
            (brigante, (brigante?.position ?? position).distanceTo(at)),
        ]..sort((a, b) {
          final distance = a.$2.compareTo(b.$2);
          return distance != 0
              ? distance
              : (a.$1?.id ?? 0).compareTo(b.$1?.id ?? 0);
        });
    for (final (brigante, distance) in responders) {
      final id = brigante?.id ?? 0;
      final from = brigante?.position ?? position;
      if (id == allyId ||
          distance > _rescueReach ||
          briganteTrapMoving(id) ||
          !_trapActorCanMove(id, brigante) ||
          _briganteTrapRooms.contains((id, room)) ||
          (brigante == null
              ? _burstTime > 0 || invulnerable
              : brigante._dashRemaining > 0 ||
                    brigante.protected ||
                    openProtects(id)) ||
          traps.any((hazard) => hazard.contains(from))) {
        continue;
      }
      final path = _briganteRescuePath(from, at, index, traps);
      if (path == null) continue;
      final rescue = LiteBriganteTrapRescue._(
        id,
        allyId,
        index,
        from,
        path.$1,
        at,
        path.$2,
        distance > briganteSafeRescueReach,
      );
      _briganteTrapRooms.add((id, room));
      _briganteTrapRescues[id] = rescue;
      _stopForTrapRescue(brigante);
      _stopForTrapRescue(ally);
      final heading = LiteRun._unit(rescue.pickup - from);
      _burstTraces[id] = LiteBurstTrace._(
        LiteBurstKind.phase,
        time,
        LiteBriganteTrapRescue._duration,
        heading.magnitude > 0 ? heading : LiteRun._unit(rescue.withdrawal),
        from,
        [from],
      );
      return true;
    }
    return false;
  }

  (Point<double>, Point<double>)? _briganteRescuePath(
    Point<double> from,
    Point<double> allyAt,
    int index,
    List<LiteFloorTrap> traps,
  ) {
    final trap = traps[index];
    final towardRescuer = LiteRun._unit(from - allyAt);
    for (final turn in [0, 1, -1, 2, -2, 3, -3, 4, -4, 5, -5, 6]) {
      final direction = _rotate(towardRescuer, turn * pi / 6);
      final pickup = from.distanceTo(allyAt) <= .62
          ? from
          : allyAt + direction * .62;
      if (pickup.distanceTo(from) > _rescueReach ||
          !_briganteSafeTrapStrip(from, pickup, traps, index)) {
        continue;
      }
      for (final length in [1.30, 1.60, 1.90, 2.20]) {
        final tow = direction * length;
        final briganteEnd = pickup + tow;
        final allyEnd = allyAt + tow;
        final clearance = trap.radius + LiteRun._playerRadius + .14;
        if (briganteEnd.distanceTo(trap.position) < clearance ||
            allyEnd.distanceTo(trap.position) < clearance) {
          continue;
        }
        if (_briganteSafeTrapStrip(pickup, briganteEnd, traps, index) &&
            _briganteSafeTrapStrip(allyAt, allyEnd, traps, index)) {
          return (pickup, tow);
        }
      }
    }
    return null;
  }

  bool _briganteSafeTrapStrip(
    Point<double> from,
    Point<double> to,
    List<LiteFloorTrap> traps,
    int ignored,
  ) {
    if (!_clearLandingStrip(from, to)) return false;
    for (final (index, trap) in traps.indexed) {
      if (index == ignored) continue;
      final broad = LiteFloorTrap._(
        trap.position,
        trap.radius + LiteRun._playerRadius,
        null,
      );
      if (broad.contains(from) ||
          broad.contains(to) ||
          broad._crosses(from, to)) {
        return false;
      }
    }
    return true;
  }

  void _stopForTrapRescue(LiteClone? actor) {
    if (actor == null) {
      _burstTime = _clashRemaining = _windup = 0;
      _block.held = false;
      setAttackHeld(false);
      endRescue();
    } else if (actor is LiteCoopFighter) {
      actor
        .._dashRemaining = 0
        .._windup = 0
        .._assassinSideBlade = 0
        .._attackHeld = false
        ..firing = false
        ..movement = const Point(0, 0)
        .._block.held = false;
      endRescue(actor);
    }
  }

  void _moveTrapActor(LiteClone? actor, Point<double> at, double elapsed) {
    final before = actor?.position ?? position;
    if (before == at) return;
    final facing = LiteRun._unit(at - before);
    if (actor == null) {
      position = at;
      aim = facing;
      stride._track(before, at, elapsed, walking: false);
    } else {
      actor.position = at;
      actor._poseAim = facing;
      if (actor is LiteCoopFighter) actor.aim = facing;
      actor.stride._track(before, at, elapsed, walking: false);
    }
  }

  void _tickBriganteTrapRescues(double elapsed) {
    if (_briganteTrapRescues.isEmpty) return;
    final traps = [
      for (final (i, site) in suspendedTrapSites.indexed) _floorTrap(i, site),
    ];
    for (final rescue in _briganteTrapRescues.values.toList()) {
      final brigante = rescue.brigante == 0
          ? null
          : _trapActor(rescue.brigante);
      final ally = rescue.ally == 0 ? null : _trapActor(rescue.ally);
      if (rescue.trap >= traps.length ||
          !_trapActorCanMove(rescue.brigante, brigante) ||
          !_trapActorCanMove(rescue.ally, ally, carried: true)) {
        _briganteTrapRescues.remove(rescue.brigante);
        continue;
      }
      rescue._elapsed += elapsed;
      final briganteAt = rescue.brigantePosition;
      final allyAt = rescue.allyPosition;
      if (!_briganteSafeTrapStrip(
            brigante?.position ?? position,
            briganteAt,
            traps,
            rescue.trap,
          ) ||
          !_briganteSafeTrapStrip(
            ally?.position ?? position,
            allyAt,
            traps,
            rescue.trap,
          )) {
        _briganteTrapRescues.remove(rescue.brigante);
        continue;
      }
      _moveTrapActor(brigante, briganteAt, elapsed);
      _moveTrapActor(ally, allyAt, elapsed);
      _recordBurstTrace(
        rescue.brigante,
        briganteAt,
        LiteBriganteTrapRescue._duration - rescue._elapsed,
      );
      if (rescue._elapsed < LiteBriganteTrapRescue._duration) continue;
      _briganteTrapRescues.remove(rescue.brigante);
      _floorTrapEruptions[rescue.trap]?.fighters.add(rescue.ally);
      if (rescue.halfDamage) {
        _damageFloorTrap(brigante, _floorTrapDamage(rescue.trap) / 2);
      }
      if (!finished && (brigante?.hp ?? hp) > 0) {
        message = rescue.halfDamage
            ? 'La Brigante porta in salvo un alleato e assorbe metà dei Danni.'
            : 'La Brigante porta in salvo un alleato.';
      }
    }
  }

  void _restoreBriganteTrapRescues(Object? data) {
    if (_briganteTrapArena != inputArena || data is! List) return;
    final traps = [
      for (final (i, site) in suspendedTrapSites.indexed) _floorTrap(i, site),
    ];
    const duration = LiteBriganteTrapRescue._duration;
    for (final record in data.take(LiteRun.maxCoopPlayers * 2)) {
      if (record
          case [
            final int id,
            final int allyId,
            final int index,
            final List from,
            final List pickup,
            final List allyFrom,
            final List tow,
            final bool halfDamage,
            final num elapsed,
          ]
          when id >= 0 &&
              allyId >= 0 &&
              id != allyId &&
              index >= 0 &&
              index < traps.length &&
              elapsed >= 0 &&
              elapsed < duration) {
        final brigante = id == 0 ? null : _trapActor(id);
        final ally = allyId == 0 ? null : _trapActor(allyId);
        final room = floorSectorAt(traps[index].position);
        if (room == null ||
            !_briganteTrapRooms.contains((id, room)) ||
            (brigante is LiteCoopFighter ? brigante.hero : hero) !=
                LiteHero.brigantePet ||
            !_trapActorActive(id, brigante) ||
            !_trapActorActive(allyId, ally) ||
            briganteTrapMoving(id) ||
            briganteTrapMoving(allyId)) {
          continue;
        }
        final rescue = LiteBriganteTrapRescue._(
          id,
          allyId,
          index,
          _point(from),
          _point(pickup),
          _point(allyFrom),
          _point(tow),
          halfDamage,
        ).._elapsed = elapsed.toDouble();
        if (rescue.brigantePosition.distanceTo(brigante?.position ?? position) >
                .02 ||
            rescue.allyPosition.distanceTo(ally?.position ?? position) > .02) {
          continue;
        }
        _briganteTrapRescues[id] = rescue;
      }
    }
  }
}
