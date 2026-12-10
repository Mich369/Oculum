part of 'oculum_lite_run.dart';

class _EnemyTacticalDash {
  _EnemyTacticalDash(this.heading, this.advance, this.remaining);
  final Point<double> heading;
  final bool advance;
  double remaining;

  List<Object> get frame => [_savePoint(heading), advance, remaining];

  static _EnemyTacticalDash? read(Object? raw) {
    if (raw is! List || raw.length != 3 || raw[1] is! bool) return null;
    final remaining = _num(raw[2]);
    final heading = LiteRun._unit(_point(raw[0]));
    if (remaining <= 0 || remaining > .3 || heading.magnitude < .9) return null;
    return _EnemyTacticalDash(heading, raw[1] as bool, remaining);
  }
}

extension LiteEnemyDashes on LiteRun {
  static const _dashDuration = .26;
  static const _dashSpeed = 13.8;

  // Agile hostile bodies. Scripted phases, neutrals, summons and bodies fixed
  // to their terrain keep their existing movement.
  bool _hasEnemyTacticalDash(LiteEnemy enemy) =>
      !enemy.mirrorSummon &&
      enemy.errato == null &&
      enemy.mirror == null &&
      !enemy.banditWarden &&
      !enemy.fiveFlames &&
      !enemy.kind.boss &&
      enemy.chamberSeat == null &&
      switch (enemy.kind) {
        LiteEnemyKind.goblinColtello ||
        LiteEnemyKind.scostubandito ||
        LiteEnemyKind.rasvyr ||
        LiteEnemyKind.lupoLunare ||
        LiteEnemyKind.guardiaSolare ||
        LiteEnemyKind.eliteSolare ||
        LiteEnemyKind.guardiaLunare ||
        LiteEnemyKind.eliteLunare ||
        LiteEnemyKind.demoneMinore ||
        LiteEnemyKind.moscaCampana ||
        LiteEnemyKind.armadilloCorazzato => true,
        _ => false,
      };

  double enemyDashRecovery(LiteEnemy enemy) {
    final base = switch (difficulty) {
      LiteDifficulty.moltoFacile => 10.4,
      LiteDifficulty.facile => 8.7,
      LiteDifficulty.medio => 7.0,
      LiteDifficulty.difficile => 5.2,
      LiteDifficulty.oculum => 4.0,
    };
    final progress =
        (visibleCampaignFloor /
                (LiteSecretAct.publicFloorCount + LiteSecretAct.stageCount))
            .clamp(0.0, 1.0);
    final role = enemy.kind == LiteEnemyKind.goblinColtello ? .83 : 1.0;
    return base * (1 - progress * .50) * role;
  }

  Point<double>? _crossingShot(LiteEnemy enemy) {
    final warningDistance = 2.4 + .42 * difficulty.index;
    var near = warningDistance + 1;
    Point<double>? flight;
    for (final bolt in projectiles) {
      if (bolt.fromEnemy ||
          bolt.remaining <= 0 ||
          bolt.kind == LiteProjectileKind.bomb) {
        continue;
      }
      final delta = enemy.position - bolt.position;
      final heading = LiteRun._unit(bolt.direction);
      final along = delta.x * heading.x + delta.y * heading.y;
      if (along < .04 ||
          along > warningDistance ||
          along > bolt.remaining ||
          along >= near) {
        continue;
      }
      final across = (delta.x * heading.y - delta.y * heading.x).abs();
      if (across >= enemy.hitboxRadius + .18 ||
          bushBlocksSight(enemy.position, bolt.position) ||
          _lineBlocked(bolt.position, enemy.position)) {
        continue;
      }
      near = along;
      flight = heading;
    }
    return flight;
  }

  Point<double> _stepEnemyDash(
    Point<double> at,
    Point<double> heading,
    double length,
    double radius,
  ) {
    final desired = at + heading * length;
    if (_blocked(desired, radius) || inExplorationAtrium(desired)) return at;
    final next = _move(at, heading * length, radius);
    // A dash cannot evade a closure by sliding sideways into a second lane.
    if (next.distanceTo(desired) > .01) return at;
    return next;
  }

