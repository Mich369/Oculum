part of 'oculum_lite_run.dart';

/// The distance and lane geometry used by both the tell and the hit check.
const litePustrythWindup = .56;
const liteMiasmaLaneOffsets = [-.58, 0.0, .58];
const liteMiasmaLaneWidth = .45;

extension LiteMiasmaAttack on LiteRun {
  List<Point<double>> pustrythWarningEnds(LiteEnemy caster) {
    final at = caster.position;
    final target = caster.attackTarget;
    if (!caster.attacking || target == null || target == at) return const [];
    return _miasmaLaneEnds(
      at,
      LiteRun._unit(target - at),
      _pustrythReach(caster),
    );
  }

  double _pustrythReach(LiteEnemy caster) =>
      4.8 * (caster.profile?.reachScale ?? 1);

  List<Point<double>> _miasmaLaneEnds(
    Point<double> at,
    Point<double> direction,
    double reach,
  ) => [
    for (final offset in liteMiasmaLaneOffsets)
      _frontierGround(at, _rotate(direction, offset), reach),
  ];

  void _putridWeb(
    Point<double> at,
    Point<double> direction, {
    required double reach,
    required double damage,
    required bool open,
    LiteEnemy? caster,
    int? owner,
  }) {
    final lanes = _miasmaLaneEnds(at, direction, reach);
    final fromEnemy = caster != null;
    bool connects(Point<double> target) {
      if (_lineBlocked(at, target)) return false;
      final delta = target - at;
      for (final end in lanes) {
        final lane = end - at;
        final length = lane.magnitude;
        if (length <= .1) continue;
        final projected = (delta.x * lane.x + delta.y * lane.y) / length;
        if (projected < 0 || projected > length) continue;
        final across = (delta.x * lane.y - delta.y * lane.x).abs() / length;
        if (across <= liteMiasmaLaneWidth) return true;
      }
      return false;
    }

    for (final end in lanes) {
      final lane = end - at;
      if (lane.magnitude <= .1) continue;
      _bestiaryCue(
        LiteBestiaryCue.miasma,
        at,
        lane,
        lane.magnitude,
        caster == null ? (owner ?? 0) : -caster.id,
      );
      if (lane.magnitude < 1.25) continue;
      if (groundShots.length >= 28) groundShots.removeAt(0);
      groundShots.add(
        LiteGroundShot(
          at + lane * .67,
          true,
          fromEnemy,
          open ? 4.2 : 2.8,
          miasma: true,
        ),
      );
    }

    if (fromEnemy) {
      if (!hostDown && connects(position)) {
        _damagePlayer(
          damage,
          hostileSourceId: caster?.id,
        );
      }
      for (final ally in _damageableAllies) {
        if (ally.hp > 0 && connects(ally.position)) {
          _hitAlly(
            ally,
            damage,
            hostileSourceId: caster?.id,
          );
        }
      }
      return;
    }

    _encounterNoise(at, reach + 1.8);
    for (final foe in _attackableCreatures) {
      if (foe.hp <= 0 || _enemyIntangible(foe)) continue;
      if (!connects(foe.closestHitboxPoint(at))) continue;
      _hitEnemy(
        foe,
        damage,
        ownerCanHeal: owner == null,
        sourceCloneId: owner,
        impactFrom: at,
      );
    }
    for (final clone in clones) {
      if (clone.corrupted && clone.hp > 0 && connects(clone.position)) {
        _hitRedAlly(clone, damage);
      }
    }
  }
}
