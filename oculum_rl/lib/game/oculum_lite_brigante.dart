part of 'oculum_lite_run.dart';

extension LiteBrigante on LiteRun {
  static const openSeconds = 30.0;
  static const flameInterval = 3.0;
  static const damageBonus = 1.25;
  static const moveScale = .95;
  static const swordOrbitSeconds = 1.8;
  static const pistolRange = 18.0;

  void _fireBrigantePistol(Point<double> at, Point<double> heading,
      double reach, double damage, bool host, int? sourceId) {
    projectiles.add(LiteProjectile(
      position: at,
      direction: heading,
      speed: 26,
      remaining: reach,
      damage: damage,
      kind: LiteProjectileKind.rifleBullet,
      ownerCanHeal: host,
      sourceCloneId: sourceId,
    ));
  }

  double briganteOpenRemaining([LiteCoopFighter? fighter]) =>
      (fighter?.supply ?? supply)._briganteOpen;

  (Point<double>, double)? briganteSwordOrbit([LiteCoopFighter? fighter]) {
    if ((fighter?.hero ?? hero) != LiteHero.brigantePet ||
        (fighter?.hp ?? hp) <= 0 ||
        fighter?.connected == false ||
        (fighter?.burstRemaining ?? burstRemaining) > 0 ||
        (fighter?.springPunchActive ?? springPunchActive) ||
        (fighter?.supply ?? supply)._briganteOpen > 0 ||
        finished) return null;
    final age = idleSceneAge(fighter?.id ?? 0);
    if (age == null) return null;
    final angle = age * (2 * pi / swordOrbitSeconds);
    final center = fighter?.position ?? position;
    final lift = (age / .20).clamp(0.0, 1.0);
    final radius = Point(cos(angle) * 2.32 * lift, sin(angle) * 2.22 * lift);
    final at = center + radius;
    if (!_lineBlocked(center, at)) return (at, angle);
    var clear = 0.0;
    var blocked = 1.0;
    for (var step = 0; step < 6; step++) {
      final fraction = (clear + blocked) * .5;
      if (_lineBlocked(center, center + radius * fraction)) {
        blocked = fraction;
      } else {
        clear = fraction;
      }
    }
    return (center + radius * clear, angle);
  }

  void _tickBriganteSword([LiteCoopFighter? fighter]) {
    if ((fighter?.hero ?? hero) != LiteHero.brigantePet) return;
    final kit = fighter?.supply ?? supply;
    final orbit = briganteSwordOrbit(fighter);
    if (orbit == null) {
      if (idleSceneAge(fighter?.id ?? 0) == null) {
        kit._briganteOrbitCycle = -1;
        kit._briganteOrbitHits.clear();
      }
      return;
    }
    if (restHub || stageClear || shopOpen) return;
    final (at, angle) = orbit;
    final cycle = (angle / (2 * pi)).floor();
    if (kit._briganteOrbitCycle != cycle) {
      kit._briganteOrbitCycle = cycle;
      kit._briganteOrbitHits.clear();
    }
    final center = fighter?.position ?? position;
    final damage = 11 + (fighter?.level ?? level) * 1.8;
    for (final enemy in enemies) {
      if (!enemyEngagedForMusic(enemy) ||
          _enemyIntangible(enemy) ||
          enemy.position.distanceTo(at) > enemy.radius + .70 ||
          _lineBlocked(center, enemy.position) ||
          !kit._briganteOrbitHits.add(enemy.id)) {
        continue;
      }
      _hitEnemy(enemy, damage, ownerCanHeal: fighter == null,
        sourceCloneId: fighter?.id, impactFrom: at);
    }
  }

  void _briganteSlam(Point<double> at, LiteCoopFighter? fighter, int grade) {
    final loadout = fighter?.supply ?? supply;
    loadout._briganteOpen = openSeconds;
    _recordImpact(LiteImpactTarget.explosion, _nextId++, at);
    _openBurst(
      at,
      5.6 + grade * .4,
      65 + (fighter?.level ?? level) * 5.0 + grade * 10.0,
      fighter?.id ?? 0,
      push: 2.8 + grade * .60,
    );
  }

  void _tickBriganteOpen(double elapsed, [LiteCoopFighter? fighter]) {
    final kit = fighter?.supply ?? supply;
    final before = kit._briganteOpen;
    if (before <= 0) return;
    final after = max(0.0, before - elapsed);
    kit._briganteOpen = after;
    if ((fighter?.hp ?? hp) <= 0 ||
        fighter != null && !fighter.connected ||
        restHub || stageClear) return;
    final oldPulse = (openSeconds - before + 1e-8) ~/ flameInterval;
    final newPulse = (openSeconds - after + 1e-8) ~/ flameInterval;
    if (newPulse <= oldPulse) return;

    final at = fighter?.position ?? position;
    final target = enemies.where((enemy) => enemy.hp > 0 &&
        !_lineBlocked(at, enemy.position)).fold<LiteEnemy?>(null, (best, enemy) {
      return best == null ||
          LiteRun._distanceSquared(at, enemy.position) <
              LiteRun._distanceSquared(at, best.position) ? enemy : best;
    });
    final direction = target == null
        ? fighter?.aim ?? aim
        : LiteRun._unit(target.position - at);
    final rawDamage = (9 + (fighter?.level ?? level) * 1.7) * damageBonus;
    for (final turn in const [-.30, -.10, .10, .30]) {
      final heading = _rotate(direction, turn);
      projectiles.add(
        LiteProjectile(
          position: at,
          direction: heading,
          speed: 12.2,
          remaining: 11.2,
          damage: rawDamage,
          kind: LiteProjectileKind.fireball,
          magic: true,
          ownerCanHeal: fighter == null,
          sourceCloneId: fighter?.id,
        )..briganteFlame = 1,
      );
    }
  }