  double _freeEnemyDashLength(
    LiteEnemy enemy,
    Point<double> heading,
    double length,
  ) {
    const slice = .18;
    var position = enemy.position;
    var covered = 0.0;
    while (covered + 1e-9 < length) {
      final stride = min(slice, length - covered);
      final next = _stepEnemyDash(position, heading, stride, enemy.radius);
      if (next == position) break;
      position = next;
      covered += stride;
    }
    return covered;
  }

  (Point<double>, double) _saferEnemyDodge(
    LiteEnemy enemy,
    (Point<double>, double) preferred,
    (Point<double>, double) alternate,
  ) {
    final experienced =
        difficulty == LiteDifficulty.oculum ||
        difficulty == LiteDifficulty.difficile && visibleCampaignFloor >= 6;
    if (!experienced || alternate.$2 < 1.25) return preferred;

    final position = enemy.position;
    final reaction = _dashDuration + min(.10, visibleCampaignFloor * .004);
    final sightRange = _dashSpeed * _dashDuration + 4.5;
    final clearance = enemy.hitboxRadius + .18;
    var preferredRisk = 0.0, alternateRisk = 0.0;
    for (final shot in projectiles) {
      if (shot.fromEnemy ||
          shot.remaining <= 0 ||
          shot.speed <= 0 ||
          shot.kind == LiteProjectileKind.bomb ||
          shot.hit.contains(enemy.id) ||
          shot.position.distanceTo(position) > sightRange) {
        continue;
      }

      final velocity = shot.direction * shot.speed;
      final horizon = min(reaction, shot.remaining / shot.speed);
      double riskOf((Point<double>, double) lane) {
        final dashTime = min(horizon, lane.$2 / _dashSpeed);
        final motion = lane.$1 * _dashSpeed;
        double phaseRisk(
          Point<double> offset,
          Point<double> relativeVelocity,
          double start,
          double duration,
        ) {
          final speedSquared =
              relativeVelocity.x * relativeVelocity.x +
              relativeVelocity.y * relativeVelocity.y;
          final projection =
              offset.x * relativeVelocity.x + offset.y * relativeVelocity.y;
          final nearest = speedSquared <= 1e-9
              ? 0.0
              : (-projection / speedSquared).clamp(0.0, duration);
          final distance = (offset + relativeVelocity * nearest).magnitude;
          if (distance >= clearance ||
              _lineBlocked(
                shot.position,
                shot.position + velocity * (start + nearest),
              )) {
            return 0;
          }
          return clearance - distance;
        }

        // Check the approach during the dash and at the point where it ends.
        final offset = shot.position - position;
        return max(
          phaseRisk(offset, velocity - motion, 0, dashTime),
          phaseRisk(
            offset + (velocity - motion) * dashTime,
            velocity,
            dashTime,
            horizon - dashTime,
          ),
        );
      }

      final riskOnPreferred = riskOf(preferred);
      final riskOnAlternate = riskOf(alternate);
      if ((riskOnPreferred - riskOnAlternate).abs() <= 1e-9 ||
          bushBlocksSight(position, shot.position) ||
          _lineBlocked(shot.position, position)) {
        continue;
      }
      preferredRisk += riskOnPreferred;
      alternateRisk += riskOnAlternate;
    }
    return alternateRisk + .01 < preferredRisk ? alternate : preferred;
  }

