part of 'oculum_lite_run.dart';

class _LitePetDash {
  _LitePetDash(this.direction, this.remaining);

  static const maxDuration = .21;
  static const recovery = 3.8;
  static const radius = .35;

  static bool canUse(LiteCompanion? companion) =>
      companion == LiteCompanion.babyForestDemon ||
      companion == LiteCompanion.drone ||
      companion?.discovery != null;

  final Point<double> direction;
  double remaining;

  List<Object> get frame => [_savePoint(direction), remaining];

  static _LitePetDash? read(Object? frame) {
    if (frame is! List || frame.length != 2 || frame[0] is! List) return null;
    final direction = LiteRun._unit(_point(frame[0]));
    final remaining = _num(frame[1]).clamp(0.0, maxDuration);
    if (direction.magnitude == 0 || remaining == 0) return null;
    return _LitePetDash(direction, remaining);
  }
}

extension _LitePetCombat on LiteRun {
  double _petDashSpeed(LiteClone pet) => 14 + .14 * min(12, pet.level - 1);

  void _stopPetDash(LiteClone pet) {
    if (pet._petDash == null) return;
    pet._petDash = null;
    if (pet.id > 0) _recordBurstTrace(pet.id, pet.position, 0);
  }

  bool _advancePetDash(LiteClone pet, double elapsed) {
    final dash = pet._petDash;
    if (dash == null) return false;
    final step = min(_alliedMovementTime(elapsed), dash.remaining);
    final next = pet.position + dash.direction * (step * _petDashSpeed(pet));
    if (_blocked(next, pet.capturedMonster?.radius ?? _LitePetDash.radius) ||
        inExplorationAtrium(next) ||
        stageClear ||
        restHub) {
      _stopPetDash(pet);
      return false;
    }
    pet.position = next;
    dash.remaining = max(0, dash.remaining - step);
    if (pet.id > 0) _recordBurstTrace(pet.id, next, dash.remaining);
    if (dash.remaining <= 1e-9) _stopPetDash(pet);
    return true;
  }

  bool _tryPetDash(
    LiteClone pet,
    LiteEnemy threat,
    Point<double> heading,
    double wantedDistance, {
    bool evasive = false,
  }) {
    final origin = pet.position;
    if ((!_LitePetDash.canUse(pet.companion) && pet.capturedMonster == null) ||
        pet._petDashCooldown > 0 ||
        stageClear ||
        restHub ||
        inExplorationAtrium(origin) ||
        _waitingAtChamberDoor(threat) ||
        origin.distanceTo(threat.position) > 8.5 ||
        _lineBlocked(origin, threat.position)) {
      return false;
    }

    final speed = _petDashSpeed(pet);
    final distance = min(wantedDistance, speed * _LitePetDash.maxDuration);
    if (distance < 1.05 || heading.magnitude == 0) return false;

    final side = pet.id.isEven ? 1.0 : -1.0;
    final lanes = evasive ? [0.0, .96 * side, -.96 * side] : const [0.0];
    for (final turn in lanes) {
      final direction = _rotate(heading, turn);
      final samples = (distance / .28).ceil();
      var clear = true;
      for (var i = 1; i <= samples; i++) {
        final at = origin + direction * (distance * i / samples);
        if (_blocked(at, pet.capturedMonster?.radius ?? _LitePetDash.radius) ||
            inExplorationAtrium(at)) {
          clear = false;
          break;
        }
      }
      if (!clear) continue;
      final duration = distance / speed;
      pet
        .._petDash = _LitePetDash(direction, duration)
        .._petDashCooldown = _LitePetDash.recovery
        .._poseAim = direction;
      // Leave the existing seven trace slots for fighters and their clashes.
      if (pet.id > 0 &&
          clones
                  .where(
                    (ally) => ally.id > 0 && _burstTraces.containsKey(ally.id),
                  )
                  .length <
              6) {
        _burstTraces[pet.id] = LiteBurstTrace._(
          LiteBurstKind.dash,
          time,
          duration,
          direction,
          origin,
          [origin],
        );
      }
      return true;
    }
    return false;
  }

