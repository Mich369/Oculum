part of 'oculum_lite_run.dart';

enum _PosteaGuardAttack { burst, fan, kick }

class _LitePosteaGuard {
  _LitePosteaGuard(this.enemyId);

  final int enemyId;
  _PosteaGuardAttack? attack, lastStrike;
  int shots = 0;
  double nextShot = 0;

  void stop() {
    attack = null;
    shots = 0;
    nextShot = 0;
  }

  List<Object?> get frame => [
    enemyId,
    attack?.name,
    shots,
    nextShot,
    lastStrike?.name,
  ];
}

extension LitePosteaGuardCombat on LiteRun {
  static const kickStun = 1.3;
  static const kickCooldown = 3.2;
  static const _burstSize = 6;
  static const _burstSpacing = .085;
  static const _burstWindup = .57;
  static const _fanWindup = .68;
  static const _kickWindup = .40;
  static const _kickRange = 2.15;
  static const _kickArc = .62;
  static const _fanOffsets = [-.33, -.165, 0.0, .165, .33];

  bool isPosteaGuard(LiteEnemy enemy) =>
      _activePosteaOrganization?.guards.containsKey(enemy.id) ?? false;

  bool get _hasPartyInsidePosteaOrganization =>
      !hostDown && inPosteaOrganization() ||
      coopFighters.any(
        (fighter) =>
            fighter.connected &&
            fighter.hp > 0 &&
            inPosteaOrganization(fighter),
      );

  void _placePosteaGuards(_LitePosteaOrganization state) {
    void place(LiteEnemyKind kind, Point<double> at) {
      final guard = _spawnEnemy(kind, at, alternateLivery: false);
      guard
        ..guard = null
        ..cooldown = guard.id.isEven ? .4 : .8;
      state.guards[guard.id] = _LitePosteaGuard(guard.id);
    }

    if (state.terminals & LitePosteaOrganization._archiveBit == 0) {
      place(LiteEnemyKind.guardiaMinorePostea, const Point(157.85, 15.45));
      place(LiteEnemyKind.guardiaMinorePostea, const Point(163.85, 14.15));
    }
    if (state.terminals & LitePosteaOrganization._pressureBit == 0) {
      place(LiteEnemyKind.guardiaElitePostea, const Point(173.65, 39.05));
    }
  }

  bool _posteaGuardBlocksTerminal(LitePosteaOrganizationAction action) {
    final kind = action == LitePosteaOrganizationAction.archive
        ? LiteEnemyKind.guardiaMinorePostea
        : LiteEnemyKind.guardiaElitePostea;
    return enemies.any(
      (enemy) => enemy.kind == kind && enemy.hp > 0 && isPosteaGuard(enemy),
    );
  }

  bool _recordPosteaGuardDefeat(LiteEnemy enemy) {
    if (_activePosteaOrganization?.guards.remove(enemy.id) == null) {
      return false;
    }
    message =
        _posteaGuardBlocksTerminal(
          enemy.kind == LiteEnemyKind.guardiaMinorePostea
              ? LitePosteaOrganizationAction.archive
              : LitePosteaOrganizationAction.pressure,
        )
        ? 'Organizzazione · Resta una guardia alla postazione.'
        : 'Organizzazione · Terminale accessibile.';
    return true;
  }

  void _restorePosteaGuards(_LitePosteaOrganization state, Object? raw) {
    for (final entry in _list(raw).take(3)) {
      if (entry
          case [
            final int id,
            final Object? move,
            final int shots,
            final num time,
            final Object? last,
          ]
          when shots >= 0 &&
              shots <= _burstSize &&
              time.isFinite &&
              time >= 0 &&
              time <= _burstSpacing) {
        final enemy = enemies
            .where(
              (enemy) =>
                  enemy.id == id &&
                  enemy.hp > 0 &&
                  (enemy.kind == LiteEnemyKind.guardiaMinorePostea ||
                      enemy.kind == LiteEnemyKind.guardiaElitePostea),
            )
            .firstOrNull;
        if (enemy == null || state.guards.containsKey(id)) continue;
        final attack =
            enemy.attackTarget == null || (!enemy.attacking && shots == 0)
            ? null
            : _PosteaGuardAttack.values
                  .where((value) => value.name == move)
                  .firstOrNull;
        state.guards[id] = _LitePosteaGuard(id)
          ..attack = attack
          ..lastStrike = _PosteaGuardAttack.values
              .where((value) => value.name == last)
              .firstOrNull
          ..shots = attack == _PosteaGuardAttack.burst ? shots : 0
          ..nextShot = time.toDouble();
      }
    }
  }

  bool posteaGuardKicking(LiteEnemy enemy) {
    final guard = _activePosteaOrganization?.guards[enemy.id];
    return guard != null &&
        (guard.attack == _PosteaGuardAttack.kick ||
            enemy.strikePose > 0 &&
                guard.lastStrike == _PosteaGuardAttack.kick);
  }