  bool _tryEnemyTacticalDash(
    LiteEnemy enemy,
    Point<double> target,
    double attackReach,
  ) {
    if (time < enemy._tacticalDashAvailableAt ||
        enemy.attacking ||
        !_hasEnemyTacticalDash(enemy) ||
        (stageClear && !isFloorWingEnemy(enemy))) {
      return false;
    }
    final distance = target.distanceTo(enemy.position);
    if (distance <= .05 || distance > 13) return false;
    if (_stareyesEvasion(enemy) case (final heading, final length)) {
      _beginTacticalDash(enemy, heading, length, advance: false);
      return true;
    }
    final incoming = _crossingShot(enemy);
    final advance = incoming == null;
    final ranged = LiteRun._ranged(enemy.kind);
    final closeEnough =
        distance >= attackReach * 1.10 && distance <= attackReach + 4.1;
    if (advance && (enemy.cooldown > .18 || ranged || !closeEnough)) {
      return false;
    }
    enemy._tacticalDashAvailableAt = time + .34;
    if (!enemies.contains(enemy) ||
        !_enemyCanSeeOpenTarget(enemy, 13, aimedAt: target)) {
      return false;
    }

    final toward = LiteRun._unit(target - enemy.position);
    final targetLength = advance
        ? min(_dashDuration * _dashSpeed, distance - attackReach * .74)
        : _dashDuration * _dashSpeed;
    final dodgeSide = incoming == null ? null : Point(-incoming.y, incoming.x);
    final headings = dodgeSide == null
        ? [toward]
        : enemy.id.isEven
        ? [dodgeSide, dodgeSide * -1.0]
        : [dodgeSide * -1.0, dodgeSide];
    final lanes = [
      for (final heading in headings)
        (heading, _freeEnemyDashLength(enemy, heading, targetLength)),
    ];
    final longest = lanes.length > 1 && lanes[1].$2 > lanes[0].$2 + .01 ? 1 : 0;
    final chosen = lanes.length == 1
        ? lanes[longest]
        : _saferEnemyDodge(enemy, lanes[longest], lanes[1 - longest]);
    if (chosen.$2 < 1.25) return false;
    _beginTacticalDash(enemy, chosen.$1, chosen.$2, advance: advance);
    return true;
  }

  void _beginTacticalDash(
    LiteEnemy enemy,
    Point<double> heading,
    double length, {
    required bool advance,
  }) {
    final dash = _EnemyTacticalDash(heading, advance, length / _dashSpeed);
    enemy
      .._tacticalDash = dash
      .._tacticalDashAvailableAt = time + enemyDashRecovery(enemy);
    _startEnemyDashTrace(enemy, dash);
  }

  void _startEnemyDashTrace(LiteEnemy enemy, _EnemyTacticalDash dash) {
    final at = enemy.position;
    _burstTraces[-enemy.id] = LiteBurstTrace._(
      LiteBurstKind.dash,
      time,
      dash.remaining,
      dash.heading,
      at,
      [at],
    );
  }

  bool _tickEnemyTacticalDash(LiteEnemy enemy, double elapsed) {
    final dash = enemy._tacticalDash;
    if (dash == null) return false;
    if (enemy.stunned > 0 || enemy.muddied > 0 || enemy.clashRemaining > 0) {
      enemy._tacticalDash = null;
      _recordBurstTrace(-enemy.id, enemy.position, 0);
      return false;
    }
    if (!_burstTraces.containsKey(-enemy.id)) _startEnemyDashTrace(enemy, dash);
    final slice = min(elapsed, dash.remaining);
    final travel = _dashSpeed * slice;
    final before = enemy.position;
    final steps = max(1, (travel / .16).ceil());
    for (var i = 0; i < steps; i++) {
      final next = _stepEnemyDash(
        enemy.position,
        dash.heading,
        travel / steps,
        enemy.radius,
      );
      if (next == enemy.position) break;
      enemy.position = next;
    }
    final blocked = enemy.position.distanceTo(before) + .01 < travel;
    dash.remaining = blocked ? 0 : max(0, dash.remaining - slice);
    _recordBurstTrace(-enemy.id, enemy.position, dash.remaining);
    if (dash.remaining <= 1e-9) {
      enemy._tacticalDash = null;
      if (dash.advance && !blocked) enemy.cooldown = min(.06, enemy.cooldown);
    }
    return true;
  }
}