  bool _droneDischarge(
    Point<double> source,
    int level, {
    int? sourceId,
    double scale = 1,
  }) =>
      _staffShock(source, (12.0 + 2 * level) * scale, sourceCloneId: sourceId);

  void _babyForestSwipe(
    Point<double> source,
    Point<double> direction,
    int level, {
    int? sourceId,
    double scale = 1,
  }) {
    _melee(
      source,
      direction,
      LiteWeapon.guanti,
      (13.0 + 2 * level) * scale,
      reach: 3.4,
      minDot: .50,
      ownerCanHeal: false,
      sourceCloneId: sourceId,
    );
  }

  bool _escortSignatureStrike(
    LiteClone pet,
    LiteEnemy target,
    Point<double> direction,
  ) {
    if (pet._escortSkillCooldown > 0 || pet.cooldown > 0) return false;
    final origin = pet.position;
    switch (pet.companion) {
      case LiteCompanion.babyForestDemon:
        final contact = target.closestHitboxPoint(origin);
        if (!LiteRun._inArc(
              origin,
              direction,
              contact,
              3.4 + target.hitboxRadius,
              minDot: .50,
            ) ||
            _lineBlocked(origin, contact)) {
          return false;
        }
        _babyForestSwipe(
          origin,
          direction,
          pet.level,
          sourceId: pet.id,
          scale: pet.damageScale,
        );
      case LiteCompanion.drone:
        if (target.attacking ||
            !_droneDischarge(
              origin,
              pet.level,
              sourceId: pet.id,
              scale: pet.damageScale,
            )) {
          return false;
        }
      default:
        return false;
    }
    pet
      .._escortSkillCooldown = LiteRun.springCooldown
      ..cooldown = pet.weapon.cooldown * 1.22
      .._poseAim = direction
      .._swing = .23;
    return true;
  }

  bool _petSignatureStrike(
    LiteClone pet,
    LiteEnemy target,
    Point<double> direction,
    double training,
  ) {
    final species = pet.companion;
    if (species != LiteCompanion.piccolaMarea &&
        species != LiteCompanion.orbietto &&
        species != LiteCompanion.lumin) {
      return false;
    }
    final damage = species!.damage * pet.damageScale * (1 + training);
    final origin = pet.position;
    pet
      .._poseAim = direction
      .._swing = .23;
    switch (species) {
      case LiteCompanion.piccolaMarea:
        pet.cooldown = 1.15;
        _frontierCue(
          LiteFrontierEffect.caveCut,
          pet.id,
          origin,
          target.closestHitboxPoint(origin),
          .65,
        );
        _hitEnemy(
          target,
          damage * 1.18,
          ownerCanHeal: false,
          sourceCloneId: pet.id,
          impactFrom: origin,
          launch: 1.35,
        );
      case LiteCompanion.orbietto:
        pet.cooldown = 1.50;
        const reach = 2.15;
        _bestiaryCue(LiteBestiaryCue.roll, origin, direction, reach, pet.id);
        for (final foe in enemies) {
          if (foe.hp <= 0 ||
              _enemyIntangible(foe) ||
              !foe.hitboxContains(origin, extra: reach) ||
              _lineBlocked(origin, foe.closestHitboxPoint(origin))) {
            continue;
          }
          _hitEnemy(
            foe,
            damage * .78,
            ownerCanHeal: false,
            sourceCloneId: pet.id,
            impactFrom: origin,
            launch: .48,
          );
        }
      case LiteCompanion.lumin:
        const slowDuration = LiteRun.staffShockSlow;
        pet.cooldown = 1.35;
        _frontierCue(
          LiteFrontierEffect.coil,
          pet.id,
          origin,
          target.closestHitboxPoint(origin),
          .63,
        );
        _hitEnemy(
          target,
          damage * (target.attacking ? 1.45 : 1.12),
          ownerCanHeal: false,
          sourceCloneId: pet.id,
          impactFrom: origin,
        );
        if (target.hp > 0 && target.shockRemaining < slowDuration) {
          target
            ..shockRemaining = slowDuration
            ..shockSource = origin;
        }
      default:
        break;
    }
    return true;
  }
}