  LiteSecretCue? posteaGuardWarning(LiteEnemy enemy) {
    final guard = _activePosteaOrganization?.guards[enemy.id];
    final aim = enemy.attackTarget;
    if (guard == null || aim == null || enemy.windup <= 0) return null;
    final attack = guard.attack;
    if (attack == null) return null;
    return switch (attack) {
      _PosteaGuardAttack.burst => LiteSecretCue._(
        'postea-burst',
        'Raffica',
        'line',
        enemy.position,
        aim,
        9.0,
        .24,
        0,
        enemy.windup,
        _burstWindup,
      ),
      _PosteaGuardAttack.fan => LiteSecretCue._(
        'postea-fan',
        'Ventaglio',
        'cone',
        enemy.position,
        aim,
        6.8,
        0,
        cos(_fanOffsets.last),
        enemy.windup,
        _fanWindup,
      ),
      _PosteaGuardAttack.kick => LiteSecretCue._(
        'postea-kick',
        'Calcio del fucile',
        'cone',
        enemy.position,
        aim,
        _kickRange,
        0,
        _kickArc,
        enemy.windup,
        _kickWindup,
      ),
    };
  }

  Iterable<Point<double>> _posteaGuardPlayers() sync* {
    if (!hostDown &&
        hp > 0 &&
        inPosteaOrganization() &&
        !stillnessRingInvisible(0)) {
      yield position;
    }
    for (final fighter in coopFighters) {
      if (fighter.connected &&
          fighter.hp > 0 &&
          inPosteaOrganization(fighter) &&
          !stillnessRingInvisible(fighter.id)) {
        yield fighter.position;
      }
    }
  }

  bool _clearPosteaShot(Point<double> from, Point<double> to) {
    if (_lineBlocked(from, to)) return false;
    final samples = (from.distanceTo(to) / .64).ceil();
    for (var index = 1; index < samples; index++) {
      if (!_onPosteaOrganizationFloor(from + (to - from) * (index / samples))) {
        return false;
      }
    }
    return true;
  }

  Point<double>? _posteaGuardTarget(LiteEnemy enemy) {
    Point<double>? visible, covered;
    var visibleGap = 15.0;
    var coveredGap = 12.0;
    for (final at in _posteaGuardPlayers()) {
      final gap = at.distanceTo(enemy.position);
      if (gap >= visibleGap) continue;
      if (_clearPosteaShot(enemy.position, at)) {
        visible = at;
        visibleGap = gap;
      } else if (gap < coveredGap) {
        covered = at;
        coveredGap = gap;
      }
    }
    return visible ?? covered;
  }

  // At blind corners the guard uses the gallery instead of aiming through
  // a gap between laboratory slabs.
  Point<double> _posteaGuardRoute(Point<double> from, Point<double> to) {
    final fromLab = from.y < 24.7
        ? 160.65
        : from.y > 29.3
        ? 170.1
        : null;
    final toLab = to.y < 24.7
        ? 160.65
        : to.y > 29.3
        ? 170.1
        : null;
    if (fromLab == toLab) return to;
    if (fromLab != null) {
      return (from.x - fromLab).abs() > .55
          ? Point(fromLab, from.y)
          : Point(fromLab, 27);
    }
    if (toLab != null) {
      return (from.x - toLab).abs() > .55 ? Point(toLab, 27) : to;
    }
    return to;
  }

  void _movePosteaGuard(
    LiteEnemy enemy,
    Point<double> rival,
    double seconds, {
    required bool visible,
    required bool minor,
  }) {
    final origin = enemy.position;
    final gap = rival.distanceTo(origin);
    final toRival = LiteRun._unit(rival - origin);
    final flank = Point(-toRival.y, toRival.x) * (enemy.id.isEven ? 1 : -1);
    final ideal = minor ? 5.3 : 3.45;
    final direction = !visible
        ? LiteRun._unit(_posteaGuardRoute(origin, rival) - origin)
        : LiteRun._unit(
            (gap < ideal - .7
                    ? toRival * -.75
                    : gap > ideal + .8
                    ? toRival
                    : const Point(0.0, 0.0)) +
                flank * .7,
          );
    if (direction.magnitude <= 1e-9) return;
    final next = _chooseLane(
      origin,
      direction,
      seconds * enemy.kind.speed * .84,
      enemy.radius,
      rightFirst: enemy.id.isEven,
    );
    if (_onPosteaOrganizationFloor(next)) enemy.position = next;
  }

