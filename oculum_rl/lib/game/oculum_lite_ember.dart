part of 'oculum_lite_run.dart';

extension LiteEmberSentinel on LiteRun {
  bool hasEmberSentinel([LiteCoopFighter? fighter]) =>
      (fighter?.hero ?? hero) == LiteHero.pyrel &&
      !(fighter?.supply ?? supply).emberSpent &&
      (fighter?.hp ?? hp) > 0;

  Point<double> emberPosition([LiteCoopFighter? fighter]) =>
      (fighter?.position ?? position) - (fighter?.aim ?? aim) * 1.2;

  static const flameCount = 4;
  static const fireChance = 25;
  static const orbitFireChance = 15;

  static int braciBurnBonus(int rank) => rank.clamp(0, LitePowerUp.maxRank) * 5;

  int _pyrelBurnChance(int base) => base + braciBurnBonus(powerRank(LitePowerUp.braci));

  Iterable<Point<double>> emberOrbit([LiteCoopFighter? fighter]) sync* {
    if (!hasEmberSentinel(fighter)) return;
    for (var index = 0; index < flameCount; index++) {
      yield _emberOrb(index, fighter);
    }
  }

  Point<double> _emberOrb(int index, LiteCoopFighter? fighter) {
    final at = fighter?.position ?? position;
    final angle = time * 1.7 + index * pi / 2 + (fighter?.id ?? 0) * .8;
    return at + Point(cos(angle) * 1.36, sin(angle) * 1.10);
  }

  void _tickEmber(double elapsed, [LiteCoopFighter? fighter]) {
    if (!hasEmberSentinel(fighter) ||
        restHub ||
        fighter != null && !fighter.connected)
      return;
    final kit = fighter?.supply ?? supply;
    kit.emberCooldown = max(0, kit.emberCooldown - elapsed);
    if (kit.emberCooldown > 0 ||
        _hasRoutedFloor &&
            !bossRushActive &&
            (_assassinVeiled || _waitingForOwnerAlert(fighter))) {
      return;
    }
    final characterLevel = fighter?.level ?? level;
    final grade = LiteRun.openGradeFor(characterLevel);
    for (var offset = 0; offset < flameCount; offset++) {
      final slot = (kit.emberVolley + offset) % flameCount;
      final at = _emberOrb(slot, fighter);
      if (_blocked(at, .08)) continue;
      var range = 9.0;
      LiteEnemy? target;
      for (final enemy in enemies) {
        if (!enemyEngagedForMusic(enemy) || _enemyIntangible(enemy)) continue;
        final distance = at.distanceTo(enemy.position);
        if (distance >= range || _lineBlocked(at, enemy.position)) continue;
        range = distance;
        target = enemy;
      }
      if (target == null) continue;
      _launchFireball(
        at,
        LiteRun._unit(target.position - at),
        7 + characterLevel * 1.65,
        0,
        fighter?.id,
        burnChance: _pyrelBurnChance(orbitFireChance),
      );
      kit.emberVolley = (slot + 1) % flameCount;
      kit.emberCooldown = .64 - (grade - 1) * .05;
      return;
    }
  }

  bool _emberRebirth([LiteCoopFighter? fighter]) {
    final kit = fighter?.supply ?? supply;
    if ((fighter?.hero ?? hero) != LiteHero.pyrel ||
        kit.emberSpent ||
        (fighter?.hp ?? hp) > 0)
      return false;
    kit.emberSpent = true;
    final at = fighter?.position ?? position;
    if (fighter == null) {
      hp = maxHp * .35;
      _invulnerability = max(_invulnerability, 1.4);
      _block.held = false;
    } else {
      fighter.hp = fighter.maxHp * .35;
      fighter._protection = max(fighter._protection, 1.4);
      fighter._block.held = false;
    }
    endRescue(fighter);
    if (_combatImpacts.length >= 32) _combatImpacts.removeAt(0);
    _combatImpacts.add(
      LiteCombatImpact(
        LiteImpactTarget.emberRebirth,
        fighter?.id ?? 0,
        emberPosition(fighter),
        time,
        end: at,
      ),
    );
    _openBurst(
      at,
      4.4,
      24 + 6.0 * (fighter?.level ?? level),
      fighter?.id ?? 0,
      push: 2.7,
      hitElement: _LiteHitElement.magic,
    );
    message = 'Fiamme di Pyrel · Rinascita di brace · 35% Vita.';
    return true;
  }
}
