part of 'oculum_lite_run.dart';

class LiteBriganteGuardWave {
  LiteBriganteGuardWave(this.origin, this.direction, this.owner, this.damage);

  static const range = 20.0;
  static const speed = 30.0;
  static const cooldownHits = 9;
  static const minDot = -.1736481776669303;
  final Point<double> origin, direction;
  final int owner;
  final double damage;
  double radius = 0;
  final _hit = <int>{};
  final _healed = <int>{};

  List<Object> _frame() => [
    _savePoint(origin), _savePoint(direction), owner, damage, radius,
    _hit.toList(), _healed.toList(),
  ];

  static LiteBriganteGuardWave? _read(Object? value) {
    if (value is! List || value.length != 7 || value[2] is! int) return null;
    final direction = LiteRun._unit(_point(value[1]));
    if (direction.magnitude == 0) return null;
    final damage = _num(value[3]);
    if (damage <= 0 || !damage.isFinite) return null;
    return LiteBriganteGuardWave(_point(value[0]), direction, value[2] as int, damage)
      ..radius = _num(value[4]).clamp(0.0, range)
      .._hit.addAll(_list(value[5]).whereType<int>())
      .._healed.addAll(_list(value[6]).whereType<int>());
  }
}

extension LiteBriganteGuard on LiteRun {
  Iterable<LiteBriganteGuardWave> get briganteGuardWaves => _briganteGuardWaves;

  int briganteGuardHits([LiteCoopFighter? fighter]) =>
      (fighter?.supply ?? supply)._briganteGuardHits;

  void _briganteGuardStrike(
    Point<double> origin,
    Point<double> direction,
    LiteCoopFighter? fighter,
  ) {
    if ((fighter?.hero ?? hero) != LiteHero.brigantePet || direction.magnitude == 0) return;
    final block = fighter?._block ?? _block;
    if (!block.held) return;
    final kit = fighter?.supply ?? supply;
    final count = kit._briganteGuardHits + 1;
    final weapon = fighter?.weapon ?? this.weapon;
    if (count < LiteBriganteGuardWave.cooldownHits || block.remaining(weapon) < 10) {
      kit._briganteGuardHits = min(count, LiteBriganteGuardWave.cooldownHits - 1);
      return;
    }
    block.spend(weapon, 10);
    kit._briganteGuardHits = 0;
    _briganteGuardWaves.add(LiteBriganteGuardWave(
      origin, direction, fighter?.id ?? 0, 25 + (fighter?.level ?? level) * 3.0,
    ));
  }

  void _tickBriganteGuardWaves(double elapsed) {
    for (final wave in _briganteGuardWaves) {
      final before = wave.radius;
      wave.radius = min(LiteBriganteGuardWave.range, before + elapsed * LiteBriganteGuardWave.speed);

      bool crosses(Point<double> target, double bodyRadius) {
        final gap = wave.origin.distanceTo(target);
        if (gap + bodyRadius < before || gap - bodyRadius > wave.radius) return false;
        if (gap > .1 && !LiteRun._inArc(wave.origin, wave.direction, target,
              wave.radius + bodyRadius + .01, minDot: LiteBriganteGuardWave.minDot)) {
          return false;
        }
        return !_lineBlocked(wave.origin, target);
      }

      for (final enemy in enemies) {
        final point = enemy.closestHitboxPoint(wave.origin);
        if (enemy.hp <= 0 || _enemyIntangible(enemy) ||
            !crosses(point, enemy.hitboxRadius) || !wave._hit.add(enemy.id)) continue;
        _hitEnemy(enemy, wave.damage, ownerCanHeal: wave.owner == 0,
          sourceCloneId: wave.owner == 0 ? null : wave.owner, impactFrom: wave.origin);
      }
      const healing = .16;
      if (wave.owner != 0 && hp > 0 && crosses(position, LiteRun._playerRadius) && wave._healed.add(0)) {
        hp = min(maxHp, hp + maxHp * healing);
      }
      for (final fighter in coopFighters) {
        if (fighter.id == wave.owner || fighter.hp <= 0 || !fighter.connected ||
            !crosses(fighter.position, LiteRun._playerRadius) || !wave._healed.add(fighter.id)) continue;
        fighter.hp = min(fighter.maxHp, fighter.hp + fighter.maxHp * healing);
      }
      for (final companion in clones) {
        if (companion.hp <= 0 || companion.corrupted || companion.forgedWeapon ||
            !crosses(companion.position, .30) || !wave._healed.add(companion.id)) continue;
        companion.hp = min(companion.maxHp, companion.hp + companion.maxHp * healing);
      }
    }
    _briganteGuardWaves.removeWhere((wave) => wave.radius >= LiteBriganteGuardWave.range);
  }
}