  bool _tickPosteaGuard(LiteEnemy enemy, double elapsed) {
    final state = _activePosteaOrganization;
    final guard = state?.guards[enemy.id];
    if (guard == null) return false;
    final seconds = elapsed / arenaSpeed;
    enemy.cooldown = max(0, enemy.cooldown - seconds);
    if (enemy.stunned > 0 || enemy.muddied > 0 || bossRushActive) {
      enemy
        ..stunned = max(0, enemy.stunned - elapsed)
        ..muddied = max(0, enemy.muddied - elapsed)
        ..windup = 0
        ..attackTarget = null;
      guard.stop();
      return true;
    }
    final target = _posteaGuardTarget(enemy);
    if (target == null) {
      enemy
        ..windup = 0
        ..attackTarget = null;
      guard.stop();
      return true;
    }
    if (guard.attack != null) {
      _advancePosteaAttack(enemy, guard, seconds);
      return true;
    }

    final minor = enemy.kind == LiteEnemyKind.guardiaMinorePostea;
    final gap = target.distanceTo(enemy.position);
    final visible = _clearPosteaShot(enemy.position, target);
    final anotherBurst =
        minor &&
        state!.guards.values.any(
          (other) =>
              other.enemyId != enemy.id &&
              other.attack == _PosteaGuardAttack.burst,
        );
    if (enemy.cooldown > 0 ||
        anotherBurst ||
        !visible ||
        gap > (minor ? 8.7 : 6.6)) {
      _movePosteaGuard(enemy, target, seconds, visible: visible, minor: minor);
      return true;
    }
    guard.attack = minor
        ? _PosteaGuardAttack.burst
        : gap <= _kickRange
        ? _PosteaGuardAttack.kick
        : _PosteaGuardAttack.fan;
    if ((target.x - enemy.position.x).abs() > .015) {
      enemy._bodyFacingRight = target.x > enemy.position.x;
    }
    enemy
      ..attackTarget = target
      ..windup = switch (guard.attack!) {
        _PosteaGuardAttack.burst => _burstWindup,
        _PosteaGuardAttack.fan => _fanWindup,
        _PosteaGuardAttack.kick => _kickWindup,
      };
    return true;
  }

  void _advancePosteaAttack(
    LiteEnemy enemy,
    _LitePosteaGuard guard,
    double seconds,
  ) {
    final attack = guard.attack!;
    final aim = enemy.attackTarget;
    if (aim == null) {
      guard.stop();
      return;
    }
    final heading = LiteRun._unit(aim - enemy.position);
    if (guard.shots > 0) {
      guard.nextShot -= seconds;
      while (guard.shots > 0 && guard.nextShot <= 1e-9) {
        final offset = (_burstSize - guard.shots).isEven ? -.022 : .022;
        _posteaGuardProjectile(enemy, _rotate(heading, offset), minor: true);
        guard.shots--;
        guard.nextShot += _burstSpacing;
      }
      if (guard.shots == 0) {
        guard.stop();
        enemy
          ..cooldown = 1.24
          ..attackTarget = null;
      }
      return;
    }
    enemy.windup = max(0, enemy.windup - seconds);
    if (enemy.windup > 1e-9) return;
    guard.lastStrike = attack;
    if (attack == _PosteaGuardAttack.burst) {
      guard.shots = _burstSize;
      guard.nextShot = 0;
      return;
    }
    if (attack == _PosteaGuardAttack.fan) {
      for (final angle in _fanOffsets) {
        _posteaGuardProjectile(enemy, _rotate(heading, angle), minor: false);
      }
    } else {
      _posteaGuardKick(enemy, heading);
    }
    enemy
      .._strikePose = .23
      ..cooldown = attack == _PosteaGuardAttack.kick ? kickCooldown : 1.9
      ..attackTarget = null;
    guard.stop();
  }

  void _posteaGuardProjectile(
    LiteEnemy enemy,
    Point<double> heading, {
    required bool minor,
  }) {
    enemy._strikePose = .14;
    projectiles.add(
      LiteProjectile(
        position: enemy.position,
        direction: heading,
        speed: minor ? 17 : 20,
        remaining: minor ? 9.0 : 6.8,
        damage: enemy.kind.damage * (minor ? .53 : .46) * _seedEnemyScale,
        fromEnemy: true,
        ownerCanHeal: false,
        kind: LiteProjectileKind.rifleBullet,
        sourceCloneId: enemy.id,
      ),
    );
  }

  void _posteaGuardKick(LiteEnemy enemy, Point<double> forward) {
    final at = enemy.position;
    void hit([LiteCoopFighter? fighter]) {
      final target = fighter?.position ?? position;
      if (!inPosteaOrganization(fighter) ||
          (fighter?.hp ?? hp) <= 0 ||
          fighter?.connected == false ||
          !LiteRun._inArc(at, forward, target, _kickRange, minDot: _kickArc) ||
          !_clearPosteaShot(at, target)) {
        return;
      }
      final before = (fighter?.hp ?? hp) + (fighter?.shield ?? shield);
      final damage = enemy.kind.damage * _seedEnemyScale;
      if (fighter == null) {
        _damagePlayer(damage, hostileSourceId: enemy.id);
      } else {
        _hitAlly(fighter, damage, hostileSourceId: enemy.id);
      }
      final now = (fighter?.hp ?? hp) + (fighter?.shield ?? shield);
      if (now >= before || (fighter?.hp ?? hp) <= 0) return;
      final night = fighter?._night ?? _night;
      if (night._posteaStun <= 1e-9) night._posteaStun = kickStun;
      if (fighter == null) {
        _windup = 0;
      } else {
        fighter._windup = 0;
      }
    }

    hit();
    for (final fighter in coopFighters) {
      hit(fighter);
    }
  }
}
