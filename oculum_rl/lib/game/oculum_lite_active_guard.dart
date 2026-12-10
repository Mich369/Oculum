part of 'oculum_lite_run.dart';

typedef LiteGuardVisual = ({double resistance, double impact, double broken});

extension _LiteActiveGuard on LiteRun {
  double get _enemyGuardTraining =>
      ((max(0, stage + actRoom + thirdRoom - 1) / 35) * .68 +
              difficulty.index * .08)
          .clamp(0.0, 1.0);

  void _breakFighterGuard([LiteCoopFighter? fighter]) {
    final kit = fighter?._night ?? _night;
    kit._standardStun = max(kit._standardStun, _LiteBlock.breakDuration);
    endRescue(fighter);
    final id = fighter?.id ?? 0;
    final safeOrigin = _freeDashOrigins.remove(id);
    final safeLanding = _dashLandings.remove(id);
    // A bandit collision may bypass the invulnerability of a crossing.
    // Resolve the interrupted dash on a pad before clearing its timer.
    final safeGround = safeOrigin ?? safeLanding;
    if (fighter == null) {
      position = safeGround ?? position;
      _windup = _burstTime = _clashRemaining = _springPose = 0;
      setAttackHeld(false);
    } else {
      fighter
        ..position = safeGround ?? fighter.position
        .._windup = 0
        .._assassinSideBlade = 0
        .._dashRemaining = 0
        .._springPose = 0
        ..firing = false
        .._attackHeld = false
        ..movement = const Point(0, 0);
    }
  }

  double _guardCompanionDamage(LiteClone clone, double damage) {
    if (!clone.blocking) return damage;
    final block = clone._guardState;
    final remaining = block.absorb(clone._guardWeapon, damage);
    if (block.brokenFor > 0) {
      clone._capturedAttackTarget = null;
      clone._preparingPose = clone._swing = 0;
      _stopPetDash(clone);
    }
    return remaining;
  }

  bool _guardCanSee(Point<double> from, Point<double> at) =>
      !_lineBlocked(from, at) && !bushBlocksSight(from, at);

  bool _guardNoticesHuman(LiteEnemy enemy, LiteCoopFighter? actor) {
    final id = actor?.id ?? 0;
    if (actor == null ? hostDown : actor.hp <= 0 || !actor.connected) {
      return false;
    }
    if ((actor?._night ?? _night).bat > 0 ||
        _assassinVeiled ||
        stillnessRingInvisible(id) ||
        _boxHiddenFrom(id, enemy.id) ||
        _canSurpriseEnemy(enemy, id)) {
      return false;
    }
    final at = actor?.position ?? position;
    if (enemy.guard != null) {
      return _guardSees(enemy, at, quiet: actor?._slow ?? _walking);
    }
    return _guardCanSee(enemy.position, at);
  }

  bool _guardSpotsShot(
    Point<double> at,
    double radius,
    double horizon, {
    LiteEnemy? defender,
    LiteClone? ally,
  }) {
    final tct = ally != null && _tctMatch != null;
    for (final shot in projectiles) {
      if ((!tct &&
              shot.fromEnemy ==
                  (defender != null || ally?.corrupted == true)) ||
          shot.remaining <= 0 ||
          shot.age <= 0 ||
          shot.speed <= 0 ||
          shot.damage <= 0 ||
          shot.eggFuse != null ||
          shot.kind == LiteProjectileKind.bomb ||
          (ally != null && ally.id > 0 && shot.sourceCloneId == ally.id) ||
          (defender != null && shot.hit.contains(defender.id))) {
        continue;
      }
      final delta = at - shot.position;
      final along = delta.x * shot.direction.x + delta.y * shot.direction.y;
      if (along <= 0 ||
          along > min(shot.remaining, shot.speed * horizon) + radius ||
          (delta - shot.direction * along).magnitude > radius ||
          !_guardCanSee(at, shot.position)) {
        continue;
      }
      if (tct &&
          (shot.fromEnemy || !_tctTargets(shot.sourceCloneId).contains(ally))) {
        continue;
      }
      if (defender != null) {
        final actor = _coopFighterById(shot.sourceCloneId);
        if ((shot.ownerCanHeal || actor != null) &&
            !_guardNoticesHuman(defender, actor)) {
          continue;
        }
        final shooter = shot.sourceCloneId == null
            ? null
            : clones
                  .where((clone) => clone.id == shot.sourceCloneId)
                  .firstOrNull;
        if (shooter != null &&
            (shooter.corrupted || companionConcealed(shooter))) {
          continue;
        }
      }
      return true;
    }
    return false;
  }