  void _splitBriganteFlame(LiteProjectile shot, LiteEnemy struck) {
    // The two sparks leave on either side of the incoming path and skip the
    // target they bounced off. A spark has no further split.
    final reflection = shot.direction * -1;
    for (final angle in const [-.92, .92]) {
      final direction = _rotate(reflection, angle);
      projectiles.add(
        LiteProjectile(
          position: shot.position,
          direction: direction,
          speed: shot.speed * .79,
          remaining: 6.2,
          damage: shot.damage * .5,
          kind: LiteProjectileKind.fireball,
          magic: true,
          ownerCanHeal: shot.ownerCanHeal,
          sourceCloneId: shot.sourceCloneId,
        )
          ..briganteFlame = 2
          ..hit.add(struck.id),
      );
    }
  }

  bool _startBriganteRush(Point<double> direction, LiteCoopFighter? fighter) {
    if ((fighter?._dashRemaining ?? _burstTime) > 0 || direction.magnitude == 0) {
      return false;
    }
    const duration = .34;
    final kit = fighter?.supply ?? supply;
    kit._briganteRushing = true;
    kit._briganteRushHits.clear();
    if (fighter == null) {
      _burstTime = duration;
      _burstSpeed = 22;
      _burstDirection = direction;
      _invulnerability = max(_invulnerability, duration);
    } else {
      fighter
        .._dashRemaining = duration
        .._dashSpeed = 22
        .._dashDirection = direction
        .._shadowProtection = max(fighter._shadowProtection, duration);
    }
    _beginBurstTrace(LiteBurstKind.phase, duration, fighter: fighter);
    return true;
  }

  void _hitBriganteRush(
    Point<double> from,
    Point<double> at,
    LiteCoopFighter? fighter,
  ) {
    final kit = fighter?.supply ?? supply;
    if (!kit._briganteRushing) return;
    final direction = at - from;
    final lengthSquared = LiteRun._distanceSquared(at, from);
    final raw = 24 + (fighter?.level ?? level) * 3.0;
    for (final enemy in enemies) {
      if (enemy.hp <= 0 || _enemyIntangible(enemy) || _lineBlocked(from, enemy.position)) {
        continue;
      }
      final offset = enemy.position - from;
      final segment = lengthSquared <= 1e-9 ? 0.0 :
        ((offset.x * direction.x + offset.y * direction.y) / lengthSquared).clamp(0.0, 1.0);
      final closest = from + direction * segment;
      if (enemy.position.distanceTo(closest) > enemy.radius + .65 ||
          !kit._briganteRushHits.add(enemy.id)) continue;
      _hitEnemy(enemy, raw, ownerCanHeal: fighter == null,
        sourceCloneId: fighter?.id, impactFrom: from, launch: 2.0);
    }
    if ((fighter?._dashRemaining ?? _burstTime) <= 0) {
      kit._briganteRushing = false;
      kit._briganteRushHits.clear();
    }
  }

  void _briganteSlashAndShoot(Point<double> at, Point<double> aim, LiteCoopFighter? fighter) {
    final rank = fighter?.level ?? level;
    for (final enemy in enemies) {
      if (enemy.hp <= 0 || _enemyIntangible(enemy) ||
          !LiteRun._inArc(at, aim, enemy.position, 4.6, minDot: -.17364818) ||
          _lineBlocked(at, enemy.position)) continue;
      _hitEnemy(enemy, 18 + 2.3 * rank, ownerCanHeal: fighter == null,
        sourceCloneId: fighter?.id, impactFrom: at, launch: 2.7);
      if (enemy.hp > 0) {
        enemy.position = _moveEnemyFromImpact(enemy, LiteRun._unit(enemy.position - at) * 2.7);
      }
    }
    final targets = enemies.where((enemy) => enemy.hp > 0 &&
        !_enemyIntangible(enemy) && enemy.position.distanceTo(at) <= 13 &&
        !_lineBlocked(at, enemy.position)).toList();
    targets.sort((a, b) {
      final life = a.hp.compareTo(b.hp);
      return life == 0 ? a.id.compareTo(b.id) : life;
    });
    for (final enemy in targets.take(3)) {
      final heading = LiteRun._unit(enemy.position - at);
      // Hitscan keeps each shot bound to its selected enemy, even if another
      // target stands almost exactly along the same firing line.
      _hitEnemy(enemy, 12 + rank * 1.5, ownerCanHeal: fighter == null,
        sourceCloneId: fighter?.id, impactFrom: at);
      if (_combatImpacts.length >= 32) _combatImpacts.removeAt(0);
      _combatImpacts.add(LiteCombatImpact(
        LiteImpactTarget.fusionStrike,
        fighter?.id ?? 0,
        at,
        time,
        end: at + heading * min(13, at.distanceTo(enemy.position)),
      ));
    }
  }
}