  bool _tickEnemyGuard(LiteEnemy enemy, double elapsed) {
    final block = enemy._activeGuard;
    if (block.tick(elapsed)) {
      return true;
    }
    if (enemy.stunned > 0 ||
        enemy.conditions.frozen ||
        _enemyIntangible(enemy) ||
        enemy.crossingOnPatrol ||
        enemy.tacticallyDashing ||
        coopImpostorUndercover(enemy)) {
      block.releaseAi();
      return false;
    }
    final training = _enemyGuardTraining;
    final horizon = _LiteBlock.noticeHorizon(training);
    bool swingThreat(LiteCoopFighter? fighter) {
      if ((fighter?._windup ?? _windup) <= 0) return false;
      final from = fighter?.position ?? position;
      final heading = fighter?.weaponAim ?? weaponAim;
      final reach =
          weaponReach(fighter?.weapon ?? weapon, fighter) + enemy.radius;
      return LiteRun._inArc(
            from,
            heading,
            enemy.position,
            reach,
            minDot: .30,
          ) &&
          _guardNoticesHuman(enemy, fighter);
    }

    final incomingShot = _guardSpotsShot(
      enemy.position,
      enemy.hitboxRadius + .14,
      horizon,
      defender: enemy,
    );
    final threatened =
        incomingShot || swingThreat(null) || coopFighters.any(swingThreat);
    block.chooseAiGuard(
      enemy._guardWeapon,
      elapsed,
      training,
      threatened,
      reactionScale:
          incomingShot &&
              difficulty.index >= LiteDifficulty.difficile.index &&
              isFloorWingEnemy(enemy)
          ? .80
          : 1,
    );
    // Let existing swings resolve while guarding, with the same added wear
    // players incur after attacking. A fresh defensive stance delays the next attack.
    return enemy.blocking && !enemy.attacking;
  }

  bool _tickCompanionGuard(LiteClone clone, double elapsed) {
    final block = clone._guardState;
    if (clone is! LiteCoopFighter && block.tick(elapsed)) return true;
    if (block.brokenFor > 0) return true;
    if (clone.hp <= 0 ||
        clone.forgedWeapon ||
        clone.assassinDecoy ||
        clone.burrowing ||
        clone.petDashing ||
        clone.conditions.frozen ||
        inExplorationAtrium(clone.position) ||
        companionConcealed(clone)) {
      block.releaseAi();
      return false;
    }
    final training = ((clone.level - 1) / 20).clamp(0.0, 1.0);
    final horizon = _LiteBlock.noticeHorizon(training);
    final threatened =
        (!clone.corrupted &&
            enemies.any((enemy) {
              final aim = enemy.attackTarget;
              return enemy.hp > 0 &&
                  enemy.windup > 0 &&
                  aim != null &&
                  enemy.position.distanceTo(clone.position) <
                      enemy.radius + 3 &&
                  aim.distanceTo(clone.position) < .9 &&
                  _guardCanSee(clone.position, enemy.position);
            })) ||
        _guardSpotsShot(clone.position, .52, horizon, ally: clone);
    block.chooseAiGuard(clone._guardWeapon, elapsed, training, threatened);
    if (clone.blocking &&
        (clone.preparingPose > 0 ||
            clone is LiteCoopFighter && clone.preparingAttack)) {
      return false;
    }
    return clone.blocking;
  }
}
